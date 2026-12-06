extends Control

const Data := preload("res://data/cards.gd")
const Run := preload("res://scripts/run_state.gd")
const Board := preload("res://scripts/board.gd")
const GRID_ORIGIN := Vector2(52, 268)
const CELL_SIZE := Vector2(232, 128)
const GROUP_LABEL := {"crop":"作物","animal":"动物","facility":"设施","tool":"道具"}
const GROUP_COLOR := {"crop":"#e3e5dc","animal":"#eae2d6","facility":"#e2ddd3","tool":"#e0e3e1"}
const WEATHER_MARKS := ["☀","☁","雨","雷","旱"]

var main: Control
var state: Run
var practice := false
var selected := -1
var moving := Vector2i(-1,-1)
var rotated := false
var message := ""
var glows := {}
var hand_page := 0
var meters := []
var hand_faces := {}
var hand_poses := {}
var hand_hover := -1
var hand_focus := -1
var sprout_at := Vector2i(-1,-1)


func configure(game: Control, run: Run, exercise: bool) -> void:
	main = game
	state = run
	practice = exercise
	render()


func _process(delta: float) -> void:
	if state == null or not visible or state.phase != "running" or is_instance_valid(main.overlay):
		return
	state.day_fraction += delta / (0.6 if practice else Run.SECONDS_PER_DAY)
	while state.day_fraction >= 1.0 and state.phase == "running":
		state.day_fraction -= 1.0
		state.step_day()
		if practice and state.day >= 2:
			state.pause_run()
		changed()
		if not visible:
			break
	for meter: Dictionary in meters:
		meter.fill.size.x = meter.width * clampf((meter.age + state.day_fraction * meter.rate) / meter.duration,0,1)


func timeline(parent: Control, bounds: Rect2, age: int, duration: int, advancing := true) -> void:
	main.panel(parent,bounds,"#d9c9a6","#c8b896",3)
	var fill := ColorRect.new()
	fill.color = Color(main.GREEN)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rate := int(advancing)
	main.place(fill,parent,Rect2(bounds.position,Vector2(bounds.size.x * minf(1,(age + state.day_fraction * rate)/duration),bounds.size.y)))
	meters.append({"fill":fill,"width":bounds.size.x,"age":age,"duration":duration,"rate":rate})


func changed() -> void:
	render()
	if not practice:
		main.run_changed()


func render() -> void:
	meters.clear()
	hand_poses.clear()
	for uid in hand_faces:
		var face: Panel = hand_faces[uid].face
		if is_instance_valid(face):
			hand_poses[uid] = [face.position, face.rotation, face.scale]
	hand_faces.clear()
	hand_hover = -1
	hand_focus = -1
	main.replace_board()
	var root: Control = main.board
	var paper := TextureRect.new()
	paper.texture = preload("res://portraits/ink_ui/river.webp")
	paper.self_modulate = Color(1,1,1,0.18)
	main.panel(root, Rect2(0,0,1440,900), "#f2f1eb", "#f2f1eb", 0)
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.place(paper, root, Rect2(0,0,1440,900))
	header(root)
	match state.phase:
		"style": style_screen(root)
		"development": development_screen(root)
		"market": market_screen(root)
		"layout", "paused", "running": grid_screen(root)
		"settle", "preview", "ending": settlement_screen(root)
	hand_bar(root)


func header(root: Control) -> void:
	var margin := TextureRect.new()
	margin.texture = preload("res://portraits/ink_ui/harvest_margin.webp")
	margin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.place(margin,root,Rect2(0,0,1440,900))
	main.brush_label(root, Rect2(108,15,435,58), "九宫田练习" if practice else "麦穗余晖 · 九宫田", 41, main.INK)
	if practice:
		main.button(root, Rect2(1210,24,181,44), "进入正式游戏" if state.day >= 2 else "跳过练习", main.enter_farm, state.day >= 2)
	else:
		main.label(root, Rect2(877,24,157,44), main.save_status, 14, main.GOLD)
		main.button(root, Rect2(1041,24,100,44), "存档", save_now)
		main.button(root, Rect2(1153,24,105,44), "规则", show_rules)
		main.button(root, Rect2(1270,24,121,44), "主菜单", main.save_and_return)
	if state.phase in ["running","paused"]:
		main.button(root,Rect2(682,24,182,44),"暂停 · 空格" if state.phase=="running" else "继续 · 空格",toggle_clock)
	stat(root, 48, "金币", str(state.coins), "coin")
	stat(root, 389, "饲料 / 牛粪", "%d / %d" % [state.feed,state.manure], "crate")
	stat(root, 730, "月度进度", "%d / 12 月 · %d / 30 天" % [state.month,state.day], "calendar")
	stat(root, 1071, "当日天气", "%s  %s" % [WEATHER_MARKS[state.weather], Data.WEATHER[state.weather]] if state.weather >= 0 else "尚未开跑", "trust")
	var event_id := state.event_id()
	var event: Array = Data.EVENTS[event_id]
	main.panel(root, Rect2(48,189,4,13), main.CINNABAR, main.CINNABAR, 1)
	if practice:
		main.label(root, Rect2(61,180,1308,31), "选下方青菜卡 → 点击九宫格 → 开始经营。第 2 天收获即完成练习。", 16, main.GREEN)
	else:
		var odds: Array = Data.weather_odds(event_id)
		var detail: String = event[2]
		if event_id == "demand":
			detail = "%s +30%%，%s −15%%" % [Data.card_name(state.high_demand), Data.card_name(state.low_demand)]
		main.label(root, Rect2(61,180,1308,31), "本月 · %s   %s    ｜    晴 %d%% · 阴 %d%% · 雨 %d%% · 暴雨 %d%% · 干旱 %d%%" % ([event[0], detail] + odds), 15, main.GREEN)


