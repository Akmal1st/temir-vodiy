extends SceneTree
## Pistirma sahnasi: o'rmon chetidagi ikki snayper va o'tib ketayotgan Legion guruhi. O'ynab ko'rish:
##   godot --path godot -s res://tests/pistirma.gd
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
	# o'rmon cheti: o'zi panada, x bo'ylab 10 katak ochiq yer
	var at := Vector2i(-1, -1)
	var best := -1e9
	for y in range(8, S.H - 8):
		for x in range(8, S.W - 16):
			if S.cover[y * S.W + x] == 0 or S.terrain[y * S.W + x] >= 2: continue
			var free := 0
			for yy in range(-6, 7): for xx in range(3, 10):
				var i: int = (y + yy) * S.W + x + xx if y + yy >= 0 and y + yy < S.H else -1
				if i >= 0 and S.terrain[i] < 2 and S.bld[i] == 0 and S.height[i] == S.height[y * S.W + x]: free += 1
			var sc: float = free - Vector2(x, y).distance_to(Vector2(S.W, S.H) / 2) * 0.2
			if sc > best: best = sc; at = Vector2i(x, y)
	var mk := func(o: int, k: String, x: float, y: float):
		return S.create_unit(o, k, (at.x + x + 0.5) * 32, (at.y + y + 0.5) * 32)
	var sn := [mk.call(0, "sniper", 0, 0), mk.call(0, "sniper", 0, 1.5)]
	m.start_sim(S)
	S.compute_visibility()
	m.show_fps(false)
	while m.get("_loading") or not m.world.terrain.done(): await process_frame
	m.center_on((at.x + 4) * 32, at.y * 32)
	m._clamp_cam()
	m.select(sn) if m.has_method("select") else null
	print("JOY ", at, " ochiq ", best)
	var foes := []
	for q in [["guard", 7, -9], ["rocket", 8, -10], ["rifle", 6, -10], ["rifle", 7, -11], ["guard", 8, -12]]: foes.append(mk.call(1, q[0], q[1], q[2]))
	for f in foes: S.order_move(f, f.x, f.y + 20 * 32, true)
	if out == "": return
	var t0 := Time.get_ticks_msec()
	var n := 0
	var shots := []
	var was := -1
	while Time.get_ticks_msec() - t0 < 24000:
		await RenderingServer.frame_post_draw
		if (Time.get_ticks_msec() - t0) * 15 / 1000 > n:
			n += 1
			shots.append(root.get_texture().get_image())
		var live := foes.filter(func(f) -> bool: return not f.dead).size()
		if live != was:
			was = live
			print("VAQT %.1f dushman %d, snayper HP %s, yashirin %s" % [(Time.get_ticks_msec() - t0) / 1000.0, live, sn.map(func(e): return int(e.hp)), sn.map(func(e): return e.cloaked)])
	print("OXIRI dushman %d, snayper HP %s, qidiruv %s" % [was, sn.map(func(e): return int(e.hp)), S.ai.used])
	for i in shots.size(): shots[i].save_jpg("%s/f%04d.jpg" % [out, i], 0.92)
	print("KADR ", shots.size())
	quit()
