extends Control

var growth := 0.0
var emergence := 1.0:
	set(value):
		emergence = value
		queue_redraw()

func _draw() -> void:
	for base in [Vector2(54,71),Vector2(104,81),Vector2(155,61)]:
		draw_set_transform(base,0,Vector2(1,0.15+emergence*0.85)*(0.92+growth*0.35))
		draw_line(Vector2.ZERO,Vector2(1,-18),Color("#3c4b35"),2.3,true)
		leaf(Vector2(1,-10),Vector2(-15,-13),Color("#4a6244"))
		leaf(Vector2(1,-15),Vector2(15,-11),Color("#637a50"))
		if growth > 0.35:
			leaf(Vector2(1,-18),Vector2(-5,-15),Color("#788556"))

func leaf(start: Vector2, axis: Vector2, ink: Color) -> void:
	var across := axis.orthogonal().normalized()*4
	var middle := start+axis*0.53
	draw_colored_polygon(PackedVector2Array([start,middle+across,start+axis,middle-across]),ink)
	draw_line(start,start+axis*0.84,Color("#a5a984"),0.9,true)
