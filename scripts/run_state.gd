extends RefCounted

const Data := preload("res://data/cards.gd")
const Board := preload("res://scripts/board.gd")
const MONTH_DAYS := 30
const MONTHS := 12
const ENDLESS := false
const SECONDS_PER_DAY := 2.0
var endless_year := 1
var day_fraction := 0.0
var day_notice := ""
const SAVE_FIELDS := [
	"month", "day", "coins", "feed", "phase", "archetype", "levels", "mastery_record",
	"event_order", "weather", "weather_counts", "high_demand", "low_demand", "hand",
	"offer", "market_round", "refreshed", "tool_seen", "next_uid", "developments",
	"development_offer", "barn_next", "ledger", "month_opening_gold", "logs",
	"stock", "eggs", "manure", "abacus", "pause_reasons", "story_queue", "story_page",
	"result", "ending_seen", "results",
]
var board := Board.new()
var rng := RandomNumberGenerator.new()
var month := 1
var day := 0
var coins := 0
var feed := 0
var phase := "style"
var archetype := ""
var levels := {"crop":0,"animal":0,"mixed":0,"trade":0}
var mastery_record := {"crop":0,"animal":0,"mixed":0,"trade":0}
var event_order: Array = []
var weather := -1
var weather_counts := [0,0,0,0,0]
var high_demand := ""
var low_demand := ""
var hand: Array = []
var held_cards: Array = []
var offer: Array = []
var market_round := 1
var refreshed := false
var tool_seen := false
var next_uid := 1
var developments: Array = []
var development_offer: Array = []
var barn_next := false
var ledger := {}
var month_opening_gold := 0
var logs: Array = []
var stock := {"cotton":[],"wool":[],"cloth":[],"processed":[]}
var eggs := 0
var manure := 0
var abacus := false
var pause_reasons: Array = []
var story_queue: Array = []
var story_page := 0
var result := ""
var last_result := ""
var ending_seen := false
var final_home := ""
var results: Array = []
var produced_today: Dictionary = {}


func _init(seed_value: int = -1, history: Dictionary = {}) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	for style in levels:
		mastery_record[style] = clampi(int(history.get(style, 0)), 0, 3)
	generate_events()
	begin_month()


func generate_events() -> void:
	event_order.clear()
	var categories := {"weather":[], "market":[], "welfare":[]}
	for id in Data.EVENTS:
		categories[Data.EVENTS[id][1]].append(id)
	for quarter in 4:
		var events := []
		for pool: Array in categories.values():
			events.append(pool[rng.randi_range(0, pool.size()-1)])
		shuffle(events)
		event_order.append_array(events)


func quarter_index() -> int:
	return floori((month-1) / 3.0)


func target_multiplier() -> float:
	return pow(1.15, endless_year - 1)


func quarter_income() -> int:
	var total := coins - month_opening_gold
	for i in range((endless_year-1)*MONTHS + quarter_index()*3, results.size()):
		total += results[i]["net"]
	return total


func shuffle(items: Array) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Variant = items[i]
		items[i] = items[j]
		items[j] = swap


func date_label() -> String:
	return "第 %d / 12 月 · 第 %d 天" % [month, day] if day > 0 else "第 %d / 12 月 · 月初" % month


func clock() -> int:
	return ((endless_year-1)*MONTHS + month - 1) * MONTH_DAYS + day


func event_id() -> String:
	return event_order[month - 1]


func preview_next_event() -> String:
	return event_order[month] if month < MONTHS else ""


func begin_month() -> void:
	day_fraction = 0.0
	day_notice = ""
	day = 0
	weather = -1
	weather_counts = [0,0,0,0,0]
	ledger = {"crop":0,"animal":0,"goods":0,"bonus":0,"market":0,"feed_cost":0,"partial":0,"spent":0}
	month_opening_gold = coins
	abacus = false
	pause_reasons.clear()
	high_demand = ""
	low_demand = ""
	if event_id() == "demand":
		var unlocked := eligible(Data.CROPS, 7)
		shuffle(unlocked)
		high_demand = unlocked[0]
		low_demand = unlocked[1]
	if (month - 1) % 3 == 0:
		phase = "style"
	else:
		start_market()


