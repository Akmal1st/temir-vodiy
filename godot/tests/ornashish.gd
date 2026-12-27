extends SceneTree
## Android o'rnashishi sahnasi: olti android Legion guruhini kutib oladi. O'ynab ko'rish (D — o'rnashish):
##   godot --path godot -s res://tests/ornashish.gd
## Yozib olish: ... -- papka (kadrlar shu papkaga)
func _initialize() -> void:
	await process_frame
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else ""
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 10: await process_frame
	seed(3)
	var S = load("res://scripts/sim.gd").new(5, 74, 0, "normal", "", "")
	S.ai.enabled = false
	# ochiq tekis yer
	var at := Vector2i(-1, -1)
	var best := -1e9
	for y in range(8, S.H - 8):
		for x in range(8, S.W - 16):
			var free := 0
			for yy in range(-5, 6): for xx in range(-3, 12):
				var i: int = (y + yy) * S.W + x + xx if y + yy >= 0 and y + yy < S.H else -1
				if i >= 0 and S.terrain[i] < 2 and S.bld[i] == 0 and S.cover[i] == 0 and S.height[i] == S.height[y * S.W + x]: free += 1
			var sc: float = free - Vector2(x, y).distance_to(Vector2(S.W, S.H) / 2) * 0.2
			if sc > best: best = sc; at = Vector2i(x, y)
	var mk := func(o: int, k: String, x: float, y: float):
		return S.create_unit(o, k, (at.x + x + 0.5) * 32, (at.y + y + 0.5) * 32)
	for q in 6: mk.call(0, "rifle", (q % 2) * 0.6, q * 0.9 - 2.2).dir = 0.0
	var sn = S.entities.filter(func(e): return e.kind == "rifle" and e.owner == 0 and absf(e.x / 32 - at.x) < 3 and absf(e.y / 32 - at.y) < 5)
	m.start_sim(S)
	S.compute_visibility()
	m.show_fps(false)
	while m.get("_loading") or not m.world.terrain.done(): await process_frame
	m.center_on((at.x + 3) * 32, at.y * 32)
	m._clamp_cam()
	for e in sn: m.world.selected[e.id] = true
	print("JOY ", at, " ochiq ", best)
	var foes := []
	for q in [["guard", 11, 0], ["rifle", 11, -2], ["rifle", 11, 2], ["rifle", 12, 1]]: foes.append(mk.call(1, q[0], q[1], q[2]))
	if out == "": for f in foes: S.order_move(f, at.x * 32, at.y * 32, true)
	if out == "": return
	var t0 := Time.get_ticks_msec()
	var n := 0
	var shots := []
	var was := -1
	var step := 0
	while Time.get_ticks_msec() - t0 < 19000:
		await RenderingServer.frame_post_draw
		var now := (Time.get_ticks_msec() - t0) / 1000.0
		if step == 0 and now > 2: step = 1; S.dig_in(sn.filter(func(_e): return true))
		if step == 1 and now > 4:
			step = 2
			for f in foes: S.order_move(f, at.x * 32, at.y * 32, true)
		if step == 2 and now > 15:
			step = 3
			for e in sn: if not e.dead: S.give(e, {type = "move", x = e.x + 32 * 5, y = e.y})
		if (Time.get_ticks_msec() - t0) * 15 / 1000 > n:
			n += 1
			shots.append(root.get_texture().get_image())
		var live := foes.filter(func(f) -> bool: return not f.dead).size()
		if live != was:
			was = live
			print("VAQT %.1f dushman %d, android HP %s, ornashgan %s" % [(Time.get_ticks_msec() - t0) / 1000.0, live, sn.map(func(e): return int(e.hp)), sn.map(func(e): return e.dug)])
	print("OXIRI dushman %d, android HP %s, qidiruv %s" % [was, sn.map(func(e): return int(e.hp)), S.ai.used])
	for i in shots.size(): shots[i].save_jpg("%s/f%04d.jpg" % [out, i], 0.92)
	print("KADR ", shots.size())
	quit()
