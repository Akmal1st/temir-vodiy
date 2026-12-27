extends SceneTree
## Omonat qoya sahnasi: tank jar labidagi qoyani uradi, u ostidagi guruhga tushadi. O'ynab ko'rish:
##   godot --path godot -s res://tests/qoya.gd
## Yozib olish: ... -- papka (kadrlar shu papkaga)
func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 10: await process_frame
	seed(3)
	var S = load("res://scripts/sim.gd").new(12, 96, 0, "normal", "", "")
	S.ai.enabled = false
	# atrofi eng ochiq, pastda keng yo'li bor qoya
	var tile := -1
	var best := -1
	for i in S.loose:
		var at: Vector2 = S.loose[i] / 32
		if at.x < 14 or at.y < 14 or at.x > S.W - 14 or at.y > S.H - 14: continue
		var n := 0
		for y in range(-4, 5): for x in range(-4, 5):
			var j: int = (int(at.y) + y) * S.W + int(at.x) + x
			if S.terrain[j] < 2 and not S.bld[j] and S.height[j] < S.height[i]: n += 1
		if n > best and U_seen(i, S): best = n; tile = i
	var to: Vector2 = S.loose[tile]
	var foes := []
	for q in 5:
		var c = S.path.nearest_free(int(to.x / 32) + q % 3 - 1, int(to.y / 32) + q / 3, int(to.x / 32), int(to.y / 32), 4)
		foes.append(S.create_unit(1, ["ltank", "rifle", "rifle", "guard", "rocket"][q], (c.x + 0.5) * 32, (c.y + 0.5) * 32))
		foes[-1].stance = 2
	var away := Vector2(to - Vector2(tile % S.W + 0.5, tile / S.W + 0.5) * 32).normalized().rotated(0.9)
	var g = S.path.nearest_free(int(to.x / 32 + away.x * 3.4), int(to.y / 32 + away.y * 3.4), int(to.x / 32), int(to.y / 32), 5)
	var guns := []
	for q in 2: guns.append(S.create_unit(0, "htank", (g.x + 0.5) * 32 + q * 26, (g.y + 0.5) * 32 + q * 20))
	for u in guns: u.stance = 2
	m.start_sim(S)
	S.show_all = true
	S.compute_visibility()
	m.show_fps(false)
	while m.get("_loading") or not m.world.terrain.done(): await process_frame
	m.center_on(to.x, to.y)
	m._clamp_cam()
	for u in guns: m.world.selected[u.id] = true
	if args.is_empty(): return
	var hit := false
	for f in 110:
		if f == 10: for u in guns: S.give(u, {type = "attack", target = S.tree_id(tile, 3)})
		for k in 4: await process_frame
		root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [args[0], f], 0.95)
		if S.fallen.has(tile) and not hit:
			hit = true
			print("QULADI kadr ", f)
	print("HP ", foes.map(func(e): return "%s %d/%d" % [e.kind, e.hp, e.max_hp]), " qulagan ", S.fallen.size())
	quit()

func U_seen(i: int, S) -> bool:   # qoya pastdan ko'rinib tursin: tushish joyi ekranda oldinda
	var p := Vector2(i % S.W + 0.5, i / S.W + 0.5) * 32
	return S.loose[i].x + S.loose[i].y > p.x + p.y