func choose_style(style: String) -> bool:
	if phase != "style" or not Data.STYLES.has(style):
		return false
	if archetype == style:
		levels[style] = mini(3, levels[style] + 1)
	elif levels[style] == 0:
		levels[style] = maxi(1, mastery_record[style] - 1) if month == 1 else 1
	archetype = style
	align_hand()
	mastery_record[style] = maxi(mastery_record[style], levels[style])
	if month == 1 and endless_year == 1:
		for id in Data.STYLES[style][2]:
			give_card(id)
	start_market()
	return true


func mastery(style: String) -> int:
	return levels[style]


func line_count(line: String) -> int:
	var total := 0
	for card in developments:
		if Data.DEVELOPMENTS[card][1] == line:
			total += 1
	return total


func dominant_line() -> String:
	var preferred: Array = Data.STYLES.get(archetype, Data.STYLES["crop"])[3]
	var best: String = preferred[0]
	for line in Data.LINES:
		if line_count(line) > line_count(best):
			best = line
	return best


func give_card(id: String) -> bool:
	if not allows_card(id):
		return false
	hand.append({"id": id, "uid": next_uid, "ready": clock()})
	next_uid += 1
	return true


func hand_card(uid: int) -> Dictionary:
	for card in hand:
		if card["uid"] == uid:
			return card
	return {}


func open_development() -> void:
	var options: Array = []
	var preferred: Array = []
	for id in Data.DEVELOPMENTS:
		if developments.has(id):
			continue
		options.append(id)
		if Data.DEVELOPMENTS[id][1] == dominant_line():
			preferred.append(id)
	if options.is_empty():
		finish_quarter()
		return
	var selected := weighted_dev(preferred if not preferred.is_empty() else options)
	development_offer = [selected]
	options.erase(selected)
	if month == 3 and day == MONTH_DAYS and options.has("bus_station"):
		development_offer.append("bus_station")
		options.erase("bus_station")
	while development_offer.size() < 3 and not options.is_empty():
		selected = weighted_dev(options)
		development_offer.append(selected)
		options.erase(selected)
	phase = "development"


func weighted_dev(pool: Array) -> String:
	var tickets: Array[String] = []
	for id in pool:
		for ticket in (1 if Data.DEVELOPMENTS[id][2] else 3):
			tickets.append(id)
	return tickets[rng.randi_range(0, tickets.size() - 1)]


func pick_development(id: String) -> bool:
	if phase != "development" or not development_offer.has(id):
		return false
	developments.append(id)
	if id == "elder":
		for count in 2:
			give_random_tool()
	development_offer.clear()
	if day == 0:
		start_market()
	else:
		finish_quarter()
	return true


func finish_quarter() -> void:
	hand.clear()
	held_cards.clear()
	if month == MONTHS:
		if not ENDLESS:
			result = ending()
			phase = "ending"
			return
		endless_year += 1
		month = 0
		generate_events()
	month += 1
	begin_month()


func eligible(table: Dictionary, unlock_index: int) -> Array:
	var ids: Array = []
	for id in table:
		if table[id][unlock_index] <= month:
			ids.append(id)
	return ids


func allows_card(id: String) -> bool:
	if Data.FACILITIES.has(id):
		return archetype == "trade"
	if archetype not in ["crop","animal"]:
		return true
	if Data.TOOLS.has(id):
		if id == "abacus":
			return true
		return (id in ["fodder","fatten"]) == (archetype == "animal")
	return Data.CROPS.has(id) if archetype == "crop" else Data.ANIMALS.has(id)


func market_tools() -> Array:
	return eligible(Data.TOOLS,2).filter(allows_card)


func align_hand() -> void:
	for card in hand.duplicate():
		if not allows_card(card.id):
			held_cards.append(card)
			hand.erase(card)
	for card in held_cards.duplicate():
		if allows_card(card.id):
			hand.append(card)
			held_cards.erase(card)


func market_total() -> int:
	return 6 + int(event_id() == "seeds") + 2 * int(line_count("welfare") >= 3) - int(developments.has("rail"))


func market_price() -> int:
	if market_round <= market_total():
		return 0
	return 10 << mini(58,market_round-market_total()-1)


