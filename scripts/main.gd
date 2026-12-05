extends Control

const Run := preload("res://scripts/run_state.gd")
const BoardRun := preload("res://scenes/board_run.tscn")
const Profile := preload("res://scripts/profile.gd")
const GameAudio := preload("res://scripts/game_audio.gd")
const PrologueArt := preload("res://scripts/prologue_art.gd")
const Story := preload("res://scripts/story_script.gd")
const UiIcon := preload("res://scripts/ui_icon.gd")
const INK := "#232420"
const MUTED := "#54544e"
const GOLD := "#795330"
const GREEN := "#495951"
const RED := "#874c38"
const CINNABAR := "#86522e"
const BORDER := "#a6a398"
const PANEL := "#f8f7f1ee"
const PARCHMENT := "#fbfaf5"
const WASH := "#e8e6df"
const PINE := "#333531"
const JADE_WASH := "#e7e7e0"
const FINE_GOLD := "#af8758"
const PORTRAITS := {
 "送信人":["postman"], "水果店老板":["boss"], "游客":["visitor"], "外孙女":["granddaughter"],
 "周伯": [
  "grandpa1",
  "grandpa2",
  "grandpa3",
  "grandpa4"
 ],
 "周小满": [
  "daughter1",
  "daughter2"
 ],
 "老陈": [
  "chen1",
  "chen2"
 ],
 "小林": [
  "lin1",
  "lin2",
  "lin3"
 ]
}

var run: Run
var board: Control
var overlay: Control
var font := SystemFont.new()
var brush_font := SystemFont.new()

var prologue: Control
var prologue_page := -1
var dialogue_kind := ""
var dialogue_lines: Array = []
var dialogue_chapter := ""
var dialogue_location := -1
var fullscreen_button: Button
var game_audio := GameAudio.new()
var save_status := ""
var in_game := false
var saved_game: Run
var run_view: Control
var practice_mode := false


func _ready() -> void:
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "PingFang SC", "Arial"])
	brush_font.font_names = PackedStringArray(["KaiTi", "STKaiti", "Kaiti SC", "SimSun", "Noto Serif CJK SC", "Microsoft YaHei UI"])
	var village_theme := Theme.new()
	village_theme.default_font = font
	village_theme.set_stylebox("normal", "LineEdit", box_style(PARCHMENT, BORDER))
	village_theme.set_stylebox("focus", "LineEdit", box_style("#ffffff00", GREEN))
	village_theme.set_color("font_color", "LineEdit", Color(INK))
	village_theme.set_color("caret_color", "LineEdit", Color(INK))
	village_theme.set_color("font_selected_color", "LineEdit", Color(PARCHMENT))
	village_theme.set_color("selection_color", "LineEdit", Color(GREEN))
	for direction in ["up", "down"]:
		village_theme.set_color(direction + "_icon_modulate", "SpinBox", Color(INK))
		village_theme.set_color(direction + "_hover_icon_modulate", "SpinBox", Color(CINNABAR))
		village_theme.set_color(direction + "_pressed_icon_modulate", "SpinBox", Color(GREEN))
		village_theme.set_color(direction + "_disabled_icon_modulate", "SpinBox", Color("#8d8574"))
	theme = village_theme
	add_child(game_audio)
	get_tree().auto_accept_quit = false
	var game_data := Profile.read_game()
	if not game_data.is_empty():
		var candidate := Run.new()
		if candidate.restore_state(game_data):
			saved_game = candidate
	install_fullscreen_control()
	show_menu()


