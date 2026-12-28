class_name Pen
## Ko'p mayda shaklni bitta chizish buyrug'iga yig'adi. Node2D dagi nomlar bilan bir xil: draw_colored_polygon, draw_line, draw_rect, draw_polyline.
## Oxirida `flush` chaqirilsin. Godot har ko'pburchakni alohida buyruq qiladi: minglab detal shusiz kadrni sekinlashtiradi

var pts := PackedVector2Array()
var cols := PackedColorArray()
var idx := PackedInt32Array()

func draw_colored_polygon(p: PackedVector2Array, c: Color) -> void:
	var k := pts.size()
	var n := p.size()
	if n < 3: return
	pts.append_array(p)
	for i in n: cols.append(c)
	if n > 4:
		var t := Geometry2D.triangulate_polygon(p)
		if not t.is_empty():
			for i in t: idx.append(k + i)
			return
	for i in range(1, n - 1): idx.append_array([k, k + i, k + i + 1])

func draw_line(a: Vector2, b: Vector2, c: Color, w := 1.0) -> void:
	var s := (b - a).orthogonal().normalized() * w * 0.5
	if s == Vector2.ZERO: return
	_quad(a - s, b - s, b + s, a + s, c)

func draw_polyline(p: PackedVector2Array, c: Color, w := 1.0) -> void:
	for i in p.size() - 1: draw_line(p[i], p[i + 1], c, w)

func draw_rect(r: Rect2, c: Color) -> void:
	_quad(r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), c)

func dot(p: Vector2, c: Color, w := 1, h := 1) -> void:
	draw_rect(Rect2(p.round(), Vector2(w, h)), c)

func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	var k := pts.size()
	pts.append_array([a, b, c, d])
	cols.append_array([col, col, col, col])
	idx.append_array([k, k + 1, k + 2, k, k + 2, k + 3])

func flush(n: CanvasItem) -> void:
	if not idx.is_empty(): RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), idx, pts, cols)
