extends Control
## Woodblock-inspired face shared by the market and the fan of cards.

const INK := Color("#362e26")
const PAPER := Color("#f1e7cf")
const PIGMENTS := {"crop":"#47523b","animal":"#813e33","facility":"#65513b","tool":"#3e5155"}
var title: String
var family: String
var caption: String
var font: Font

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, size / Vector2(180,252))
	var accent := Color(PIGMENTS[family])
	draw_rect(Rect2(6,6,168,240), INK, false, 2)
	draw_rect(Rect2(10,10,160,232), accent, false, 1)
	for edge in [0,1]:
		var y := 13 if edge == 0 else 231
		draw_rect(Rect2(13,y,154,8),INK)
		for x in [29,151]:
			draw_circle(Vector2(x,y+4),4.5,PAPER,true,-1,true)
		for x in [66,78,90,102,114]:
			draw_line(Vector2(x-3,y+7),Vector2(x+3,y+1),PAPER,2,true)
	for x in [32,148]:
		draw_line(Vector2(x,37),Vector2(x,213),accent,1.5,true)
		for y in [51,125,199]:
			var c := Vector2(x,y)
			draw_circle(c,12,INK,true,-1,true)
			draw_circle(c,9,PAPER,true,-1,true)
			draw_arc(c,7,0,TAU,24,accent,1.4,true)
			draw_rect(Rect2(c-Vector2(3,3),Vector2(6,6)),INK)
		for y in [85,161]:
			var c := Vector2(x,y)
			# Each suit has its own repeat between the coin ornaments.
			match family:
				"crop":
					for d in [-1,1]:
						draw_colored_polygon(PackedVector2Array([c,c+Vector2(d*10,-10),c+Vector2(d*3,-9)]),accent)
				"animal":
					draw_circle(c,5,accent,true,-1,true)
					for d in [-1,0,1]:
						draw_circle(c+Vector2(d*5,-8+abs(d)*2),2,INK)
				"facility":
					draw_polyline(PackedVector2Array([c+Vector2(-9,3),c+Vector2(0,-6),c+Vector2(9,3)]),accent,3,true)
				"tool":
					draw_line(c-Vector2(6,7),c+Vector2(6,7),accent,3,true)
					draw_line(c+Vector2(-6,7),c+Vector2(6,-7),accent,3,true)
	draw_rect(Rect2(53,30,74,191),accent,false,1.2)
	draw_string(font,Vector2(53,53),caption,HORIZONTAL_ALIGNMENT_CENTER,74,18,accent)
	draw_line(Vector2(71,62),Vector2(109,62),accent,1,true)
	var spacing := mini(48,138 / maxi(1,title.length()))
	var first := 145 - (title.length()-1)*spacing*0.5 + spacing*0.29
	for i in title.length():
		draw_string(font,Vector2(52,first+i*spacing),title[i],HORIZONTAL_ALIGNMENT_CENTER,76,spacing,INK)