func leave_market() -> bool:
	if phase != "market":
		return false
	offer.clear()
	phase = "layout"
	return true


func start_market() -> void:
	market_round = 1
	refreshed = false
	tool_seen = false
	phase = "market"
	draw_market()


func draw_market() -> void:
	offer.clear()
	var animals := eligible(Data.ANIMALS, 5)
	if month == 1 and archetype == "animal":
		animals = ["chicken","sheep"]
	var pools := [eligible(Data.CROPS,7).filter(allows_card), market_tools(), animals.filter(allows_card), eligible(Data.FACILITIES,2).filter(allows_card)]
	var weights := [42, 25, 18, 15]
	match archetype:
		"crop": weights[0] += 5
		"animal": weights[2] += 5
		"mixed":
			weights[0] += 3
			weights[2] += 3
		"trade": weights[3] += 5
	if developments.has("youth"):
		weights[2] += 10
	if month == 1:
		weights[3] = 6
	var count := 4 if barn_next or developments.has("market_hall") else 3
	while offer.size() < count:
		var possible: Array[int] = []
		for group in pools.size():
			if not pools[group].is_empty():
				for weighted in weights[group]:
					possible.append(group)
		if possible.is_empty():
			offer.append(offer[rng.randi_range(0,offer.size()-1)])
			continue
		var group := possible[rng.randi_range(0, possible.size() - 1)]
		var pool: Array = pools[group]
		if group == 3 and pool.size() > 1 and pool.has("workshop") and rng.randf() < 0.55:
			var others := pool.duplicate()
			others.erase("workshop")
			var picked: String = others[rng.randi_range(0, others.size() - 1)]
			pool.erase(picked)
			offer.append(picked)
		else:
			offer.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	shuffle(offer)
	if offer.any(func(id: String) -> bool: return Data.TOOLS.has(id)):
		tool_seen = true


func refresh_market() -> bool:
	if phase != "market" or refreshed or coins < 50 + market_price():
		return false
	refreshed = true
	coins -= 50
	ledger["spent"] += 50
	draw_market()
	return true


func pick_card(index: int) -> bool:
	if phase != "market" or index < 0 or index >= offer.size() or coins < market_price() or not give_card(offer[index]):
		return false
	next_market_round()
	return true


func sell_card(index: int) -> bool:
	if phase != "market" or coins < market_price() or index < 0 or index >= offer.size():
		return false
	earn(10, "market")
	next_market_round()
	return true


func skip() -> bool:
	if phase != "market" or coins < market_price():
		return false
	earn(5, "market")
	next_market_round()
	return true


func next_market_round() -> void:
	var cost := market_price()
	coins -= cost
	ledger["spent"] += cost
	market_round += 1
	refreshed = false
	if coins < market_price():
		leave_market()
		return
	draw_market()


func can_place_card(uid: int, cell: Vector2i, rotated: bool) -> bool:
	var card := hand_card(uid)
	if card.is_empty() or Data.TOOLS.has(card["id"]) or phase not in ["layout","paused"]:
		return false
	var shape := Data.dims(card["id"], rotated)
	if phase == "paused" and not Data.CROPS.has(card["id"]):
		var area := Rect2i(cell, shape)
		if board.crop_refill.any(func(location: Vector2i) -> bool: return area.has_point(location)):
			return false
	return board.can_place(shape, cell, phase == "paused")


func place_card(uid: int, cell: Vector2i, rotated: bool = false) -> bool:
	if not can_place_card(uid, cell, rotated):
		return false
	var card := hand_card(uid)
	board.place(card["id"], Data.dims(card["id"], rotated), cell, clock())
	hand.erase(card)
	note("%s已上场，手牌消耗 1 张。" % Data.card_name(card["id"]))
	return true


func return_to_hand(cell: Vector2i) -> bool:
	if phase != "layout":
		return false
	var entry := board.at(cell)
	if entry.is_empty():
		return false
	var id: String = entry["id"]
	var area := board.area_of(entry)
	board.entries.erase(entry)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			board.refill.erase(Vector2i(x, y))
			board.crop_refill.erase(Vector2i(x, y))
	hand.append({"id": id, "uid": next_uid, "ready": clock()})
	next_uid += 1
	note("%s已收回手牌。" % Data.card_name(id))
	return true