func box_style(fill: String, border: String, radius: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(fill)
	style.border_color = Color(border)
	style.set_border_width_all(1)
	style.set_corner_radius_all(mini(radius, 2))
	style.content_margin_left = 5
	style.content_margin_right = 5
	return style


func place(node: Control, parent: Control, bounds: Rect2) -> void:
	node.position = bounds.position
	node.size = bounds.size
	parent.add_child(node)


func panel(parent: Control, bounds: Rect2, fill: String = PANEL, border: String = BORDER, radius: int = 2) -> Panel:
	var node := Panel.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var surface := box_style(fill, border, radius)
	if fill == PANEL:
		surface.shadow_color = Color("#51473333")
		surface.shadow_size = 3
		surface.shadow_offset = Vector2(0, 2)
	node.add_theme_stylebox_override("panel", surface)
	place(node, parent, bounds)
	return node


func label(parent: Control, bounds: Rect2, value: String, size_px: int = 16, color: String = INK, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var node := Label.new()
	node.text = value
	node.horizontal_alignment = align as HorizontalAlignment
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_color_override("font_color", Color(color))
	node.add_theme_font_size_override("font_size", size_px)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(node, parent, bounds)
	return node


func brush_label(parent: Control, bounds: Rect2, value: String, size_px: int, tint: String = INK, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var node := label(parent, bounds, value, size_px, tint, align)
	node.add_theme_font_override("font", brush_font)
	return node


func section_heading(parent: Control, width: int, title: String) -> void:
	panel(parent, Rect2(15, 12, 4, 24), CINNABAR, CINNABAR, 0)
	brush_label(parent, Rect2(28, 6, width - 45, 39), title, 26)


func icon(parent: Control, bounds: Rect2, kind: String, pigment: String = PINE) -> void:
	var graphic := UiIcon.new()
	graphic.kind = kind
	graphic.pigment = Color(pigment)
	graphic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(graphic, parent, bounds)


func progress(parent: Control, bounds: Rect2, ratio: float, pigment: String = GREEN) -> void:
	panel(parent, bounds, "#d9c9a6", "#c8b896", 4)
	if ratio > 0.0:
		panel(parent, Rect2(bounds.position, Vector2(bounds.size.x * minf(1.0, ratio), bounds.size.y)), pigment, pigment, 4)


func ink_stroke(tint: String) -> StyleBoxTexture:
	var stroke := StyleBoxTexture.new()
	stroke.texture = preload("res://portraits/ink_ui/stroke.png")
	stroke.modulate_color = Color(tint)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		stroke.set_texture_margin(side, 12 if side == SIDE_LEFT else 20)
		stroke.set_content_margin(side, 6)
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		stroke.set_texture_margin(side, 6)
		stroke.set_content_margin(side, 2)
	return stroke


func button(parent: Control, bounds: Rect2, title: String, action: Callable, accent: bool = false, disabled: bool = false) -> Button:
	var node := Button.new()
	node.text = title
	node.disabled = disabled
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var text_color := "#fff1d4" if accent else "#faf5e9"
	node.add_theme_color_override("font_color", Color(text_color))
	node.add_theme_color_override("font_hover_color", Color(text_color))
	node.add_theme_color_override("font_pressed_color", Color(text_color))
	node.add_theme_color_override("font_focus_color", Color("#ffdda2"))
	node.add_theme_color_override("font_disabled_color", Color("#645c4f"))
	node.add_theme_font_override("font", brush_font)
	node.add_theme_font_size_override("font_size", 18)
	node.add_theme_stylebox_override("normal", ink_stroke("#584743" if accent else "#555451"))
	node.add_theme_stylebox_override("hover", ink_stroke("#6f5549" if accent else "#65605a"))
	node.add_theme_stylebox_override("pressed", ink_stroke("#423633" if accent else "#484540"))
	node.add_theme_stylebox_override("disabled", ink_stroke("#d2d0c8"))
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	node.pressed.connect(game_audio.click)
	node.pressed.connect(action)
	place(node, parent, bounds)
	return node


func show_menu() -> void:
	close_modal()
	clear_prologue_page()
	clear_run_view()
	in_game = false
	game_audio.play_music("title")
	replace_board()
	var artwork := TextureRect.new()
	artwork.texture = preload("res://portraits/ink_ui/river.webp")
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(artwork, board, Rect2(0, 0, 1440, 900))
	var cover := Control.new()
	place(cover, board, Rect2(96, 122, 510, 655))
	brush_label(cover, Rect2(32, 28, 450, 42), "河 湾 村  ·  九 宫 田", 25, GOLD)
	brush_label(cover, Rect2(24, 74, 490, 130), "麦穗余晖", 103, INK)
	panel(cover, Rect2(40, 222, 70, 2), FINE_GOLD, FINE_GOLD, 0)
	var start := button(cover, Rect2(30, 291, 282, 62), "开始游戏", confirm_new_game, saved_game == null)
	var next := button(cover, Rect2(30, 371, 282, 62), "继续游戏", continue_game, saved_game != null, saved_game == null)
	var summary := "暂无九宫田存档" if saved_game == null else "%s  ·  %d 金币" % [saved_game.date_label(), saved_game.coins]
	label(cover, Rect2(44, 435, 300, 32), summary, 15, MUTED)
	button(cover, Rect2(30, 492, 282, 54), "关闭游戏", quit_game)
	if saved_game != null:
		next.grab_focus()
	else:
		start.grab_focus()


func confirm_new_game() -> void:
	if saved_game == null:
		start_prologue()
		return
	var frame := modal("开始新游戏", "存档", 300)
	paragraph(frame, Rect2(32, 122, 596, 68), "正式开局后，新游戏会替换当前九宫田存档。")
	button(frame, Rect2(276, 220, 152, 44), "取消", close_modal).grab_focus()
	button(frame, Rect2(442, 220, 186, 44), "开始新游戏", start_prologue, true)


func continue_game() -> void:
	if saved_game == null:
		return
	run = saved_game
	enter_farm()


func write_save() -> bool:
	if Profile.write_game(run.save_state()) != OK:
		save_status = "存档写入失败"
		return false
	saved_game = run
	Profile.write_mastery(run.mastery_record)
	save_status = "进度已保存"
	return true


func save_and_return() -> void:
	if write_save():
		show_menu()
	else:
		refresh()
		show_pending_event()


func quit_game() -> void:
	if in_game and not write_save():
		close_modal()
		refresh()
		show_pending_event()
		return
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


func replace_board() -> void:
	if is_instance_valid(board):
		remove_child(board)
		board.queue_free()
	board = Control.new()
	board.visible = not is_instance_valid(prologue)
	place(board, self, Rect2(0, 0, 1440, 900))


func start_prologue() -> void:
	close_modal()
	clear_run_view()
	run = Run.new(-1, Profile.read_mastery())
	in_game = false
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	game_audio.play_music("story")
	dialogue_kind = "opening"
	render_dialogue(0)


func render_dialogue(page: int) -> void:
	clear_prologue_page()
	prologue_page = page
	var opening := dialogue_kind == "opening"
	var ending := dialogue_kind == "ending"
	var total := Story.OPENING.size() if opening else dialogue_lines.size()
	var choice_event: bool = dialogue_kind == "event" and run.story_queue[0] == "phone"
	var final_choice := ending and run.final_home.is_empty()
	var choosing := (choice_event or final_choice) and page == total
	var speaker: String
	var line: String
	var chapter := dialogue_chapter
	var location := dialogue_location
	if opening:
		var opening_line: Array = Story.OPENING[page]
		chapter = opening_line[0]
		location = opening_line[1]
		speaker = opening_line[2]
		line = opening_line[3]
	elif choosing:
		speaker = "抉择"
		line = "接下来，周伯要怎么做？"
	else:
		speaker = dialogue_lines[page][0]
		line = dialogue_lines[page][1]
		if dialogue_kind == "event" and dialogue_lines[page].size() == 4 and run.coins >= 1800:
			line = dialogue_lines[page][3]

	prologue = Control.new()
	add_child(prologue)
	prologue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := "scene_station_station"
	if opening:
		bg = Story.OPENING[page][4]
	elif dialogue_kind == "event":
		bg = dialogue_lines[mini(page, total - 1)][2]
	elif ending:
		bg = "scene_phonecall"
		for index in range(mini(page,total-1),-1,-1):
			if dialogue_lines[index].size() > 2:
				bg = dialogue_lines[index][2]
				break
	var art := TextureRect.new()
	var letter := bg.begins_with("guide_leter_")
	var title_card := bg.begins_with("guide_") and not letter
	art.texture = preload("res://portraits/ink_ui/river.webp") if letter else load("res://portraits/story/%s.webp" % bg)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if title_card else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prologue.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var surface := Control.new()
	if not choosing:
		surface.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		surface.gui_input.connect(on_prologue_art_input)
	prologue.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if is_instance_valid(board):
		board.hide()
		board.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED

	var speaker_in_art := bg == "scene_moon_letter" and speaker == "周伯"
	if PORTRAITS.has(speaker) and not letter and not speaker_in_art:
		show_portrait(speaker,chapter)
	if dialogue_kind == "event" and run.story_queue[0] == "station_open" and page == 0:
		show_bus()
	if letter:
		var entries: Array = Story.OPENING if opening else dialogue_lines
		var key := bg.get_basename().rsplit("_",true,1)[0] + "_"
		var first := page
		var last := page
		while first > 0 and str(entries[first-1][-1]).begins_with(key):
			first -= 1
		while last+1 < entries.size() and str(entries[last+1][-1]).begins_with(key):
			last += 1
		var sheet := preload("res://scripts/letter_reader.gd").new()
		prologue.add_child(sheet)
		sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sheet.daughter_view = key == "guide_leter_2_"
		sheet.configure(brush_font,line,speaker,page-first+1,last-first+1,page==first)
		sheet.navigate.connect(turn_dialogue)
		if page > 0:
			button(prologue,Rect2(55,806,140,42),"上一页",turn_dialogue.bind(-1))
	if opening or (ending and not choosing):
		var skip := button(prologue, Rect2(0, 0, 137, 42), "跳过序章" if opening else ("前往选择" if final_choice else "跳到结算"), start_training if opening else (skip_final_call if final_choice else finish_ending))
		skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		skip.offset_left = -165
		skip.offset_right = -28
		skip.offset_top = 26
		skip.offset_bottom = 68

	if title_card:
		var forward := button(prologue,Rect2(0,0,145,42),"继续  →",turn_dialogue.bind(1),true)
		forward.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT,Control.PRESET_MODE_KEEP_SIZE,35)
		forward.grab_focus()
		if page > 0:
			var back := button(prologue,Rect2(0,0,145,42),"上一页",turn_dialogue.bind(-1))
			back.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT,Control.PRESET_MODE_KEEP_SIZE,35)
		return
	if letter:
		return

	var height := 252 if choosing else 223
	var reader := panel(prologue, Rect2(0, 0, 1060, height), "#f6f5ef", "#5d5943", 7)
	reader.mouse_filter = Control.MOUSE_FILTER_STOP
	reader.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	reader.offset_left = -530
	reader.offset_right = 530
	reader.offset_top = -height - 34
	reader.offset_bottom = -34
	panel(reader, Rect2(12, 12, 1036, height - 24), "#ffffff00", "#c3a878", 4)
	panel(reader, Rect2(12, 12, 1036, 42), PINE, PINE, 3)
	brush_label(reader, Rect2(35, 20, 804, 26), chapter, 20, "#f0dca5")
	if not choosing:
		label(reader, Rect2(879, 20, 145, 26), "%d / %d" % [page + 1, total], 14, PARCHMENT, HORIZONTAL_ALIGNMENT_RIGHT)
	brush_label(reader, Rect2(34, 54, 971, 43), speaker, 34, RED)
	paragraph(reader, Rect2(36, 103, 985, 70), line, 21, INK)
	if choosing and final_choice:
		button(reader, Rect2(34,155,487,43),"拒绝进城 · 留在河湾村",choose_final_home.bind("stay"),true).grab_focus()
		button(reader, Rect2(536,155,487,43),"接受进城 · 陪伴家人",choose_final_home.bind("city"))
		return
	if choosing:
		button(reader, Rect2(34, 155, 487, 43), "婉拒小满的资助", resolve_story_choice.bind(0), true).grab_focus()
		button(reader, Rect2(536, 155, 487, 43), "接受小满的帮助", resolve_story_choice.bind(1))
		return

	label(reader, Rect2(36, 167, 425, 37), "点击画面继续", 14, MUTED)
	if page > 0:
		button(reader, Rect2(697, 165, 119, 43), "上一句", turn_dialogue.bind(-1))
	var next_text := "继续剧情  →"
	if page == total - 1:
		if opening:
			next_text = "开始新手教程  →"
		elif ending:
			next_text = "作出选择  →" if final_choice else "查看结算  →"
		else:
			next_text = "作出选择  →" if choice_event else "继续经营  →"
	button(reader, Rect2(837, 165, 187, 43), next_text, turn_dialogue.bind(1), true).grab_focus()


func show_portrait(speaker: String, chapter: String) -> void:
	var left := speaker == "周伯"
	var portrait := Control.new()
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prologue.add_child(portrait)
	portrait.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	portrait.offset_left = -510 if left else 110
	portrait.offset_right = portrait.offset_left + 400
	portrait.offset_top = -690
	portrait.offset_bottom = -166
	var picture := TextureRect.new()
	var expressions: Array = PORTRAITS[speaker]
	var pose: String = expressions[prologue_page % expressions.size()]
	if dialogue_kind == "ending":
		pose = "grandpa2" if speaker == "周伯" else expressions[0]
	if speaker == "周伯":
		match chapter:
			"村口 · 捎封回信": pose = "grandpa2"
			"留下来的人": pose = "grandpa1"
			"第一年 · 挑菜进镇": pose = "grandpa3"
			"第一年 · 第一班车","七月 · 小林回村": pose = "grandpa4"
	elif speaker == "小林" and chapter == "七月 · 小林回村":
		pose = "lin3"
	picture.texture = load("res://portraits/story/%s.png" % pose)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://portraits/portrait_ink.gdshader")
	picture.material = ink
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(picture, portrait, Rect2(Vector2.ZERO, portrait.size))


func show_bus() -> void:
	var bus := panel(prologue, Rect2(-126, 522, 121, 42), "#496e59", GOLD, 5)
	for window in 4:
		panel(bus, Rect2(10 + window * 23, 6, 17, 15), "#dfdfad", GOLD, 2)
	for wheel in [15, 85]:
		panel(bus, Rect2(wheel, 32, 16, 16), INK, INK, 8)
	bus.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC).tween_property(bus, "position:x", 690.0, 2.2)


