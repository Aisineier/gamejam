extends Control

signal navigate(step: int)

const SHEET := Rect2(-580,-320,1160,640)
const SIZE := 48
var pen: Font
var body := ""
var author := ""
var daughter_view := false
var page_no := 1
var pages := 1
var lift := 0.0
var spread := 0.0
var opening := false
var tilt := Vector2.ZERO
var rows := PackedStringArray()
var ready_to_read := false

func configure(font: Font, line: String, sender: String, index: int, count: int, sealed: bool) -> void:
	pen = font
	body = line
	author = sender
	page_no = index
	pages = count

	var row := ""
	for character in body:
		if pen.get_string_size(row + character,HORIZONTAL_ALIGNMENT_LEFT,-1,SIZE).x > 998:
			rows.append(row)
			row = ""
		row += character
	rows.append(row)
	if not sealed:
		lift = 1
		spread = 1
		ready_to_read = true
	focus_mode = Control.FOCUS_ALL
	grab_focus()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not opening and not ready_to_read:
		lift = clampf(lift - event.relative.y / 155.0,0,1)
		if lift >= 1:
			unfold()
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		accept_event()
		if ready_to_read:
			navigate.emit(1)
		elif not opening:
			unfold()

func unfold() -> void:
	opening = true
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self,"lift",1.0,0.22 * (1.0-lift))
	tween.tween_property(self,"spread",1.0,0.65)
	tween.tween_callback(finish_unfold)

func finish_unfold() -> void:
	ready_to_read = true
	queue_redraw()

func _process(delta: float) -> void:
	var target := (get_local_mouse_position()/size * 2.0 - Vector2.ONE).clamp(-Vector2.ONE,Vector2.ONE)
	var prior := tilt
	tilt = tilt.lerp(target,1.0-exp(-8.0*delta))
	if not ready_to_read or prior.distance_squared_to(tilt)>0.00000001:
		queue_redraw()

func _draw() -> void:
	if not pen:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#272922d9"))
	var center := size*0.5
	var pivot := center + Vector2(0,115*(1-lift)) + tilt*7
	var sx := lerpf(0.60,1.0,spread)
	var sy := lerpf(0.31,1.0,spread)
	draw_set_transform_matrix(Transform2D(Vector2(sx,tilt.x*0.012),Vector2(tilt.y*0.022,sy),pivot))
	draw_rect(Rect2(SHEET.position+Vector2(6,10),SHEET.size),Color("#17171366"))
	draw_rect(SHEET,Color("#f2e9d6"))
	var fold := sin(spread * PI)
	if fold > 0.01:
		draw_colored_polygon(PackedVector2Array([Vector2(-580,-320),Vector2(580,-320),Vector2(580, -106),Vector2(-580,-106)]),Color(0.47,0.39,0.28,fold*0.24))
		draw_colored_polygon(PackedVector2Array([Vector2(-580,107),Vector2(580,107),Vector2(580,320),Vector2(-580,320)]),Color(1,1,1,fold*0.21))
	for y in [-106,107]:
		for j in range(-14,13):
			var alpha := (1.0-absf(j)/15.0)*0.10
			draw_line(Vector2(-580,y+j),Vector2(580,y+j),Color(0.33,0.25,0.14,alpha) if j<0 else Color(1,1,1,alpha*2))
	draw_rect(SHEET.grow(-15),Color("#cbbd9f"),false,1)
	if spread > 0.65:
		var ink := Color("#292520")
		ink.a = (spread-0.65)/0.35
		if page_no == 1:
			draw_string(pen,Vector2(-501,-210),"爸：" if author=="周小满" else "小满：",HORIZONTAL_ALIGNMENT_LEFT,-1,SIZE,ink)
		var y := -133 if page_no == 1 else -185
		for row in rows:
			draw_string(pen,Vector2(-500,y),row,HORIZONTAL_ALIGNMENT_LEFT,-1,SIZE,ink)
			y += 65
		if page_no == pages:
			draw_string(pen,Vector2(192,252),author if author=="周小满" else "爸",HORIZONTAL_ALIGNMENT_RIGHT,299,SIZE,ink)
		draw_string(pen,Vector2(376,292),"%d / %d" % [page_no,pages],HORIZONTAL_ALIGNMENT_RIGHT,135,20,ink)
	if spread < 1:
		draw_set_transform(center + Vector2(0,115 + lift*160 + spread*480))
		draw_rect(Rect2(-378,-48,756,219),Color("#b39b77"))
		draw_colored_polygon(PackedVector2Array([Vector2(-378,-48),Vector2(0,-192),Vector2(378,-48)]),Color("#a68e6c"))
		draw_colored_polygon(PackedVector2Array([Vector2(-378,-48),Vector2(0,59),Vector2(378,-48),Vector2(378,171),Vector2(-378,171)]),Color("#d7c29e"))
		draw_string(pen,Vector2(-300,110),"小满亲启" if daughter_view else "家  书",HORIZONTAL_ALIGNMENT_CENTER,600,38,Color("#615343"))
	draw_set_transform(Vector2.ZERO)
	if daughter_view:
		draw_string(pen,Vector2(0,79),"女儿周小满视角 · 爸爸的回信",HORIZONTAL_ALIGNMENT_CENTER,size.x,32,Color("#f5ead3"))
	draw_string(pen,Vector2(0,size.y-50),"上移鼠标取出信纸" if not ready_to_read else "点击信纸翻页",HORIZONTAL_ALIGNMENT_CENTER,size.x,23,Color("#efe8d6"))