func move_entry(origin: Vector2i, destination: Vector2i, rotated: bool) -> bool:
	var entry := board.at(origin)
	if phase != "layout" or entry.is_empty():
		return false
	var shape := Data.dims(entry["id"], rotated)
	if not board.can_place(shape, destination, false, entry):
		return false
	entry["origin"] = destination
	entry["shape"] = shape
	return true


func pause_run() -> bool:
	if phase != "running":
		return false
	pause_reasons.clear()
	phase = "paused"
	return true


func start_run() -> bool:
	if phase not in ["layout","paused"]:
		return false
	pause_reasons.clear()
	phase = "running"
	return true


func step_until_event() -> String:
	while phase == "running":
		step_day()
	return phase


func earn(amount: int, bucket: String) -> void:
	coins += amount
	ledger[bucket] += amount


func note(message: String) -> void:
	logs.push_front("月 %d · 日 %d  %s" % [month, day, message])
	if logs.size() > 80:
		logs.pop_back()


func draw_weather() -> int:
	var roll := rng.randi_range(1, 100)
	var odds := Data.weather_odds(event_id())
	for i in odds.size():
		roll -= odds[i]
		if roll <= 0:
			return i
	return 0


func step_day() -> void:
	if phase != "running" or day >= MONTH_DAYS:
		return
	day += 1
	weather = draw_weather()
	weather_counts[weather] += 1
	produced_today.clear()
	for entry in board.entries:
		if Data.CROPS.has(entry["id"]):
			entry["age"] += 1
			if entry["age"] >= cycle(entry):
				harvest(entry)
	if weather < 3:
		tick_animals()
	tick_facilities()
	tick_pests()
	tick_daily_bonus()
	for card in hand.duplicate():
		if Data.TOOLS.has(card.id) and card.ready == clock():
			pause_reasons.append(Data.card_name(card.id) + "已就绪")
		if card.has("bound") and card.id != "hoe" and card.ready <= clock():
			use_item(card.uid,card.bound,true)
	day_notice = " · ".join(pause_reasons.slice(0,2))
	pause_reasons.clear()
	if day == MONTH_DAYS:
		settle_month()
	elif endless_year == 1 and day == 1 and month in [4,7,10]:
		story_queue.append({4:"station_open",7:"square",10:"youth"}[month])


func cycle(entry: Dictionary) -> int:
	var id: String = entry["id"]
	if Data.CROPS.has(id):
		return maxi(1, Data.CROPS[id][3] - entry["fertilized"])
	if Data.ANIMALS.has(id):
		return maxi(1, Data.ANIMALS[id][3] - int(developments.has("clinic")))
	return 4 if archetype == "trade" and mastery("trade") >= 2 else 5


func price_rate() -> float:
	var rate := 1.0
	rate += 0.05 * (int(line_count("infra") >= 2) + int(line_count("infra") >= 3))
	rate += 0.10 * int(developments.has("bus_station")) + 0.06 * int(developments.has("road"))
	rate += 0.20 * int(developments.has("rail")) + 0.08 * int(developments.has("stall"))
	rate += 0.08 * int(abacus)
	return rate


func crop_names() -> Dictionary:
	var ids := {}
	for entry in board.entries:
		if Data.CROPS.has(entry["id"]):
			ids[entry["id"]] = ids.get(entry["id"], 0) + 1
	return ids