func show_ticket() -> void:
	var ticket := panel(prologue, Rect2(0, 0, 258, 135), "#f0e0bf", "#8e8064")
	ticket.set_anchors_preset(Control.PRESET_CENTER)
	ticket.offset_left = -129
	ticket.offset_right = 129
	ticket.offset_top = -85
	ticket.offset_bottom = 50
	panel(ticket, Rect2(0, 0, 258, 7), CINNABAR, CINNABAR, 0)
	brush_label(ticket, Rect2(21, 18, 213, 51), "返程车票", 33)
	panel(ticket, Rect2(22, 77, 214, 1), BORDER, BORDER, 0)
	label(ticket, Rect2(22, 89, 214, 28), "小满发来的照片", 15, MUTED)


func clear_prologue_page() -> void:
	if is_instance_valid(prologue):
		remove_child(prologue)
		prologue.queue_free()
		prologue = null
		if is_instance_valid(board):
			board.show()
			board.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED


func on_prologue_art_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		game_audio.click()
		turn_dialogue(1)


func turn_dialogue(step: int) -> void:
	var next := prologue_page + step
	var total := Story.OPENING.size() if dialogue_kind == "opening" else dialogue_lines.size()
	if next >= total:
		match dialogue_kind:
			"opening":
				start_training()
				return
			"ending":
				if not run.final_home.is_empty():
					finish_ending()
					return
			"event":
				if run.story_queue[0] != "phone":
					finish_scene()
					return
	if in_game:
		run.story_page = next
		write_save()
	render_dialogue(next)


