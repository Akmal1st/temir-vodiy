extends SceneTree
## Xaritaning to'liq rasmi: godot --path godot -s res://tests/xarita_rasm.gd -- papka [gen] [urug'] [o'lcham]
func _initialize() -> void:
	await process_frame
	var q := OS.get_cmdline_user_args()
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 10: await process_frame
	var S = load("res://scripts/sim.gd").new(int(q[2]) if q.size() > 2 else 5, int(q[3]) if q.size() > 3 else 112, 0, "normal", "", "", true, true, int(q[1]) if q.size() > 1 else 101)
	S.ai.enabled = false
	S.show_all = true
	S.explored.fill(1)
	m.start_sim(S)
	S.compute_visibility()
	m.show_fps(false)
	while m.get("_loading") or not m.world.terrain.done(): await process_frame
	for i in 90: await process_frame   # ochilish pardasi yo'qolsin
	var v: Vector2 = m._view_size()
	var n := 0
	var y: float = S.rect.position.y
	while y < S.rect.end.y:
		var x: float = S.rect.position.x
		while x < S.rect.end.x:
			m.cam = Vector2(x, y)
			for k in 12: await process_frame
			var im := root.get_texture().get_image()
			im.get_region(Rect2i(Vector2i.ZERO, Vector2i(v))).save_png("%s/p_%02d_%02d.png" % [q[0], int((y - S.rect.position.y) / v.y), int((x - S.rect.position.x) / v.x)])
			n += 1
			x += v.x
		y += v.y
	print("KADR ", n, " ", v, " ", S.rect)
	quit()