func stat(root: Control, x: int, title: String, value: String, icon_id: String) -> void:
	var tile := Control.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.place(tile,root,Rect2(x,105,321,62))
	main.icon(tile, Rect2(8,8,47,47), icon_id)
	main.label(tile, Rect2(64,4,244,23), title, 13, main.MUTED)
	main.brush_label(tile, Rect2(63,24,246,34), value, 23)


func style_screen(root: Control) -> void:
	main.brush_label(root, Rect2(48,226,760,58), "选择本季重点发展方向", 37)
	main.label(root, Rect2(48,286,1300,29), "延续上季的发展方向可提升专精等级，改选其他方向也会保留已有等级。", 16, main.MUTED)
	var column := 0
	for id in Data.STYLES:
		var spec: Array = Data.STYLES[id]
		var card := Control.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		main.place(card,root,Rect2(48 + column * 340,326,322,324))
		var art := TextureRect.new()
		art.texture = load("res://portraits/ink_ui/style_%s.webp" % id)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var wash := CanvasItemMaterial.new()
		wash.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
		art.material = wash
		main.place(art,card,Rect2(20,2,282,146))
		main.brush_label(card, Rect2(16,153,290,43), spec[0], 31, main.INK, HORIZONTAL_ALIGNMENT_CENTER)
		var description: Label = main.paragraph(card, Rect2(10,205,302,42), spec[1], 17, main.MUTED)
		description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var summary := "开局包：%s" % card_names(spec[2]) if state.month == 1 else "当前专精 Lv%d" % state.mastery(id)
		main.label(card, Rect2(8,253,306,24), summary, 15, main.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		main.button(card, Rect2(44,280,234,40), "选用", apply.bind(state.choose_style.bind(id)), true)
		column += 1


func card_names(ids: Array) -> String:
	var names := PackedStringArray()
	for id in ids:
		names.append(Data.card_name(id))
	return "、".join(names)


func development_screen(root: Control) -> void:
	main.brush_label(root, Rect2(48,227,770,50), "村庄发展 · 三选一", 37)
	for pos in Data.LINES.size():
		var line: String = Data.LINES.keys()[pos]
		var x := 48 + pos * 341
		var count := state.line_count(line)
		main.label(root, Rect2(x,291,318,27), "%s  %d 张 · %s" % [Data.LINES[line],count, "已满奖励" if count >= 3 else ("二阶奖励已生效" if count >= 2 else "两张解锁奖励")], 15)
		main.progress(root, Rect2(x,327,318,7), count / 3.0)
		main.label(root, Rect2(x,336,321,20), Data.LINE_REWARDS[line], 12, main.MUTED)
	for column in state.development_offer.size():
		var id: String = state.development_offer[column]
		var spec: Array = Data.DEVELOPMENTS[id]
		var card: Panel = main.panel(root, Rect2(48 + column * 452,357,440,271), main.PANEL, main.BORDER, 7)
		main.icon(card, Rect2(25,22,52,52), "trust")
		main.label(card, Rect2(89,22,331,22), "%s · %s" % [Data.LINES[spec[1]],"稀有" if spec[2] else "常规"], 14, main.GOLD)
		main.brush_label(card, Rect2(89,46,331,43), spec[0], 30)
		main.paragraph(card, Rect2(26,112,389,73), spec[3], 18)
		main.button(card, Rect2(24,201,390,46), "选择项目", apply.bind(state.pick_development.bind(id)), true)


func market_screen(root: Control) -> void:
	main.brush_label(root, Rect2(48,229,743,52), "农贸市场 · 第 %d 轮 · %s" % [state.market_round,"免费" if state.market_price()==0 else "%d 金币" % state.market_price()], 37)
	main.button(root,Rect2(770,234,166,42),"结束选牌",apply.bind(state.leave_market))
	main.button(root, Rect2(947,234,222,42), "刷新候选 · 50 金币", apply.bind(state.refresh_market), false, state.refreshed or state.coins < 50 + state.market_price())
	main.button(root, Rect2(1185,234,207,42), "跳过 · +5 金币", apply.bind(state.skip))
	var count := state.offer.size()
	var column := minf(375, 1336.0 / count) if count > 0 else 0.0
	for i in count:
		var id: String = state.offer[i]
		var x := (1440 - count * column) * 0.5 + i * column
		var slot := Control.new()
		main.place(slot,root,Rect2(x + (column - 160)/2,285,160,224))
		var face := printed_face(slot,Rect2(Vector2.ZERO,slot.size),id,false)
		face.pivot_offset = slot.size * 0.5
		slot.mouse_entered.connect(hover_offer.bind(face,true))
		slot.mouse_exited.connect(hover_offer.bind(face,false))
		var info: Label = main.paragraph(root,Rect2(x+12,517,column-24,92),card_details(id),16)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.add_theme_constant_override("line_spacing",2)
		var half := (column-18)*0.5
		main.button(root, Rect2(x+5,611,half,42), "收入手牌", apply.bind(state.pick_card.bind(i)), true)
		main.button(root, Rect2(x+half+12,611,half,42), "卖掉 · +10 金币", apply.bind(state.sell_card.bind(i)))


func hover_offer(face: Panel, raised: bool) -> void:
	if face.has_meta("hover_tween"):
		var previous: Tween = face.get_meta("hover_tween")
		previous.kill()
	var tween := face.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	face.set_meta("hover_tween",tween)
	tween.tween_property(face,"position:y",-7.0 if raised else 0.0,0.14)
	tween.tween_property(face,"scale",Vector2.ONE * (1.025 if raised else 1.0),0.14)


func printed_face(parent: Control, bounds: Rect2, id: String, active: bool) -> Panel:
	var face: Panel = main.panel(parent,bounds,"#f1e7cf",main.CINNABAR if active else "#978568",4)
	var style: StyleBoxFlat = face.get_theme_stylebox("panel")
	style.set_border_width_all(3 if active else 1)
	style.shadow_size = 4
	style.shadow_color = Color("#1a201b66")
	var print := preload("res://scripts/printed_card.gd").new()
	print.font = main.brush_font
	print.title = Data.card_name(id)
	print.family = Data.group(id)
	print.caption = GROUP_LABEL[print.family]
	print.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.place(print,face,Rect2(Vector2.ZERO,bounds.size))
	return face


func card_details(id: String) -> String:
	var shape := Data.dims(id, false)
	var size_text := "占位 %d×%d" % [shape.x,shape.y]
	if Data.CROPS.has(id):
		var spec: Array = Data.CROPS[id]
		return "%s  ·  每 %d 天收获\n基准 %d，递减 %d，最低 %d\n%s" % [size_text,spec[3],spec[4],spec[5],spec[6],spec[8]]
	if Data.ANIMALS.has(id):
		var spec: Array = Data.ANIMALS[id]
		var grow: int = spec[3] - int(state.developments.has("clinic"))
		var fee := state.animal_feed() * state.feed_price() * grow
		return "%s  ·  %d 天出栏\n出栏 %d − 饲料 %d ≈ 净 %d\n%s" % [size_text,grow,spec[4],fee,spec[4] - fee,spec[6]]
	if Data.FACILITIES.has(id):
		return "占位 1×1\n%s" % Data.FACILITIES[id][3]
	if id in ["fertilizer","fatten","fodder"]:
		return "一次性 · 不占地\n%s" % Data.TOOLS[id][3]
	return "冷却 %d 天  ·  不占地\n%s" % [Data.TOOLS[id][1],Data.TOOLS[id][3]]


func mark(id: String) -> String:
	match Data.group(id):
		"crop": return id
		"animal": return "livestock"
		"facility": return "crate"
		_: return "labor"


func grid_screen(root: Control) -> void:
	main.brush_label(root, Rect2(48,220,720,44), "田块布局" if state.phase == "layout" else "九宫田 · 本月布局已锁定", 32)
	glows.clear()
	for row in 3:
		for col in 3:
			var cell := Vector2i(col,row)
			var point := GRID_ORIGIN + Vector2(col * CELL_SIZE.x,row * CELL_SIZE.y)
			var entry := state.board.at(cell)
			var fill := "#e8e6df"
			var text := coordinate(cell) + "   空地"
			var soil_status := "待放置" if state.phase == "layout" else ("可补位" if state.board.refill.has(cell) else "未开放补位")
			if not entry.is_empty():
				var id: String = entry["id"]
				fill = GROUP_COLOR[Data.group(id)]
				text = coordinate(cell) + "   " + Data.card_name(id)
				soil_status = position_status(entry)
			elif state.board.refill.has(cell):
				fill = "#d8ddd2"
			var tile: Panel = main.panel(root, Rect2(point, CELL_SIZE - Vector2(9,9)), fill, "#a7a293", 6)
			if not entry.is_empty() and entry["origin"] != cell:
				soil_status = "与 %s 相连  ·  %s" % [coordinate(entry["origin"]),soil_status]
			if not entry.is_empty():
				var id: String = entry.id
				var symbol := id
				if Data.CROPS.has(id):
					var soil := TextureRect.new()
					soil.texture = preload("res://portraits/ink_ui/seedbed.webp")
					soil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					soil.flip_h = (row+col)%2 == 1
					soil.mouse_filter = Control.MOUSE_FILTER_IGNORE
					main.place(soil,tile,Rect2(Vector2.ZERO,tile.size))
					if entry.get("ripe_day",-1) != state.clock():
						symbol = "seeds" if entry.age == 0 else "shoots"
				var art := TextureRect.new()
				art.texture = load("res://portraits/field/%s.webp" % symbol)
				art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				art.mouse_filter = Control.MOUSE_FILTER_IGNORE
				main.place(art,tile,Rect2(59,13,105,68))
				if entry.origin == sprout_at:
					art.pivot_offset = Vector2(52,65)
					art.scale = Vector2.ONE * 0.55
					art.create_tween().tween_property(art,"scale",Vector2.ONE,0.23)
			main.panel(tile,Rect2(7,5,112,24),"#f3ead6ed","#ac997c",2)
			main.label(tile,Rect2(12,6,107,22),text,15,main.INK)
			if not entry.is_empty() or state.phase != "layout":
				main.panel(tile,Rect2(8,81,205,21),"#f3ead6e0","#b4a285",1)
				main.label(tile,Rect2(9,80,203,23),soil_status,13,main.INK,HORIZONTAL_ALIGNMENT_CENTER)
			var hit: Button = main.button(tile,Rect2(Vector2.ZERO,tile.size),"",click_cell.bind(cell),false,state.phase not in ["layout","paused","running"])
			hit.gui_input.connect(cell_gui_input.bind(cell))
			hit.self_modulate.a = 0
			hit.tooltip_text = text + " · " + soil_status
			hit.set_drag_forwarding(Callable(),can_drop_seed.bind(cell),drop_seed.bind(cell))
			hit.mouse_entered.connect(preview.bind(cell))
			hit.mouse_exited.connect(clear_preview)
			if not entry.is_empty() and not entry["id"] in ["barn","workshop"]:
				timeline(tile, Rect2(12,102,200,6),entry.age,state.cycle(entry),not entry.get("in_nest",false) and (not Data.ANIMALS.has(entry.id) or state.weather < 3))
			var glow: Panel = main.panel(tile, Rect2(4,4,215,110), "#ffffff00", "#e9d691", 5)
			glow.hide()
			glows[cell] = glow
	sprout_at = Vector2i(-1,-1)
	var side: Panel = main.panel(root, Rect2(768,236,624,405), main.PANEL, main.BORDER, 7)
	main.section_heading(side, 624, "经营进度")
	timeline(side,Rect2(18,55,588,11),state.day,30)
	var status := "拖牌到空格布置；动物放下即入栏，鸡蛋可孵化成鸡卡。"
	if state.phase == "running":
		status = "每 %s 秒过一天。按空格暂停可补位或绑定道具。" % str(Run.SECONDS_PER_DAY).trim_suffix(".0")
	elif state.phase == "paused":
		status = "已暂停 · %s" % ("、".join(state.pause_reasons.slice(0,3)) if not state.pause_reasons.is_empty() else "可查看账本和布置补位")
	if practice and state.day >= 2:
		status = "练习完成：青菜已自动收获，金币已入账。"
	var notice: Label = main.paragraph(side, Rect2(18,77,586,57), state.day_notice if state.phase=="running" and not state.day_notice.is_empty() else status, 16)
	if state.phase=="running" and not state.day_notice.is_empty():
		notice.modulate.a = 0.35
		notice.create_tween().tween_property(notice,"modulate:a",1,0.25)
	main.label(side, Rect2(18,140,586,30), "本季净收入 %d / %d 金币 · %s Lv%d" % [state.quarter_income(),roundi(Data.TARGETS[state.quarter_index()] * state.target_multiplier()),Data.STYLES[state.archetype][0],state.mastery(state.archetype)], 16)
	var selection := message if not message.is_empty() else selection_hint()
	main.paragraph(side, Rect2(18,183,586,63), selection, 16, main.GREEN)
	main.button(side, Rect2(18,253,117,37), "旋转卡位", rotate_selection, false, state.phase == "running" or (selected < 0 and moving.x < 0))
	main.button(side, Rect2(145,253,117,37), "取消选择", deselect, false, selected == -1 and moving.x < 0)
	main.button(side, Rect2(274,253,130,37), "库存与日志", show_log)
	if state.eggs > 0:
		var egg_busy: bool = state.phase not in ["layout","paused","running"]
		main.button(side, Rect2(18,303,164,35), "卖蛋 · +%d" % state.egg_price(), sell_egg, false, egg_busy)
		main.button(side, Rect2(192,303,156,35), "孵化 · %d 枚（%d%%）" % [state.eggs, roundi(state.egg_hatch_rate()*100)], hatch_egg, false, egg_busy or not state.allows_card("chicken"))
	if state.manure > 0:
		main.button(side, Rect2(365,303,241,35), "使用牛粪 · %d" % state.manure, select_hand.bind(-2), false, state.phase == "running")
	var action := "开始经营" if state.phase == "layout" else ("继续经营" if state.phase == "paused" else "暂停经营 · 空格")
	if practice and state.day >= 2:
		main.button(side, Rect2(18,348,588,42), "练习完成 · 去市场", main.enter_farm, true)
	else:
		main.button(side, Rect2(18,348,588,42), action, toggle_clock, true, (practice and state.board.entries.is_empty()))
		if state.phase == "layout" and state.board.entries.is_empty():
			main.label(side, Rect2(18,307,586,32), "建议先摆一张作物或动物卡，再开始经营。", 14, main.RED)


func coordinate(cell: Vector2i) -> String:
	return "%s%d" % ["ABC"[cell.x],cell.y + 1]


func position_status(entry: Dictionary) -> String:
	var id: String = entry["id"]
	if Data.CROPS.has(id) and entry["harvests"] > 0 and entry["age"] == 0:
		return "刚收获 · 第 %d 茬" % entry["harvests"]
	if id == "barn":
		return "下月市场四选一"
	if id == "workshop":
		return "相邻原料加工加成"
	if Data.ANIMALS.has(id) and state.weather >= 3 and state.phase in ["running","paused"]:
		return "%d / %d 天 · 停滞" % [entry["age"],state.cycle(entry)]
	return "%d / %d 天%s" % [entry["age"],state.cycle(entry)," · 虫灾" if entry["pests"] else ""]


func selection_hint() -> String:
	if selected == -2:
		return "点一块作物格，把牛粪作为肥料。"
	if moving.x >= 0:
		return "调整 %s 的位置。旋转后再点目标格。" % coordinate(moving)
	var card := state.hand_card(selected)
	if card.is_empty():
		return "空出来的动物格可以补位。摆下的牌会消耗，记得留备选。"
	return "已选%s。%s" % [Data.card_name(card["id"]),card_details(card["id"]).replace("\n","  ")]


func preview(cell: Vector2i, drag_uid: int = -1) -> void:
	clear_preview()
	var shape := Vector2i.ONE
	var legal := false
	var uid := drag_uid if drag_uid >= 0 else selected
	var card := state.hand_card(uid)
	if uid == -2:
		legal = state.tool_target_valid("fertilizer", state.board.at(cell))
	elif drag_uid < 0 and moving.x >= 0:
		var entry := state.board.at(moving)
		shape = Data.dims(entry["id"], rotated)
		legal = state.board.can_place(shape, cell, false, entry)
	elif not card.is_empty():
		if Data.TOOLS.has(card["id"]):
			legal = state.can_bind(uid,cell)
		else:
			shape = Data.dims(card["id"], rotated if uid == selected else false)
			legal = state.can_place_card(uid, cell, rotated if uid == selected else false)
	else:
		return
	var area := Rect2i(cell,shape)
	for occupied in glows:
		if area.has_point(occupied):
			var glow: Panel = glows[occupied]
			var edge := Color("#4f8454" if legal else "#c44f39")
			var style := StyleBoxFlat.new()
			style.bg_color = Color(edge,0.16)
			style.border_color = edge
			style.set_border_width_all(3)
			style.set_corner_radius_all(5)
			glow.add_theme_stylebox_override("panel",style)
			glow.show()


func clear_preview() -> void:
	for glow in glows.values():
		if is_instance_valid(glow):
			glow.hide()


func cell_gui_input(event: InputEvent, cell: Vector2i) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var entry := state.board.at(cell)
		var label := Data.card_name(entry["id"]) if not entry.is_empty() else ""
		if state.return_to_hand(cell):
			selected = -1
			moving = Vector2i(-1,-1)
			message = "%s 已收回手牌。" % label
			changed()
		get_viewport().set_input_as_handled()


func click_cell(cell: Vector2i) -> void:
	message = ""
	if selected == -2:
		if state.use_manure(cell):
			selected = -1
		else:
			message = "这格目前无法用牛粪。"
	elif moving.x >= 0:
		if state.move_entry(moving, cell, rotated):
			moving = Vector2i(-1,-1)
		else:
			message = "位置无效：占地越界或与其他卡重叠。"
	elif selected >= 0:
		var card := state.hand_card(selected)
		if not card.is_empty():
			if card.id == "hoe" and card.ready <= state.clock() and state.tool_target_valid("hoe",state.board.at(cell)):
				var frame: Panel = main.modal("铲除这格作物？","锄头 · "+coordinate(cell),265)
				main.button(frame,Rect2(70,155,235,52),"保留作物",main.close_modal)
				main.button(frame,Rect2(346,155,235,52),"确认铲除",confirm_hoe.bind(selected,cell),true)
				return
			var good := state.bind_tool(selected,cell) if Data.TOOLS.has(card["id"]) else state.place_card(selected,cell,rotated)
			if good and not Data.TOOLS.has(card["id"]):
				sprout_at = cell
			if good:
				selected = -1
			else:
				message = "肥料只能施给符合条件的作物。" if card["id"] == "fertilizer" else "这个位置不能使用所选卡。检查占地、冷却或补位范围。"
	else:
		var entry := state.board.at(cell)
		if not entry.is_empty() and state.phase == "layout":
			moving = entry["origin"]
			var shape: Vector2i = entry["shape"]
			rotated = shape != Data.dims(entry["id"], false)
		elif not entry.is_empty():
			message = card_details(entry["id"]).replace("\n","  ")
	changed()


func confirm_hoe(uid: int, cell: Vector2i) -> void:
	main.close_modal()
	selected = -1
	apply(state.use_item.bind(uid,cell))


func select_hand(uid: int) -> void:
	selected = uid if selected != uid else -1
	rotated = false
	moving = Vector2i(-1,-1)
	message = ""
	var card := state.hand_card(uid)
	if card.get("id") in ["fodder","abacus"]:
		if state.bind_tool(uid,Vector2i(-1,-1)):
			if card["id"] == "fodder":
				message = "草料已用完，饲料库存 +12。"
			selected = -1
		else:
			message = "这张道具现在无法使用。"
	changed()


func rotate_selection() -> void:
	rotated = not rotated
	message = "放置方向：%s" % ("已旋转" if rotated else "原方向")
	render()


func deselect() -> void:
	selected = -1
	moving = Vector2i(-1,-1)
	rotated = false
	message = ""
	render()


func start_simulation() -> void:
	selected = -1
	moving = Vector2i(-1,-1)
	message = ""
	apply(state.start_run)


func toggle_clock() -> void:
	if state.phase == "running":
		apply(state.pause_run)
	else:
		start_simulation()


func turn_hand(offset: int) -> void:
	hand_page += offset
	render()


func hand_bar(root: Control) -> void:
	var tray := Control.new()
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.place(tray,root,Rect2(48,667,1344,188))
	main.brush_label(tray, Rect2(17,10,400,31), "手牌  %d 张" % state.hand.size(), 22, main.INK)
	if state.hand.is_empty():
		main.label(tray, Rect2(17,49,900,47), "暂无手牌", 15, main.MUTED)
	var pages := maxi(1,ceili(state.hand.size()/12.0))
	hand_page = clampi(hand_page,0,pages-1)
	if pages > 1:
		main.button(tray,Rect2(1000,0,139,33),"上一页",turn_hand.bind(-1),false,hand_page==0)
		main.button(tray,Rect2(1144,0,167,33),"%d/%d 下一页" % [hand_page+1,pages],turn_hand.bind(1),false,hand_page==pages-1)
	var cards := state.hand.slice(hand_page*12,(hand_page+1)*12)
	var count := cards.size()
	var step := minf(100, 1140.0 / maxi(1, count - 1))
	var left := (1344 - (count - 1) * step - 100) / 2.0
	var interactive := state.phase in ["layout","paused"]
	for i in count:
		var card: Dictionary = cards[i]
		var id: String = card["id"]
		var uid: int = card["uid"]
		var group := Data.group(id)
		var arc := (2.0 * i - count + 1) / maxi(count - 1, 1)
		var base := Vector2(left + i * step, 35 + 7 * arc * arc)
		var cooldown := maxi(0, card["ready"] - state.clock())
		var active := uid == selected
		var face := printed_face(tray, Rect2(base,Vector2(100,140)),id,active)
		face.pivot_offset = Vector2(50,136)
		if active or cooldown > 0 or card.has("bound"):
			var ribbon: Panel = main.panel(face,Rect2(4,112,92,22),main.PINE,main.BORDER,1)
			main.label(ribbon,Rect2(0,0,92,22),"已选中" if active else ("冷却 %d 天" % cooldown if cooldown else "已绑定"),13,main.PARCHMENT,HORIZONTAL_ALIGNMENT_CENTER)
		if cooldown > 0:
			face.modulate = Color("#c9c8bc")
		var tilt := deg_to_rad(4.0 * arc)
		face.rotation = tilt
		if hand_poses.has(uid):
			var pose: Array = hand_poses[uid]
			face.position = pose[0]
			face.rotation = pose[1]
			face.scale = pose[2]
		hand_faces[uid] = {"face":face,"base":base,"tilt":tilt,"index":i,"tween":null}
		# Fixed hit strips keep the pointer steady while the paintings move.
		var hit := Button.new()
		hit.flat = true
		hit.self_modulate.a = 0
		hit.tooltip_text = Data.card_name(id) + "\n" + card_details(id)
		hit.disabled = not interactive
		hit.focus_mode = Control.FOCUS_NONE if hit.disabled else Control.FOCUS_ALL
		hit.mouse_default_cursor_shape = Control.CURSOR_ARROW if hit.disabled else Control.CURSOR_POINTING_HAND
		hit.z_index = 50
		main.place(hit,tray,Rect2(base.x,35,step if i < count - 1 else 100,145))
		hit.mouse_entered.connect(hand_attention.bind(uid,true,false))
		hit.mouse_exited.connect(hand_attention.bind(uid,false,false))
		hit.focus_entered.connect(hand_attention.bind(uid,true,true))
		hit.focus_exited.connect(hand_attention.bind(uid,false,true))
		hit.pressed.connect(main.game_audio.click)
		hit.pressed.connect(select_hand.bind(uid))
		if interactive and id not in ["fodder","abacus"]:
			hit.set_drag_forwarding(begin_seed_drag.bind(hit,uid),Callable(),Callable())
	animate_hand()


func begin_seed_drag(_position: Vector2, hit: Control, uid: int) -> Variant:
	var card := state.hand_card(uid)
	if card.is_empty() or card.id in ["fodder","abacus"]:
		return null
	var ghost := Control.new()
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	printed_face(ghost,Rect2(-44,-108,88,123),card["id"],true)
	hit.set_drag_preview(ghost)
	return uid


func can_drop_seed(_position: Vector2, data: Variant, cell: Vector2i) -> bool:
	if not data is int or state.hand_card(data).is_empty():
		return false
	preview(cell,data)
	if Data.TOOLS.has(state.hand_card(data).id):
		return state.can_bind(data,cell)
	return state.can_place_card(data,cell,rotated if selected == data else false)


func drop_seed(position_in_cell: Vector2, data: Variant, cell: Vector2i) -> void:
	if can_drop_seed(position_in_cell,data,cell):
		if selected != data:
			rotated = false
		selected = data
		moving = Vector2i(-1,-1)
		main.game_audio.click()
		click_cell(cell)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		clear_preview()


func hand_attention(uid: int, entered: bool, keyboard: bool) -> void:
	if keyboard:
		if entered or hand_focus == uid:
			hand_focus = uid if entered else -1
	elif entered or hand_hover == uid:
		hand_hover = uid if entered else -1
	animate_hand()


func animate_hand() -> void:
	var lead := hand_hover if hand_hover >= 0 else hand_focus
	if lead < 0:
		lead = selected
	for uid in hand_faces:
		var slot: Dictionary = hand_faces[uid]
		var face: Panel = slot.face
		var raised: bool = uid == lead or uid == selected
		var target: Vector2 = slot.base
		if raised:
			target.y -= 23 if uid == lead else 15
		elif hand_faces.has(lead):
			var distance: int = slot.index - hand_faces[lead].index
			target.x += signi(distance) * maxf(0, 19 - 6 * absi(distance))
		face.z_index = 32 if uid == lead else (30 if raised else slot.index)
		if slot.tween:
			slot.tween.kill()
		var tween := face.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		slot.tween = tween
		tween.tween_property(face,"position",target,0.15)
		tween.tween_property(face,"rotation",0.0 if raised else slot.tilt,0.15)
		tween.tween_property(face,"scale",Vector2.ONE * (1.06 if raised else 1.0),0.15)

func settlement_screen(root: Control) -> void:
	var ledger := state.ledger
	var frame: Panel = main.panel(root,Rect2(48,237,1344,414),main.PANEL,main.BORDER,8)
	main.section_heading(frame,1344,"月度账本 · 第 %d 月" % state.month)
	var return_value: int = ledger.get("net", 0)
	main.brush_label(frame,Rect2(29,55,673,67),"本月净收入 %d 金币" % return_value,39,main.GOLD)
	var weather_lines := PackedStringArray()
	for i in Data.WEATHER.size():
		weather_lines.append("%s %d 天" % [Data.WEATHER[i],state.weather_counts[i]])
	main.label(frame,Rect2(32,132,1256,32),"   /   ".join(weather_lines),16,main.MUTED)
	main.paragraph(frame,Rect2(32,184,656,121),"作物 +%d  ·  动物出栏 +%d  ·  月末折算 +%d\n派生品 +%d  ·  补贴等 +%d  ·  市场卖牌 +%d\n补购饲料 −%d  ·  市场花费 −%d" % [ledger["crop"],ledger["animal"],ledger["partial"],ledger["goods"],ledger["bonus"],ledger["market"],ledger["feed_cost"],ledger["spent"]],18)
	if state.phase == "preview":
		var upcoming: Array = Data.EVENTS[state.preview_next_event()]
		var preview_frame: Panel = main.panel(frame,Rect2(716,52,596,227), main.JADE_WASH, "#a4ac83", 6)
		main.brush_label(preview_frame,Rect2(19,22,551,49),"下月预告 · %s" % upcoming[0],33)
		main.paragraph(preview_frame,Rect2(22,91,552,91),upcoming[2],18)
		main.button(frame,Rect2(955,323,356,54),"挑选村庄发展" if state.month%3==0 else "进入下月市场",apply.bind(state.show_development),true)
	elif state.phase == "settle":
		main.label(frame,Rect2(718,77,587,43),"季末清场，下季重新抓牌。" if state.month%3==0 else "月末清场。道具留下，九格下月重新布局。",18,main.GREEN)
		main.button(frame,Rect2(955,323,356,54),"前往年度集市" if state.month == 12 else "查看剧情与下月预告",apply.bind(state.close_ledger),true)


func save_now() -> void:
	main.write_save()
	render()


func sell_egg() -> void:
	if state.use_egg(false):
		message = state.last_result
		changed()
	else:
		message = "现在无法卖蛋。"


func hatch_egg() -> void:
	if state.use_egg(true):
		message = state.last_result
		changed()
	else:
		message = "现在无法孵化：确认鸡蛋数量与流派限制。"


func apply(action: Callable) -> void:
	if not action.call():
		return
	message = ""
	changed()


func show_log() -> void:
	var frame: Panel = main.modal("库存与日志","九宫田",560)
	main.label(frame,Rect2(32,105,596,32),"棉花 %d · 羊毛 %d · 棉布 %d · 加工品 %d" % [state.stock["cotton"].size(),state.stock["wool"].size(),state.stock["cloth"].size(),state.stock["processed"].size()],16)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main.place(scroll,frame,Rect2(32,155,596,295))
	var entries := VBoxContainer.new()
	entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entries.add_theme_constant_override("separation",8)
	scroll.add_child(entries)
	for line in state.logs:
		var text := Label.new()
		text.text = line
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_theme_color_override("font_color",Color(main.INK))
		entries.add_child(text)
	main.button(frame,Rect2(32,480,211,44),"出售全部仓库产品",sell_inventory,false,state.phase not in ["layout","paused"] or state.stock.values().all(func(items: Array) -> bool: return items.is_empty()))
	main.button(frame,Rect2(459,480,169,44),"返回九宫田",main.close_modal).grab_focus()


func sell_inventory() -> void:
	main.close_modal()
	apply(state.sell_inventory)
	show_log()


func show_rules() -> void:
	var frame: Panel = main.modal("如何经营","九宫田",430)
	main.paragraph(frame,Rect2(32,116,596,220),"每季选定重点发展方向。每月有六轮免费选牌，额外轮次花费从十金币起逐次翻倍，再把手牌摆进田块。点击手牌和格子查看放置轮廓。大件可以旋转。\n\n每 2 秒过一天，空格暂停或继续。冷却中的道具可拖到目标格，锄头需手动确认。作物自动反复收获，动物出栏后可用另一张卡补位，锄头也能清作物格。草料、肥料和育肥散成功使用后消耗一张，其他道具按天冷却。\n\n每季末选一次村庄发展并清空手牌。十二个月后按金币评级：B 级 8000，A 级 11000，S 级 14000。",17)
	main.button(frame,Rect2(459,357,169,44),"返回九宫田",main.close_modal).grab_focus()