func resolve_story_choice(choice: int) -> void:
	run.story_queue[0] = "phone_stay" if choice == 0 else "phone_help"
	run.story_page = 0
	write_save()
	show_pending_event()


func finish_scene() -> void:
	run.story_queue.pop_front()
	run.story_page = 0
	clear_prologue_page()
	if run_view != null:
		run_view.visible = true
	write_save()
	refresh()
	show_pending_event()


func start_training() -> void:
	close_modal()
	clear_prologue_page()
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	game_audio.play_music("farm")
	practice_mode = true
	var exercise := Run.new(1)
	exercise.phase = "layout"
	exercise.archetype = "crop"
	exercise.levels["crop"] = 1
	exercise.give_card("greens")
	open_run_view(exercise)


func enter_farm() -> void:
	close_modal()
	clear_prologue_page()
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	practice_mode = false
	in_game = true
	game_audio.play_music("farm")
	open_run_view(run)
	write_save()
	show_pending_event()


func clear_run_view() -> void:
	if is_instance_valid(run_view):
		remove_child(run_view)
		run_view.queue_free()
		run_view = null
	if is_instance_valid(board):
		remove_child(board)
		board.queue_free()
		board = null


func open_run_view(state: Run) -> void:
	clear_run_view()
	run_view = BoardRun.instantiate()
	add_child(run_view)
	run_view.configure(self, state, practice_mode)