func harvest(entry: Dictionary, fraction: float = 1.0) -> void:
	var id: String = entry["id"]
	var spec: Array = Data.CROPS[id]
	var area := Board.area_of(entry)
	var neighbors := board.neighbors(area)
	var horizontal := board.neighbors(area, true)
	var level := mastery(archetype)
	var decay_count: int = entry["harvests"]
	if archetype == "crop":
		decay_count = maxi(0, decay_count - level)
	if entry["weeds"] > 0:
		decay_count = 0
		entry["weeds"] -= 1
	if horizontal.any(func(other: Dictionary) -> bool: return other["id"] == "vetch"):
		decay_count = 0
	var base: int = spec[4] + int(developments.has("seed_station"))
	if archetype == "crop":
		base += level - 1
	var decay := maxi(0, spec[5] - int(developments.has("technician")))
	var gain := float(maxi(spec[6], base - decay * decay_count))
	if entry["intercrop"]:
		gain += 40 * mini(4,neighbors.filter(func(other): return Data.CROPS.has(other.id)).size())
	var kinds := crop_names()
	for neighbor in neighbors:
		if neighbor["id"] == "soy":
			gain += 5
	match id:
		"wheat":
			gain += 3 if weather == 4 else (-2 if weather in [2,3] else 0)
		"radish":
			gain += 5 * mini(5, kinds.size())
		"carrot":
			gain += 5 * mini(4, kinds[id] - 1)
		"chili":
			gain += 5 * mini(5, neighbors.filter(func(other: Dictionary) -> bool: return Data.CROPS.has(other["id"])).size())
		"tea":
			if kinds.size() == 1:
				gain *= 1.6
		"potato":
			if rng.randf() < 0.4:
				gain *= 2.0
	if weather >= 0:
		gain += Data.WEATHER_PAYOUT[weather]
	match event_id():
		"drought": gain -= 1
		"rainy": gain += 1
		"cold":
			if area.get_area() == 1:
				gain *= 0.8
		"demand":
			gain *= 1.3 if id == high_demand else (0.85 if id == low_demand else 1.0)
		"festival": gain *= 1.15
	if entry["pests"] > 0:
		gain *= 0.5
		entry["pests"] = 0
	var factor := 1.0 + 0.10 * (int(line_count("industry") >= 2) + int(line_count("industry") >= 3))
	if developments.has("machine_station") and area.get_area() >= 2:
		factor += 0.15
	if developments.has("greenhouse") and area.get_area() == 1:
		factor += 0.20
	if archetype == "mixed":
		if neighbors.any(func(other: Dictionary) -> bool: return Data.ANIMALS.has(other["id"])):
			factor += [0.10,0.15,0.20][level - 1]
		factor += [0.0,0.05,0.08][level - 1]
	var earned := maxi(0, roundi(gain * factor * price_rate() * fraction))
	earn(earned, "crop")
	if fraction > 0.0:
		match id:
			"corn": feed += (level + 1) if archetype == "mixed" else 1
			"rice": feed += 1
			"cotton": produce("cotton", area)
		if developments.has("processing") and rng.randf() < 0.2:
			produce("processed", area)
	entry["age"] = 0
	entry["harvests"] += 1
	entry["ripe_day"] = clock()
	pause_reasons.append("%s收获 +%d 金币" % [spec[0], earned])
	note(pause_reasons[-1])


func animal_feed() -> int:
	return maxi(0, 2 - int(archetype == "animal" and mastery("animal") >= 3) - int(line_count("infra") >= 3))


func feed_price() -> int:
	return 2 if event_id() == "shortage" else 1


func animal_count() -> int:
	return board.entries.filter(func(item: Dictionary) -> bool: return Data.ANIMALS.has(item["id"])).size()


func animal_payout(entry: Dictionary, active_count: int, fraction: float = 1.0) -> int:
	var id: String = entry["id"]
	var gain: int = Data.ANIMALS[id][4]
	if id == "pig":
		gain += mini(4, crop_names().size()) * 15
	if entry["intercrop"]:
		var neighbors := board.neighbors(Board.area_of(entry))
		gain += 40 * mini(4, neighbors.filter(func(item: Dictionary) -> bool: return Data.CROPS.has(item["id"])).size())
	var factor := 1.0 + 0.10 * (int(line_count("welfare") >= 2) + int(line_count("welfare") >= 3))
	if archetype == "animal":
		factor += mini(4, floori(active_count / 2.0)) * [0.05,0.07,0.10][mastery("animal") - 1]
	factor += 0.15 * int(developments.has("coop")) + 0.10 * int(developments.has("youth"))
	factor += 0.15 * int(event_id() == "tourists")
	return roundi(gain * factor * price_rate() * fraction)


