extends RefCounted

const Data := preload("res://data/cards.gd")

var entries: Array[Dictionary] = []
var refill: Array[Vector2i] = []
var crop_refill: Array[Vector2i] = []


func can_place(shape: Vector2i, origin: Vector2i, refill_only: bool = false, ignored: Dictionary = {}) -> bool:
	var area := Rect2i(origin, shape)
	if not Rect2i(0, 0, 3, 3).encloses(area):
		return false
	for y in range(origin.y, area.end.y):
		for x in range(origin.x, area.end.x):
			var cell := Vector2i(x, y)
			if refill_only and not refill.has(cell):
				return false
			var owner := at(cell)
			if not owner.is_empty() and owner != ignored:
				return false
	return true


func place(id: String, shape: Vector2i, origin: Vector2i, day: int) -> Dictionary:
	var entry := {
		"id": id, "origin": origin, "shape": shape, "age": 0, "harvests": 0,
		"planted": day, "fertilized": 0, "shield": 0, "weeds": 0, "pests": 0,
		"fattened": false, "intercrop": false,
	}
	entries.append(entry)
	var area := Rect2i(origin, shape)
	for y in range(origin.y, area.end.y):
		for x in range(origin.x, area.end.x):
			refill.erase(Vector2i(x, y))
			crop_refill.erase(Vector2i(x, y))
	return entry


func at(cell: Vector2i) -> Dictionary:
	for entry in entries:
		if area_of(entry).has_point(cell):
			return entry
	return {}


func remove(entry: Dictionary, crop_only: bool = false) -> void:
	var area := area_of(entry)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			refill.append(Vector2i(x, y))
			if crop_only:
				crop_refill.append(Vector2i(x, y))
	entries.erase(entry)


func clear_all() -> void:
	entries.clear()
	refill.clear()
	crop_refill.clear()


func neighbors(area: Rect2i, horizontal: bool = false) -> Array[Dictionary]:
	var adjacent: Array[Dictionary] = []
	var sides := [Rect2i(area.position.x - 1, area.position.y, 1, area.size.y), Rect2i(area.end.x, area.position.y, 1, area.size.y)]
	if not horizontal:
		sides.append(Rect2i(area.position.x, area.position.y - 1, area.size.x, 1))
		sides.append(Rect2i(area.position.x, area.end.y, area.size.x, 1))
	for entry in entries:
		for side in sides:
			if side.intersects(area_of(entry)):
				adjacent.append(entry)
				break
	return adjacent


static func area_of(entry: Dictionary) -> Rect2i:
	return Rect2i(entry["origin"], entry["shape"])