func refresh() -> void:
	if is_instance_valid(run_view):
		run_view.render()


func run_changed() -> void:
	if in_game:
		write_save()
		show_pending_event()

func install_fullscreen_control() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var bar := Control.new()
	layer.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fullscreen_button = button(bar, Rect2(0,0,126,34), "", toggle_fullscreen)
	fullscreen_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	fullscreen_button.offset_left = -140
	fullscreen_button.offset_top = -38
	fullscreen_button.offset_right = -14
	fullscreen_button.offset_bottom = -4
	fullscreen_button.tooltip_text = "Esc 或 F11 切换全屏"
	update_fullscreen_label()
	get_window().size_changed.connect(update_fullscreen_label)


func toggle_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var window := get_window()
	window.mode = Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	update_fullscreen_label()


func update_fullscreen_label() -> void:
	fullscreen_button.text = "退出全屏" if get_window().mode == Window.MODE_FULLSCREEN else "全屏展示"


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_SPACE and event.pressed and not event.echo:
		if is_instance_valid(run_view) and run_view.visible and not is_instance_valid(overlay) and run_view.state.phase in ["running","paused"]:
			get_viewport().set_input_as_handled()
			run_view.toggle_clock()
			return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_F11]:
		get_viewport().set_input_as_handled()
		toggle_fullscreen()