func tick_animals() -> void:
	var active := animal_count()
	for entry in board.entries.duplicate():
		if not Data.ANIMALS.has(entry["id"]):
			continue
		entry["age"] += 1
		var id: String = entry["id"]
		if id == "sheep" and entry["age"] % 4 == 0:
			produce("wool", Board.area_of(entry))
		var manure_interval := 3 if archetype == "mixed" and mastery("mixed") >= 3 else 5
		if id == "cow" and entry["age"] % manure_interval == 0:
			manure += 1
		if entry["age"] >= cycle(entry):
			ship(entry, active)
	for count in animal_count():
		var needed := animal_feed()
		var supplied := mini(feed, needed)
		feed -= supplied
		var expense := mini(coins, (needed - supplied) * feed_price())
		coins -= expense
		ledger["feed_cost"] += expense


func ship(entry: Dictionary, active_count: int) -> void:
	var id: String = entry["id"]
	var payout := animal_payout(entry, active_count)
	earn(payout, "animal")
	if id == "chicken":
		eggs += 1 + int(archetype == "animal" and mastery("animal") >= 3)
	board.remove(entry)
	pause_reasons.append("%s出栏 +%d 金币，可补位" % [Data.card_name(id), payout])
	note(pause_reasons[-1])


func egg_price() -> int:
	var base := 80 if developments.has("cold_chain") else 50
	return roundi(base * price_rate() * (1.15 if event_id() == "tourists" else 1.0))


func use_egg(hatch: bool) -> bool:
	if phase not in ["layout","paused","running"] or eggs <= 0 or (hatch and not allows_card("chicken")):
		return false
	eggs -= 1
	if not hatch:
		var price := egg_price()
		earn(price, "goods")
		last_result = "鸡蛋售出 +%d 金币。" % price
		note(last_result)
	elif rng.randf() < egg_hatch_rate():
		give_card("chicken")
		last_result = "孵化成功，鸡卡已入手。"
		note(last_result)
	else:
		last_result = "孵化失败，消耗鸡蛋 1 枚。"
		note(last_result)
	return true


func egg_hatch_rate() -> float:
	return 0.5 if archetype == "animal" and mastery("animal") >= 2 else 0.3


func produce(id: String, area: Rect2i) -> void:
	stock[id].append(area)
	produced_today[id] = area


func tick_facilities() -> void:
	for entry in board.entries:
		if entry["id"] != "loom":
			continue
		entry["age"] = mini(cycle(entry), entry["age"] + 1)
		if entry["age"] >= cycle(entry) and stock["cotton"].size() >= 2 and stock["wool"].size() >= 1:
			for count in 2:
				stock["cotton"].pop_front()
			stock["wool"].pop_front()
			produce("cloth", Board.area_of(entry))
			entry["age"] = 0
			note("纺织机织出 1 匹棉布。")


func tick_pests() -> void:
	if event_id() != "pest":
		return
	var chance := 0.075 if developments.has("clinic") else 0.15
	for entry in board.entries:
		if not Data.CROPS.has(entry["id"]) or rng.randf() >= chance:
			continue
		if entry["shield"] > 0:
			entry["shield"] -= 1
		else:
			entry["pests"] = 1


func tick_daily_bonus() -> void:
	var bonus := 2 * int(event_id() == "tourists") + 2 * int(developments.has("bus")) + 3 * int(developments.has("lights"))
	earn(bonus, "bonus")
	if developments.has("ecommerce"):
		for product in produced_today:
			stock[product].append(produced_today[product])
	if developments.has("school") and day % 10 == 0:
		give_random_tool()
	if line_count("welfare") >= 2 and day % 8 == 0:
		give_random_tool()


func give_random_tool() -> void:
	var tools := market_tools()
	if give_card(tools[rng.randi_range(0, tools.size() - 1)]):
		note("获得一张道具卡。")


func tool_target_valid(id: String, entry: Dictionary) -> bool:
	if id in ["abacus","fodder"]:
		return entry.is_empty() and (id != "abacus" or not abacus)
	if entry.is_empty():
		return false
	var crop := Data.CROPS.has(entry["id"])
	var animal: bool = Data.ANIMALS.has(entry["id"])
	match id:
		"fertilizer": return crop and entry["fertilized"] < (2 if archetype == "crop" and mastery("crop") == 3 else 1) and cycle(entry) > 1
		"pesticide", "herbicide": return crop
		"fatten": return animal and not entry["fattened"]
		"intercrop": return (crop if archetype == "crop" else (crop or animal)) and not entry["intercrop"]
		"hoe": return crop and hand.any(func(card: Dictionary) -> bool: return Data.CROPS.has(card["id"]))
		"sickle": return crop and entry["age"] > 0
	return false