func close_modal() -> void:
	if is_instance_valid(overlay):

		remove_child(overlay)
		overlay.queue_free()
		overlay = null
		board.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED


func modal(title: String, tag: String, height: int) -> Panel:
	close_modal()
	board.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	place(overlay, self, Rect2(0, 0, 1440, 900))
	var shade := ColorRect.new()
	shade.color = Color(0.14, 0.18, 0.14, 0.67)
	place(shade, overlay, Rect2(0, 0, 1440, 900))
	var frame := panel(overlay, Rect2(390, (900 - height) / 2.0, 660, height), "#f6f5ef", "#76684e", 9)
	panel(frame, Rect2(8, 8, 644, height - 16), "#ffffff00", "#beab80", 6)
	panel(frame, Rect2(8, 8, 644, 88), PINE, "#756746", 6)
	brush_label(frame, Rect2(32, 14, 596, 28), tag, 19, "#e4c589")
	brush_label(frame, Rect2(32, 43, 596, 49), title, 36, PARCHMENT)
	return frame


func paragraph(parent: Control, bounds: Rect2, copy: String, size_px: int = 17, tint: String = MUTED) -> Label:
	var node := label(parent, bounds, copy, size_px, tint)
	node.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.add_theme_constant_override("line_spacing", 7)
	node.size = bounds.size
	return node



func show_pending_event() -> void:
	if not in_game:
		return
	if not run.story_queue.is_empty():
		run_view.visible = false
		dialogue_kind = "event"
		var id: String = run.story_queue[0]
		var chapter: Array = Story.CHAPTERS[id]
		dialogue_chapter = chapter[0]
		dialogue_location = chapter[1]
		dialogue_lines = chapter[2].duplicate(true)
		render_dialogue(clampi(run.story_page, 0, dialogue_lines.size() - int(id != "phone")))
	elif run.phase == "ending":
		show_ending()


func show_ending() -> void:
	if run.ending_seen:
		show_ending_summary()
		return
	run_view.visible = false
	var band := "high" if run.result in ["S","A"] else "low"
	var part := "call" if run.final_home.is_empty() else run.final_home
	dialogue_kind = "ending"
	dialogue_chapter = {"call":"岁末 · 小满来电","stay":"留村 · 回家的路","city":"进城 · 灯下的一家人"}[part]
	dialogue_lines = Story.FINALE[band][part]
	render_dialogue(clampi(run.story_page,0,dialogue_lines.size() - int(part != "call")))


func skip_final_call() -> void:
	run.story_page = dialogue_lines.size()
	write_save()
	render_dialogue(run.story_page)


func choose_final_home(home: String) -> void:
	run.final_home = home
	run.story_page = 0
	write_save()
	show_ending()


func finish_ending() -> void:
	clear_prologue_page()
	run.ending_seen = true
	run.story_page = 0
	write_save()
	show_ending_summary()


func show_ending_summary() -> void:
	if board == null:
		replace_board()
	run_view.visible = true
	var frame := modal("%s · %s" % [run.result, Story.GRADES[run.result]], "年度经营结算  /  九宫田", 356)
	brush_label(frame, Rect2(32, 124, 566, 50), "%d 金币" % run.coins, 38, GOLD)
	var strongest: String = Run.Data.LINES[run.dominant_line()]
	label(frame, Rect2(32, 184, 596, 35), "主发展线：%s  ·  累计发展 %d 项" % [strongest, run.developments.size()], 17)
	paragraph(frame,Rect2(32,222,596,44),{"infra":"路通了，挑菜的人终于能坐上清早的班车。","industry":"地种活了，田埂边又响起了商量收成的声音。","market":"货卖远了，印着河湾村的包裹出了山。","welfare":"人回来了，广场上又多了几盏等家人的灯。"}[run.dominant_line()],16)
	button(frame, Rect2(274, 273, 161, 45), "返回主菜单", save_and_return)
	button(frame, Rect2(450, 273, 178, 45), "重新经营  →", start_prologue, true).grab_focus()