func can_bind(uid: int, cell: Vector2i) -> bool:
	var card := hand_card(uid)
	if card.is_empty() or not Data.TOOLS.has(card.id) or phase not in ["layout","paused"]:
		return false
	if card.id in ["fodder","abacus"]:
		return cell == Vector2i(-1,-1)
	if not Rect2i(0,0,3,3).has_point(cell):
		return false
	var entry := board.at(cell)
	return entry.is_empty() or tool_target_valid(card.id,entry) or (card.id == "sickle" and Data.CROPS.has(entry.id))


func bind_tool(uid: int, cell: Vector2i) -> bool:
	if not can_bind(uid,cell):
		return false
	var card := hand_card(uid)
	card["bound"] = cell
	if card.ready <= clock() and card.id != "hoe":
		use_item(uid,cell)
	return true


func use_item(uid: int, target: Vector2i = Vector2i(-1, -1), automatic: bool = false) -> bool:
	var card := hand_card(uid)
	if (phase not in ["paused","layout"] and not (automatic and phase == "running")) or card.is_empty() or not Data.TOOLS.has(card["id"]) or card["ready"] > clock():
		return false
	var id: String = card["id"]
	if id in ["fodder","abacus"] and target != Vector2i(-1,-1):
		return false
	var entry := board.at(target)
	if not tool_target_valid(id, entry):
		return false
	if id in ["fertilizer","fatten","fodder"]:
		hand.erase(card)
	else:
		card["ready"] = clock() + Data.TOOLS[id][1]
	match id:
		"fodder": feed += 12
		"abacus": abacus = true
		"fertilizer":
			entry["fertilized"] += 1
			if entry["age"] >= cycle(entry):
				harvest(entry)
		"pesticide": entry["shield"] = 2
		"herbicide":
			entry["weeds"] = 3
			for nearby in board.neighbors(Board.area_of(entry), true):
				if Data.CROPS.has(nearby["id"]):
					nearby["weeds"] = 3
		"fatten":
			entry["fattened"] = true
			entry["age"] += ceili(cycle(entry) * 0.5)
			if entry["age"] >= cycle(entry):
				ship(entry, animal_count())
		"intercrop": entry["intercrop"] = true
		"hoe": board.remove(entry, true)
		"sickle": harvest(entry, float(entry["age"]) / cycle(entry))
	note("已使用%s。" % Data.card_name(id))
	return true


func use_manure(target: Vector2i) -> bool:
	var entry := board.at(target)
	if phase not in ["paused","layout"] or manure <= 0 or not tool_target_valid("fertilizer", entry):
		return false
	manure -= 1
	entry["fertilized"] += 1
	if entry["age"] >= cycle(entry):
		harvest(entry)
	return true


func sell_stock() -> int:
	var payout := 0
	for id in stock:
		for area in stock[id]:
			var value: int = Data.PRODUCT_VALUE[id]
			if id == "cloth" and archetype == "trade" and mastery("trade") >= 3:
				value += 30
			var factor := 1.0 + 0.15 * (int(line_count("market") >= 2) + int(line_count("market") >= 3))
			if id != "processed" and board.neighbors(area).any(func(other: Dictionary) -> bool: return other["id"] == "workshop"):
				factor *= 1.0 + ([0.40,0.55,0.70][mastery("trade") - 1] if archetype == "trade" else 0.40)
			if id == "wool" and event_id() == "tourists":
				factor += 0.15
			payout += roundi(value * factor * price_rate())
		stock[id].clear()
	return payout


func sell_inventory() -> bool:
	if phase not in ["layout", "paused"] or stock.values().all(func(items: Array) -> bool: return items.is_empty()):
		return false
	var payout := sell_stock()
	earn(payout, "goods")
	note("出售仓库产品，收入 %d 金币。" % payout)
	return true


func settle_month() -> Dictionary:
	var active := animal_count()
	for entry in board.entries:
		if Data.ANIMALS.has(entry["id"]):
			earn(animal_payout(entry, active, 0.7 * float(entry["age"]) / cycle(entry)), "partial")
	earn(sell_stock() + eggs * egg_price(), "goods")
	eggs = 0
	earn(200 * int(event_id() == "subsidy") + 150 * int(developments.has("square")), "bonus")
	barn_next = board.entries.any(func(entry: Dictionary) -> bool: return entry["id"] == "barn")
	board.clear_all()
	held_cards = held_cards.filter(func(card): return Data.TOOLS.has(card.id))
	hand = hand.filter(func(card: Dictionary) -> bool: return Data.TOOLS.has(card["id"]))
	ledger["net"] = coins - month_opening_gold
	ledger["weather"] = weather_counts.duplicate()
	results.append(ledger.duplicate(true))
	phase = "settle"
	note("月末结算，净收入 %d 金币。" % ledger["net"])
	return ledger


func close_ledger() -> bool:
	if phase != "settle":
		return false
	if endless_year == 1:
		match month:
			3: story_queue.append("station_goal")
			6: story_queue.append_array(["road","phone"])
			9: story_queue.append("online")
			12: story_queue.append("annual")
	if month == MONTHS:
		open_development()
	else:
		phase = "preview"
	return true


func show_development() -> bool:
	if phase != "preview":
		return false
	if month % 3 == 0:
		open_development()
	else:
		month += 1
		begin_month()
	return true


func ending() -> String:
	if coins >= 14000 * target_multiplier(): return "S"
	if coins >= 11000 * target_multiplier(): return "A"
	if coins >= 8000 * target_multiplier(): return "B"
	return "C"


func save_state() -> Dictionary:
	var state := {"story_art_revision":1, "day_fraction":day_fraction, "endless_year":endless_year, "rng_state": rng.state, "grid": board.entries, "refill": board.refill, "crop_refill": board.crop_refill, "held_cards":held_cards, "final_home": final_home}
	for field in SAVE_FIELDS:
		state[field] = get(field)
	return state.duplicate(true)


func restore_state(state: Dictionary) -> bool:
	if not state.get("rng_state") is int or not state.get("grid") is Array or not state.get("refill") is Array:
		return false
	for field in SAVE_FIELDS:
		if not state.has(field) or typeof(get(field)) != typeof(state[field]):
			return false
	if state["month"] < 1 or state["month"] > mini(MONTHS,state["event_order"].size()) or state["day"] < 0 or state["day"] > MONTH_DAYS or state["event_order"].size() not in [4,MONTHS]:
		return false
	var schedule := event_order.duplicate()
	for field in SAVE_FIELDS:
		set(field, state[field])
	for entry in board.entries:
		entry.erase("in_nest")
	event_order = event_order + schedule.slice(event_order.size())
	endless_year = maxi(1,state.get("endless_year",1))
	day_fraction = clampf(state.get("day_fraction",0.0),0,0.999999)
	if state.get("story_art_revision",0) == 0 and not story_queue.is_empty():
		match story_queue[0]:
			"road":
				if story_page >= 2: story_page += 2
			"square": story_page += 1
			"online":
				if story_page >= 10: story_page -= 3
				elif story_page >= 3: story_page += 10
	final_home = state.get("final_home","") if state.get("final_home","") in ["stay","city"] else ""
	board.entries.assign(state["grid"])
	board.refill.assign(state["refill"])
	board.crop_refill.assign(state.get("crop_refill", []))
	rng.state = state["rng_state"]
	held_cards = state.get("held_cards",[]).duplicate(true)
	for card in hand + held_cards:
		if card.id == "fodder":
			card.erase("bound")
		if card["id"] in ["fertilizer","fatten","fodder"]:
			card["ready"] = -1
	if phase != "style":
		align_hand()
	if phase == "market" and offer.any(func(id): return not allows_card(id)):
		draw_market()
	if phase == "running":
		phase = "paused"
		pause_reasons = ["已读档，继续经营即可推进"]
	return true
