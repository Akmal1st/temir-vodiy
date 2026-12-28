extends "res://tests/suite.gd"
## Ruda, qurilish, navbat, yaxshilash, xarita nuqtalari, devor va suvga qurish

const TESTS := {
	kuzatuv = KERAK,
	bino_daraxti = KERAK,
	yoldosh = KERAK,
	koloniya_erta = KERAK,
	koloniya_afzallik = KERAK,
	koloniya_yordam = KERAK,
	koloniya_zanjir = KERAK,
	qurilish = KERAK,
	navbat = KERAK,
	zavod_egasi = KERAK,
	yaxshilash = KERAK,
	kuchaytirish = KERAK,
	zaxira = KERAK,
	nuqtalar = KERAK,
	egallangan_joy = KERAK,
	aerodrom = KERAK,
	qurib_bolmaydigan = KERAK,
	boy_ruda = KERAK,
	ponton = KERAK,
	devor = KERAK,
}

## Bitta bo'limda 30 tagacha birlik navbatda turadi, ortig'i qo'shilmaydi, hammasi bekor bo'ladi
func navbat() -> void:
	var S := Sim.new(12345, 64)
	var hq := S.starts[0]
	S.create_building(0, "power", hq.x + 4, hq.y - 4)
	S.create_building(0, "barracks", hq.x + 4, hq.y)
	S.step(0.1)
	var q: Player.Queue = S.players[0].queues.infantry
	for i in 5: ok(Economy.enqueue(S, 0, "rifle", 5), "%d-beshlik qo'shilmadi" % (i + 1))
	ok(Economy.enqueue(S, 0, "rifle", 7) and q.list.size() == 30, "navbat %d ta" % q.list.size())
	ok(not Economy.enqueue(S, 0, "rifle"), "31-si qo'shildi")
	for i in 30: Economy.cancel(S, 0, "rifle")
	ok(q.list.is_empty(), "bekor bo'lmadi")
	S.close()

## Ruda yig'iladi, bino quriladi, birlik chiqadi, talablar va bekor qilish ishlaydi
func qurilish() -> void:
	var S := Sim.new(12345, 64)
	S.ai.enabled = false
	var p := S.players[0]
	S.step(U.TICK)
	ok(Economy.blocked(S, 0, "factory") != "", "zavod talabsiz ochiq")
	for kind: String in ["power", "refinery", "barracks", "factory", "power", "airfield", "power", "tech"]:
		p.credits = 5000
		ok(Economy.enqueue(S, 0, kind), kind + " navbatga qo'shilmadi: " + Economy.blocked(S, 0, kind))
		for i in 30 * 60:
			if p.queues.building.ready: break
			S.step(U.TICK)
		var b: Ent = null
		for r in range(2, 9):
			for y in range(-r, r + 1):
				for x in range(-r, r + 1):
					if b == null and maxi(absi(x), absi(y)) == r: b = Economy.place(S, 0, S.starts[0].x + x, S.starts[0].y + y, "building")
		ok(b != null, kind + " joylashmadi")
		for i in 60: S.step(U.TICK)
	var before := p.credits
	Economy.enqueue(S, 0, "ltank")
	for i in 60: S.step(U.TICK)
	Economy.cancel(S, 0, "ltank")
	ok(p.credits >= before and p.queues.vehicle.list.is_empty(), "bekor qilish pulni qaytarmadi")
	ok(Economy.enqueue(S, 0, "ltank", 3), "tank navbati")
	var n0 := _count(S, "ltank")
	var h0: float = p.stats.harvested
	for i in 30 * 60: S.step(U.TICK)
	ok(_count(S, "ltank") == n0 + 3, "3 ta tank chiqmadi")
	ok(p.stats.harvested > h0 + 500, "yig'uvchi pul olib kelmadi (%d)" % (p.stats.harvested - h0))
	print("iqtisod: yig'ilgan $%d, energiya %d/%d" % [p.stats.harvested, p.power, p.power_used])
	S.close()

## Yig'uvchi egallab olingan zavodga yuk to'kmaydi
func zavod_egasi() -> void:
	var S := _yard()
	var rs := S.create_building(0, "refinery", S.starts[0].x - 5, S.starts[0].y + 4)
	var hv := S.create_unit(0, "harvester", rs.x, (rs.ty + rs.h) * 32 + 16)
	hv.cargo = 400
	hv.ref_id = rs.id
	for state: String in ["toref", "unload"]:
		rs.owner = 1
		hv.hs = state
		hv.cargo = 400
		Economy.harvester(S, hv, 0.2)
		ok(hv.hs == "return" and hv.cargo == 400, "yuk raqib zavodiga to'kildi (%s)" % state)
	rs.dead = true
	hv.dead = true
	S.close()

## Tadqiqot puli, bekor qilish, saqlash va har bir yaxshilashning ta'siri
func yaxshilash() -> void:
	var S := Sim.new(11, 64)
	S.ai.enabled = false
	var p := S.players[0]
	p.credits = 50000
	_run(S, 0.1)
	ok(not Economy.start_research(S, 0, "ammo"), "markazsiz yaxshilash")
	var hq: Ent = S.entities.filter(func(e: Ent) -> bool: return e.kind == "hq" and e.owner == 0)[0]
	var at := func(k: String) -> Ent:
		for r in range(2, 14): for y in range(hq.ty - r, hq.ty + r): for x in range(hq.tx - r, hq.tx + r): if S.can_place(k, x, y): return S.create_building(0, k, x, y)
		return null
	for i in 4: at.call("power")
	var tech: Ent = at.call("tech")
	var tank := S.create_unit(0, "htank", hq.x, hq.y + 120)
	var bot := S.create_unit(0, "rifle", hq.x + 60, hq.y + 120)
	var speed := tank.speed
	_run(S, 0.1)
	var c0 := p.credits
	ok(Economy.start_research(S, 0, "nano") and not Economy.start_research(S, 0, "ammo"), "bir vaqtda bittadan")
	_run(S, 10)
	ok(absf(p.research_p - 240) < 2 and absf(c0 - p.credits - p.research_p) < 0.1, "tadqiqot puli %.1f" % p.research_p)
	Economy.cancel_research(S, 0)
	ok(absf(p.credits - c0) < 0.1, "bekor qilishda pul qaytmadi")
	Economy.start_research(S, 0, "nano")
	_run(S, 10)
	tech.built = 0.5   # markaz ishlamasa to'xtab turadi
	var was := p.research_p
	Economy.research(S, 0, 1)
	ok(p.research_p == was and p.research == "nano", "markazsiz davom etdi")
	tech.built = 1.0
	var S2 := _reload(S, "yaxshilash")
	ok(S2.players[0].research == "nano" and absf(S2.players[0].research_p - was) < 0.01, "tadqiqot saqlanmadi")
	S2.close()
	_run(S, 41)
	ok(p.upgrades.has("nano") and p.research == "", "yaxshilash tugamadi")
	p.upgrades.erase("nano")
	p.research = "engine"   # eski saqlashda boshlangan yaxshilash tugaydi va ishlaydi
	p.research_p = DB.upgrades.engine.cost - 1
	_run(S, 1)
	ok(p.upgrades.has("engine") and is_equal_approx(tank.speed, speed * 1.15), "motor")
	ok(is_equal_approx(S.create_unit(0, "ltank", hq.x, hq.y + 150).speed, p.def_of("ltank").speed * 1.15) and bot.speed == DB.units.rifle.speed, "yangi birlik tezligi")
	# ta'sirlar
	var hurt := func(u: Ent) -> float:
		u.hp = u.max_hp
		Combat.damage(S, u, 20, "bullet", null, 1)
		return u.max_hp - u.hp
	var a: float = hurt.call(tank)
	var b: float = hurt.call(bot)
	p.upgrades.merge({armor = true, body = true})
	ok(is_equal_approx(hurt.call(tank), a * 0.85) and is_equal_approx(hurt.call(bot), b * 0.8), "zirh va korpus")
	bot.hp = 10
	Economy.field_repair(S)
	ok(bot.hp == 10, "yaxshilashsiz tiklandi")
	p.upgrades.nano = true
	bot.hit_t = S.time
	Economy.field_repair(S)
	ok(bot.hp == 10, "jangda tiklandi")
	bot.hit_t = S.time - 9
	Economy.field_repair(S)
	ok(is_equal_approx(bot.hp, 10 + bot.max_hp * 0.015), "o'zini tiklash")
	S.projectiles.clear()
	var foe := S.create_unit(1, "htank", tank.x + 100, tank.y)
	Combat.fire(S, tank, foe, tank.weapon)
	p.upgrades.ammo = true
	Combat.fire(S, tank, foe, tank.weapon)
	ok(is_equal_approx(S.projectiles[-1].dmg, S.projectiles[0].dmg * 1.12), "o'q-dori")
	S.close()

## Zaxira yig'uvchi: ikkala tomonga teng, bir marta, faqat pul tugaganda
func zaxira() -> void:
	# qoida ikkala tomonga teng, bir marta; pul bo'lsa yoki kampaniyada ishlamaydi
	for o in 2:
		var a := _arena()
		var Q: Sim = a[0]
		var pl := Q.players[o]
		var at := Q.starts[o]
		for r in range(3, 10): for x in range(at.x - r, at.x + r): if not pl.counts.has("refinery") and Q.can_place("refinery", x, at.y + 3):
			Q.create_building(o, "refinery", x, at.y + 3)
			Economy.count_and_power(Q)
		var cnt := func() -> int: return Q.entities.filter(func(e: Ent) -> bool: return e.kind == "harvester" and e.owner == o and not e.dead).size()
		for e in Q.entities: if e.kind == "harvester": e.dead = true
		pl.stats.harvested = 100.0
		pl.credits = 5000
		_run(Q, 40)
		ok(cnt.call() == 0, "pul bor: zaxira kerak emas")
		pl.credits = 100
		_run(Q, 25)
		ok(cnt.call() == 0, "zaxira erta keldi")
		_run(Q, 10)
		ok(cnt.call() == 1 and pl.aid_used, "zaxira yig'uvchi kelmadi (tomon %d)" % o)
		for e in Q.entities: if e.kind == "harvester": e.dead = true
		pl.credits = 100
		_run(Q, 45)
		ok(cnt.call() == 0, "zaxira faqat bir marta")
		Q.close()

## Neft va Kuzatuv minoralari: egallash, daromad, bahs, ko'rish, buzish
func nuqtalar() -> void:
	var S := Sim.new(11, 64)
	S.ai.enabled = false
	var d: Ent = null
	var w: Ent = null
	for e in S.entities:
		if e.kind == "derrick" and d == null: d = e
		if e.kind == "watchtower" and w == null: w = e
	var by := func(o: int, k: String, b: Ent, far := 1.0) -> Ent:
		var p := S.path.nearest_free(b.tx, b.ty + b.h, b.tx, b.ty + b.h, 6)
		return S.create_unit(o, k, p.x * 32 + 16, (p.y + far - 1) * 32 + 16)
	# neft: muhandis egallaydi, pul keladi, sotilmaydi, buzilsa neytral
	S.order_enter(by.call(0, "engineer", d), d)
	_run(S, 4)
	ok(d.owner == 0, "neftni egallash")
	var c0: float = S.players[0].credits
	_run(S, 20)
	ok(S.players[0].credits - c0 == 100, "neft daromadi %s" % (S.players[0].credits - c0))
	ok(Economy.sell(S, d) == -1, "neft sotildi")
	S.order_enter(by.call(1, "engineer", d), d)
	_run(S, 4)
	ok(d.owner == 1, "raqib neftni egallashi")
	Combat.damage(S, d, 1e6, "super", null, 0)
	_run(S, 1)
	ok(d.dead and S.get_ent(d.id) == null and S.bld[d.ty * S.W + d.tx] == 0, "neft minorasi buzilmadi")
	# minora: yonida turish, bahs, raqibga o'tish, ko'rish
	var a: Ent = by.call(0, "rifle", w)
	_run(S, 3)
	ok(w.owner == 2 and w.cap_t > 2, "minora erta o'tdi")
	_run(S, 2)
	S.compute_visibility()
	var seen := 0
	for i in S.W * S.H: if S.vis[0][i] and Vector2(i % S.W - w.tx, i / S.W - w.ty).length() > 8: seen += 1
	ok(w.owner == 0 and seen > 30, "minora egallash va ko'rish (%d)" % seen)
	a.stance = Ent.CEASE
	var foe: Ent = by.call(1, "rifle", w)
	foe.stance = Ent.CEASE
	_run(S, 6)
	ok(w.owner == 0, "bahsli minora o'tib ketdi")
	a.dead = true
	_run(S, 5)
	ok(w.owner == 1, "raqib minorani egallashi")
	Combat.damage(S, w, 100, "super", null, 0)
	ok(w.hp == w.max_hp - 100, "minora shikastlanmadi")
	_reload(S, "nuqtalar").close()
	# faqat nuqtasi qolgan o'yinchi yutqazadi
	for e in S.entities: if e.owner == 1 and not e.def.has("point"): e.dead = true
	_run(S, 2)
	ok(S.over == "win", "nuqta egasini tirik hisobladi")
	S.close()

## Muhandis egallagan bino atrofida qurish mumkin, Kuzatuv minorasi atrofida esa yo'q; yo'qotilsa, ruxsat ham yo'qoladi
## Bino daraxti: qurilgan bino keyingilariga yo'l ochadi, panelda yopiqlari ko'rinmaydi
func bino_daraxti() -> void:
	var S := Sim.new(5, 64, 0, "normal", "geyser")
	S.bot_of(1).enabled = false
	var p := S.players[0]
	var side := Sidebar.new()
	Engine.get_main_loop().root.add_child(side)
	side.start(S)
	var shown := func() -> Array: return side._btn.keys().filter(func(k: String) -> bool: return not side._btn[k].get_meta("wait"))
	p.counts = {hq = 1}
	side._sync_open()
	ok(shown.call().has("power") and not shown.call().has("refinery") and not shown.call().has("rifle"), "boshida: %s" % [shown.call()])
	var last := 0
	for q: Array in [["power", ["refinery", "barracks"]], ["barracks", ["rifle", "turret", "wall", "sniper"]], ["refinery", ["factory"]], ["factory", ["airfield", "depot", "ltank", "htank", "arty"]], ["airfield", ["jet", "heli", "ironshield", "tech"]], ["depot", ["mcv"]], ["tech", ["laser"]]]:
		for k: String in q[1]: ok(not shown.call().has(k), "%s dan oldin %s ochiq" % [q[0], k])
		p.counts[q[0]] = 1
		ok(side._sync_open(), q[0] + ": panel yangilanmadi")
		for k: String in q[1]: ok(shown.call().has(k), "%s dan keyin %s yopiq" % [q[0], k])
		ok(shown.call().size() > last, q[0] + " hech narsa ochmadi")
		last = shown.call().size()
	# buzilsa yopiladi, navbatdagisi esa qoladi
	p.queues.vehicle.list.append("mcv")
	p.counts.erase("depot")
	side._sync_open()
	ok(shown.call().has("mcv"), "navbatdagi yashirildi")
	p.queues.vehicle.list.clear()
	side._sync_open()
	ok(not shown.call().has("mcv") and Economy.blocked(S, 0, "mcv") != "", "Ustaxonasiz Ko'chma shtab ochiq")
	side.queue_free()
	S.close()

func egallangan_joy() -> void:
	var S := Sim.new(11, 64)
	S.ai.enabled = false
	S.show_all = true
	S.explored.fill(1)
	var spot := func(b: Ent) -> Vector2i:
		for r in range(1, 4): for y in range(b.ty - r - 1, b.ty + b.h + r): for x in range(b.tx - r - 1, b.tx + b.w + r):
			if S.why_not("turret", x, y, 0, true) in ["", "Bazadan uzoq"] and S.can_place("turret", x, y): return Vector2i(x, y)
		return Vector2i(-1, -1)
	var kinds := {}
	for b in S.entities.duplicate():
		if not b.kind in ["derrick", "workshop", "watchtower"] or kinds.has(b.kind): continue
		var at: Vector2i = spot.call(b)
		if at.x < 0: continue
		var was := S.why_not("turret", at.x, at.y, 0, true)
		if was != "Bazadan uzoq" or S.can_place("turret", at.x, at.y, 1, true): continue   # baza yonidagi nuqta: farqi bilinmaydi
		kinds[b.kind] = true
		if b.kind == "watchtower": Combat.take(b, 0)
		else:
			var p := S.path.nearest_free(b.tx, b.ty + b.h, b.tx, b.ty + b.h, 6)
			S.order_enter(S.create_unit(0, "engineer", p.x * 32 + 16, p.y * 32 + 16), b)
			_run(S, 4)
		ok(b.owner == 0, b.kind + " egallanmadi")
		ok(S.can_place("turret", at.x, at.y, 0, true) == (b.kind != "watchtower"), "%s atrofida qurish: %s" % [b.kind, S.why_not("turret", at.x, at.y, 0, true)])
		ok(not S.can_place("turret", at.x, at.y, 1, true), b.kind + ": raqib ham qura oladi")
		Combat.take(b, 1)
		ok(not S.can_place("turret", at.x, at.y, 0, true), b.kind + ": yo'qotilgach ham qurilyapti")
	ok(kinds.has("derrick") and kinds.has("watchtower"), "sinalgan nuqtalar: %s" % [kinds.keys()])
	S.close()

## Boy ruda: bir xil yuk 1.5 baravar pul beradi
func boy_ruda() -> void:
	var got: Array[float] = []
	for rich in 2:
		var S := Sim.new(11, 64)
		S.ai.enabled = false
		var hq: Ent = S.entities.filter(func(e: Ent) -> bool: return e.kind == "hq" and e.owner == 0)[0]
		var spot := Vector2i(-1, -1)
		for y in range(hq.ty - 8, hq.ty + 9): for x in range(hq.tx - 8, hq.tx + 9): if spot.x < 0 and S.can_place("refinery", x, y, 0, true): spot = Vector2i(x, y)
		var r := S.create_building(0, "refinery", spot.x, spot.y)
		S._rich.fill(rich)
		for e in S.entities: if e.kind == "harvester": e.dead = true
		var h := S.create_unit(0, "harvester", r.x, (r.ty + r.h) * 32 + 16)
		var s0: float = S.players[0].stats.harvested
		var load_ := 0.0
		for i in 30 * 240:
			S.step(U.TICK)
			load_ = maxf(load_, h.cargo)
			if S.players[0].stats.harvested > s0 and h.cargo <= 0: break
		got.append((S.players[0].stats.harvested - s0) / load_)
		S.close()
	ok(got[0] > 0 and is_equal_approx(got[1], got[0] * 1.5), "boy ruda %s" % [got])

## Har xaritada Kema zavodi va pontonga joy bor
func ponton() -> void:
	# --- suv: har xaritada Kema zavodi va pontonga joy bor
	var yards := 0
	for q: Array in [[1, 48], [2, 48], [3, 48], [11, 64], [777, 64], [5, 80]]:
		var M := Sim.new(q[0], q[1], 0, "normal", "", "", true)
		M.explored.fill(1)
		var st := M.starts[0]
		var yard := false
		var pont := Vector2i(-1, -1)
		for y in range(maxi(0, st.y - 16), mini(M.H, st.y + 17)): for x in range(maxi(0, st.x - 16), mini(M.W, st.x + 17)):
			if not yard and M.can_place("shipyard", x, y, 0, true): yard = true
			if pont.x < 0 and M.terrain[y * M.W + x] == U.Ter.WATER and M.can_place("cannon", x, y, 0, true): pont = Vector2i(x, y)
		yards += 1 if yard else 0
		if pont.x >= 0:
			ok(not M.can_place("cannon", pont.x, pont.y) and not M.can_place("barracks", pont.x, pont.y, 0, true) and not M.can_place("wall", pont.x, pont.y, 0, true), "suvga faqat ruxsat etilganlar")
			var near0 := M._near_own_base(0, pont.x, pont.y + 8, 1, 1, 3)
			var b := M.create_building(0, "cannon", pont.x, pont.y)
			ok(b.afloat and M.level(b) >= 0 and M._near_own_base(0, pont.x, pont.y + 8, 1, 1, 3) == near0, "ponton bazani kengaytirmaydi")
			if q == [1, 48]: _reload(M, "ponton").close()
		ok(pont.x >= 0, "pontonga joy yo'q %s" % [q])
		M.close()
	print("suv: Kema zavodiga joy bor xaritalar %d / 6" % yards)
	ok(yards >= 5, "Kema zavodiga joy yo'q")

## Devor chizish: navbatsiz, pul yetguncha
func devor() -> void:
	var a := _arena()
	var S: Sim = a[0]
	var hq := S.starts[0]
	var p := S.players[0]
	var cost := Economy.cost_of("wall")
	ok(Economy.blocked(S, 0, "wall") != "" and Economy.place_walls(S, 0, S.starts[0] + Vector2i(-5, 0), S.starts[0] + Vector2i(-5, 0)) == 0, "Robot zavodisiz devor qurildi")
	S.create_building(0, "barracks", hq.x + 5, hq.y)
	Economy.count_and_power(S)
	ok(cost == 25, "devor narxi")
	Economy.count_and_power(S)
	var box := Economy.wall_line(Vector2i(2, 2), Vector2i(7, 6), true)
	var uniq := {}
	for q in box: uniq[q] = true
	ok(box.size() == 18 and uniq.size() == 18, "to'rtburchak devor (%d)" % box.size())
	var from := Vector2i(-1, -1)
	for y in range(hq.y - 6, hq.y + 7): for x in range(hq.x - 6, hq.x - 1): if from.x < 0 and range(5).all(func(i: int) -> bool: return S.can_place("wall", x, y + i, 0, true)): from = Vector2i(x, y)
	p.credits = 1000
	p.queues.defense.list.assign(["wall"])   # eski saqlashdagi navbat
	var built: int = p.stats.buildings_built
	ok(Economy.place_walls(S, 0, from, from + Vector2i(0, 4)) == 5 and is_equal_approx(p.credits, 1000 - 5 * cost), "5 bo'lak birdan ($%d)" % p.credits)
	ok(p.queues.defense.list.is_empty() and p.stats.buildings_built == built, "devor navbat va ballga ta'sir qilmaydi")
	p.credits = 60
	for e in S.entities: if e.kind == "wall": e.hp = 0; Combat.kill(S, e, 1, null)
	_run(S, 0.1)
	ok(Economy.place_walls(S, 0, from, from + Vector2i(0, 4)) == 2 and p.credits == 10, "pul yetguncha")
	S.close()

	ok(Economy.wall_line(Vector2i(1, 1), Vector2i(4, 3)).size() == 6, "devor chizig'i")

## Aerodrom radarni ham bajaradi; eski alohida Radar ishlayveradi, lekin qayta qurilmaydi
func aerodrom() -> void:
	ok(not DB.c.BUILD_ORDER.has("radar") and DB.c.BUILD_ORDER.has("airfield"), "ro'yxatda faqat Aerodrom")
	for sec: Dictionary in [DB.units, DB.buildings]: for k: String in sec: ok(not "radar" in sec[k].get("req", []), k + " hali Radar talab qiladi")
	for old in [false, true]:
		var S := Sim.new(12345, 74, 0, "normal", "port")
		for b in S.bots: b.enabled = false
		var p := S.players[0]
		var at := S.starts[0]
		p.credits = 9000
		for q: Array in [["power", -5, 0], ["power", -5, 4], ["refinery", 0, 6], ["barracks", 5, 0], ["factory", 5, 4]]: S.create_building(0, q[0], at.x + q[1], at.y + q[2])
		Economy.count_and_power(S)
		ok(Economy.blocked(S, 0, "airfield") == "" and Economy.blocked(S, 0, "radar") != "", "Zavoddan keyin Aerodrom ochiladi, Radar yo'q")
		ok(Economy.blocked(S, 0, "tech") != "" and Economy.blocked(S, 0, "jet") != "" and Economy.blocked(S, 0, "htank") == "", "Aerodromsiz texnologiya yopiq")
		S.create_building(0, "radar" if old else "airfield", at.x - 1, at.y - 6)
		Economy.count_and_power(S)
		for k: String in ["tech", "htank", "arty"]: ok(Economy.blocked(S, 0, k) == "", "%s ochilmadi (eski: %s)" % [k, old])
		ok((Economy.blocked(S, 0, "heli") == "") == not old, "vertolyot faqat Aerodromdan")
		ok(Economy.plane_room(S, 0) == (0 if old else 4), "samolyot joyi")

## Shu xaritada qurib bo'lmaydigan bino paneldan yo'qoladi; superqurollar o'chirilsa hech kim qurolmaydi, tanlov saqlanadi
func qurib_bolmaydigan() -> void:
	var hidden := 0
	for q: Array in [[3, 74], [5, 74], [6, 96], [4, 74], [4, 96]]:
		for seed_ in [97, 194]:
			var S := Sim.new(seed_, q[1], 0, "normal", "", "", true, true, q[0])
			var yes := S.possible("shipyard")
			ok(S.possible("gunboat") == yes, "kema zavod bilan birga")
			if q[0] != 4: ok(yes, "suvli xaritada kema bor (tur %d)" % q[0])
			elif not yes: hidden += 1
			ok(S.possible("factory") and S.possible("ltank") and S.possible("heli"), "quruqlik va havo doim bor")
			S.close()
	ok(hidden >= 2, "cho'lda kemalar yashirilmadi: %d / 4" % hidden)
	# suvsiz xaritada yo'q; baza suv bo'yiga yetsa ochiladi
	var S := Sim.new(5, 74)
	for i in S.terrain.size(): if S.terrain[i] == U.Ter.WATER: S.terrain[i] = U.Ter.GRASS
	for k: String in ["shipyard", "gunboat", "sub", "seafort"]: ok(not S.possible(k), "suvsiz xaritada chiqdi: " + k)
	var mid := Vector2i(S.W / 2, S.H / 2)
	for y in range(mid.y, mid.y + 6): for x in range(mid.x, mid.x + 6): S.terrain[y * S.W + x] = U.Ter.WATER
	var b := S.create_building(0, "power", mid.x - 4, mid.y)
	ok(not S.possible("shipyard") and S.possible("shipyard", 0, b) and S.possible("sub", 0, b), "suvga yetgan bino kemalarni ochadi")
	S.close()
	for on in [true, false]:
		S = Sim.new(12345, 74, 0)
		S.supers = on
		for o in 2:
			S.players[o].credits = 90000
			var at := S.starts[o]
			var k: String = "orbital" if S.players[o].faction == 0 else "missile"
			for need: String in ["power", "refinery", "barracks", "factory", "airfield", "tech"]:
				var spot := Vector2i(-1, -1)
				for r in range(3, 24):
					if spot.x >= 0: break
					for y in range(at.y - r, at.y + r): for x in range(at.x - r, at.x + r): if spot.x < 0 and S.can_place(need, x, y): spot = Vector2i(x, y)
				S.create_building(o, need, spot.x, spot.y)
			Economy.count_and_power(S)
			ok((Economy.blocked(S, o, k) == "") == on and S.possible(k) == on, "superqurol %s, yoqilgan: %s (%s)" % [k, on, Economy.blocked(S, o, k)])
			if not on:
				Economy.enqueue(S, o, k)
				ok(S.players[o].queues.defense.list.is_empty(), "o'chirilgan superqurol navbatga tushdi")
		var back := Sim.restore(S.serialize())
		ok(back.supers == on, "tanlov saqlanmadi")
		back.close()
		S.close()

## Yo'ldosh kuzatuvi: qora parda ko'tariladi, dushman esa ko'rinmaydi; raqibniki o'yinchiga ta'sir qilmaydi
func yoldosh() -> void:
	var S := Sim.new(12345, 64, 0)
	S.bot_of(1).enabled = false
	var c := S.starts[0]
	S.create_building(0, "tech", c.x + 5, c.y)
	S.create_building(1, "tech", S.starts[1].x + 5, S.starts[1].y)
	_run(S, 0.5)
	ok(S.explored.count(0) > 0, "xarita oldindan ochiq")
	for o in [1, 0]:
		var p := S.players[o]
		p.research = ""
		p.credits = 5000
		ok(Economy.start_research(S, o, "sat"), "boshlanmadi")
		p.research_p = DB.upgrades.sat.cost - 1
		_run(S, 1)
		ok(p.upgrades.has("sat"), "tugamadi")
		ok((S.explored.count(0) == 0) == (o == 0), "parda, ega %d" % o)
	var foe: Ent = S.entities.filter(func(e: Ent) -> bool: return e.kind == "hq" and e.owner == 1)[0]
	ok(not S.map_revealed() and not foe.seen and S.vis[0].count(1) < S.W * S.H / 2, "dushman ham ochildi")
	var S2 := _reload(S, "yoldosh")
	ok(S2.explored.count(0) == 0, "saqlanmadi")
	S2.close()
	S.close()

## Superqurollar Mudofaa bo'limida; Super radar o'rnida Tadqiqot markazidagi yaxshilash (Aerodrom va energiya bilan ishlaydi)
func kuzatuv() -> void:
	for k: String in ["orbital", "missile"]:
		ok(DB.c.DEFENSE_ORDER.has(k) and not DB.c.BUILD_ORDER.has(k) and Economy.cat_of(k) == "defense", k + " Mudofaada emas")
	var S := Sim.new(12345, 64, 0)
	ok(not DB.c.BUILD_ORDER.has("superradar") and Economy.blocked(S, 0, "superradar") != "", "Super radar hali quriladi")
	var p := S.players[0]
	p.counts = {tech = 1, power = 9}
	var c := S.starts[0]
	S.create_building(0, "tech", c.x + 5, c.y)
	for id: String in ["scan", "body", "engine"]: ok(Economy.research_blocked(S, 0, id) == "-", id + ": eski yaxshilash hali o'tkaziladi")
	for k: String in ["forcegen", "bazaar"]: ok(not DB.c.BUILD_ORDER.has(k) and not DB.buildings[k].get("buildable", true), k + " hali quriladi")
	ok(Economy.research_blocked(S, 0, "sat") == "" and Economy.research_blocked(S, 0, "nano") == "", "markaz bilan ochilmadi")
	p.counts.airfield = 1
	p.low_power = false
	ok(not S.map_revealed(), "xarita oldindan ochiq")
	p.upgrades.scan = true
	ok(S.map_revealed(), "xarita ochilmadi")
	p.low_power = true
	ok(not S.map_revealed(), "energiyasiz ham ochiq")
	p.low_power = false
	p.counts.erase("airfield")
	ok(not S.map_revealed(), "Aerodromsiz ham ochiq")
	p.upgrades.clear()
	S.create_building(0, "superradar", c.x - 6, c.y)
	ok(S.map_revealed(), "eski saqlashdagi Super radar ishlamadi")
	# eski saqlashda binolar navbatida qolgan superqurol
	for busy in [false, true]:
		var q: Player.Queue = p.queues.building
		var d: Player.Queue = p.queues.defense
		q.list.assign(["orbital"])
		q.progress = 700
		d.list.assign(["turret"] if busy else [])
		d.progress = 0
		p.credits = 100
		Economy.resort(p)
		ok(q.list.is_empty() and q.progress == 0 and d.list == (["turret"] if busy else ["orbital"]) and p.credits + d.progress == 800, "eski navbat (band: %s)" % busy)
	S.close()

## Koloniya obyekti Aerodromdan keyin ochiladi: Tadqiqot markazi shart emas; boshqa koloniyaniki yopiq; tavsifi raqamga mos
func koloniya_erta() -> void:
	for q: Dictionary in DB.c.COLONIES:
		var k: String = q.element
		var d: Dictionary = DB.units[k] if DB.units.has(k) else DB.buildings[k]
		var S := Sim.new(77, 74, int(q.faction), "normal", q.id)
		var p := S.players[0]
		p.counts = {hq = 1, power = 3, refinery = 1, barracks = 1, factory = 1}
		var need: String = {drone = "airfield", seafort = "shipyard"}.get(k, "depot")   # o'z yo'nalishining binosi
		ok(d.req == [need], "%s: talab %s" % [k, d.req])
		var why := Economy.blocked(S, 0, k)
		ok(why.contains(DB.buildings[need].name), "%s %ssiz: '%s'" % [k, need, why])
		p.counts[need] = 1
		why = Economy.blocked(S, 0, k)
		ok(why == "", "%s o'z binosi bilan ochilmadi: '%s'" % [k, why])
		p.colony = "yoq"
		ok(Economy.blocked(S, 0, k) != "", k + " boshqa koloniyaga ochiq")
		S.close()
	var w: Dictionary = DB.units.rtruck
	ok(w.desc.contains("%d soniya" % w.weapon.reload), "Raketa yuk mashinasi tavsifi")

## To'rt koloniyaning boshlang'ich afzalligi va voz kechishi (balance.json PERKS)
func koloniya_afzallik() -> void:
	for id: String in ["arctic", "sky", "fort", "caravan", "quake", "oasis", "scorpion", "aurora", "port", "geyser"]:
		var q := Lobby.colony(id)
		var S := Sim.new(77, 74, int(q.faction), "normal", id)
		var p := S.players[0]
		ok(not p.perks.is_empty(), id + ": afzallik yo'q")
		p.counts = {hq = 1, power = 3, refinery = 1, barracks = 1, factory = 1, airfield = 1, tech = 1}
		for k: String in p.perks.get("ban", []): ok(Economy.blocked(S, 0, k) != "", "%s: %s ochiq qolgan" % [id, k])
		for k: String in ["ltank", "arty", "htank"]: if not k in p.perks.get("ban", []): ok(Economy.blocked(S, 0, k) == "", "%s: %s yopiq" % [id, k])
		var tank := S.create_unit(0, "ltank", 900, 900)
		var bot := S.create_unit(0, "rifle", 900, 950)
		var truck := S.create_unit(0, "harvester", 900, 990)
		ok(is_equal_approx(tank.speed, tank.def.speed * float(p.perks.get("speed", 1.0))), "%s: tank tezligi %f" % [id, tank.speed])
		ok(is_equal_approx(bot.speed, DB.units.rifle.speed) and is_equal_approx(truck.speed, DB.units.harvester.speed), id + ": robot yoki yig'uvchi tezligi o'zgargan")
		S.close()
	var F := Sim.new(77, 74, 1, "normal", "fort")
	eq(Economy.price(F.players[0], "wall"), roundi(DB.buildings.wall.cost / 2.0), "arzon devor")
	F.close()
	var N := Sim.new(77, 74, 0, "normal", "sky")
	eq(Economy.price(N.players[0], "airfield"), roundi(DB.buildings.airfield.cost * 0.7), "arzon Aerodrom")
	eq(Economy.price(N.players[0], "power"), int(DB.buildings.power.cost), "boshqa bino narxi")
	N.close()
	# mudofaa sekinlashtiradi, sekinlashganni Kriyo tank tezroq muzlatadi
	var A := Sim.new(77, 74, 0, "normal", "arctic")
	var foe := A.create_unit(1, "htank", 1000, 1000)
	var gun := A.create_building(0, "turret", 34, 34)
	Combat.damage(A, foe, 5, "bullet", gun)
	ok(foe.slow_t > A.time and is_equal_approx(foe.slow_k, DB.c.PERKS.arctic.chill) and foe.chill_t > A.time, "minora sekinlashtirmadi")
	var ice := A.create_unit(0, "cryo", 1060, 1000)
	var after := [0.0, 0.0]
	for i in 2:
		foe.hp = 1e6
		foe.cryo_acc = 0.0
		foe.cryo_last = -9.0
		foe.frozen_t = 0.0
		while foe.frozen_t <= A.time and after[i] < 10:
			foe.chill_t = A.time + 9 if i else 0.0
			Combat.fire(A, ice, foe, ice.weapon)
			A.time += ice.weapon.rate
			after[i] += ice.weapon.rate
	ok(after[1] < after[0] - 0.5, "tezroq muzlash: %s" % [after])
	A.close()
	# kampaniya xaritasida (gen 1) koloniya qoidalari yo'q
	var C := Sim.new(77, 64, 0, "normal", "arctic", "", true, true, 1)
	ok(C.players.all(func(p: Player) -> bool: return p.perks.is_empty()), "kampaniyada afzallik bor")
	C.close()

## Ikkinchi oltilik: afzallik, obyekt va yordam bir-biriga ulanganini tekshiradi
func koloniya_zanjir() -> void:
	# Zilzila darasi: binolarga ko'p zarar, silkinish faqat dushman binolariga
	var Q := Sim.new(77, 74, 1, "normal", "quake")
	var P := Sim.new(77, 74, 1, "normal", "fort")
	var lost: Array[float] = []
	for S: Sim in [Q, P]:
		var b := S.create_building(1, "power", 40, 40)
		Combat.damage(S, b, 50, "shell", S.create_unit(0, "ltank", 1100, 1100))
		lost.append(b.max_hp - b.hp)
	ok(is_equal_approx(lost[0], lost[1] * 1.1), "binoga zarar: %s" % [lost])
	var far := Q.create_building(1, "refinery", 50, 40)
	var near := Q.create_building(1, "refinery", 40, 43)
	var mine := Q.create_building(0, "power", 37, 40)
	var foot := Q.create_unit(1, "rifle", near.x, near.y)
	Support.land(Q, {kind = "tremor", x = near.x, y = near.y, radius = 4, dmg = 300, owner = 0})
	ok(is_equal_approx(near.max_hp - near.hp, 300) and far.hp == far.max_hp and mine.hp == mine.max_hp and foot.hp == foot.max_hp, "silkinish: %f" % near.hp)
	Q.close()
	P.close()
	# Vohalar: shifo faqat dron yonidagi robotlarga
	var O := Sim.new(77, 74, 1, "normal", "oasis")
	O.entities.clear()
	eq(Economy.price(O.players[0], "rifle"), roundi(DB.units.rifle.cost * 0.9), "arzon robot")
	eq(Economy.price(O.players[0], "ltank"), roundi(DB.units.ltank.cost * 1.15), "qimmat tank")
	O.create_building(0, "airfield", 30, 30)
	O.create_unit(0, "medic", 900, 900)
	var hurt := O.create_unit(0, "guard", 940, 900)
	var away := O.create_unit(0, "guard", 1300, 900)
	var tank := O.create_unit(0, "ltank", 900, 940)
	for e: Ent in [hurt, away, tank]: e.hp = e.max_hp * 0.3
	O.players[0].counts = {airfield = 1}
	O.players[0].sup = 200
	eq(Support.use(O, 0), "", "shifo")
	ok(is_equal_approx(hurt.hp, hurt.max_hp * 0.7) and is_equal_approx(away.hp, away.max_hp * 0.3) and is_equal_approx(tank.hp, tank.max_hp * 0.3), "shifo kimga tegdi")
	O.close()
	# Chayon darasi: o'rmonda qimirlamagan robot ko'rinmaydi, ochiq yerda ko'rinadi
	for id: String in ["scorpion", "fort"]:
		var S := Sim.new(77, 74, 1, "normal", id)
		var wood := S.cover.find(1)
		var open := S.tile_of(S.starts[0].x * 32, S.starts[0].y * 32)
		var a := S.create_unit(0, "guard", (wood % S.W + 0.5) * 32, (wood / S.W + 0.5) * 32)
		var b := S.create_unit(0, "guard", (open % S.W + 0.5) * 32, (open / S.W + 0.5) * 32)
		for i in 2:
			S.time += 3
			for e: Ent in [a, b]: Combat.update_unit(S, e, 0.01)
		ok(a.cloaked == (id == "scorpion") and not b.cloaked, "%s: pistirma %s %s" % [id, a.cloaked, b.cloaked])
		a.fired_t = S.time
		Combat.update_unit(S, a, 0.01)
		ok(not a.cloaked, id + ": otgan robot yashirin qoldi")
		S.close()
	# Qutb yog'dusi: mustahkam bino, gumbaz parda paytida kuchliroq
	var A := Sim.new(77, 74, 0, "normal", "aurora")
	var N := Sim.new(77, 74, 0, "normal", "sky")
	lost.clear()
	for S: Sim in [A, N]:
		var b := S.create_building(0, "power", 40, 40)
		Combat.damage(S, b, 50, "shell", S.create_unit(1, "ltank", 1100, 1100))
		lost.append(b.max_hp - b.hp)
	ok(is_equal_approx(lost[0], lost[1] * 0.85), "mustahkam bino: %s" % [lost])
	A.create_unit(0, "aegis", 1000, 1000)
	Economy.count_and_power(A)
	var under := A.create_unit(0, "ltank", 1030, 1000)
	var k := [Combat._dome_mult(A, under), 0.0]
	A.players[0].rush_t = A.time + 5
	k[1] = Combat._dome_mult(A, under)
	ok(is_equal_approx(k[0], 0.7) and is_equal_approx(k[1], 0.4), "parda: %s" % [k])
	ok(is_equal_approx(A.speed_mult(under), 1.0) or A.ramp[A.tile_of(under.x, under.y)], "parda tezlikni o'zgartirdi")
	A.close()
	N.close()
	# Geyzerlar: ko'p energiya, To'liq quvvat navbatni tezlatib, energiyani yeydi
	var G := Sim.new(77, 74, 0, "normal", "geyser")
	G.entities.clear()
	G.create_building(0, "power", 40, 40)
	G.create_building(0, "geotherm", 44, 40)
	Economy.count_and_power(G)
	var g := G.players[0]
	eq(g.power, roundi(DB.buildings.power.power * 1.25 + DB.buildings.geotherm.power), "energiya")
	var was := [Economy.build_time(G, 0, "htank"), g.power_used]
	g.rush_t = G.time + 5
	Economy.count_and_power(G)
	ok(is_equal_approx(Economy.build_time(G, 0, "htank"), was[0] / 2.0) and g.power_used == was[1] + 100 and is_equal_approx(Economy.due(G, g, "htank"), DB.units.htank.cost * 0.75), "to'liq quvvat")
	G.close()
	# Port: cho'lda yopiq, tasodifiy tanlovda ham chiqmaydi
	var lb := Lobby.new({players = [{faction = 0, colony = "port", difficulty = "normal", team = 0, color = 0, pos = 0}, {faction = 0, colony = "", difficulty = "normal", team = 1, color = 1, pos = 1}], land = 0})
	eq(lb.closed("port"), "", "vodiyda port")
	lb.land = Lobby.DRY
	lb._grow()
	ok(lb.closed("port") != "" and lb.closed("sky") == "" and lb.rows[0].colony != "port", "cho'lda port ochiq")
	var got: Array = []
	lb.start.connect(func(_s: int, _n: int, list: Array, _t: String, gen: int, _u: bool) -> void: got.append([list[0].colony, list[1].colony, gen]))
	for i in 40: lb.go()
	ok(got.size() == 40 and got.all(func(q: Array) -> bool: return q[1] != "port"), "cho'lda tasodifiy port")
	lb.land = -1
	lb.rows[0].colony = "port"
	for i in 40: lb.go()
	ok(got.slice(40).all(func(q: Array) -> bool: return q[2] != 3 + Lobby.DRY), "port tasodifiy cho'lga tushdi")
	lb.free()

func koloniya_yordam() -> void:
	for id: String in ["arctic", "sky", "fort", "caravan", "quake", "oasis", "scorpion", "aurora", "port", "geyser"]:
		var S := Sim.new(77, 74, int(Lobby.colony(id).faction), "normal", id)
		S.entities.clear()
		var p := S.players[0]
		var d := Support.info(p)
		var hq := S.starts[0]
		var c := S.path.nearest_free(S.W / 2, S.H / 2, S.W / 2, S.H / 2, 12)
		var x := (c.x + 0.5) * 32.0
		var y := (c.y + 0.5) * 32.0
		Support.update(S)
		ok(not p.sup_on and Support.use(S, 0, x, y) != "", id + ": markazsiz ishladi")
		S.create_building(0, "airfield", hq.x, hq.y)
		p.counts = {airfield = 1}
		Support.update(S)
		ok(not p.sup_on and Support.why(S, 0).contains(DB.def_of(d.from).name), id + ": obyektsiz to'ldi")
		var src := S.create_unit(0, d.from, hq.x * 32, hq.y * 32) if DB.units.has(d.from) else S.create_building(0, d.from, hq.x + 4, hq.y)
		Support.update(S)
		eq(p.sup, 1.0, id + ": shkala")
		# yordamning o'z sharti bajarilmasa, shkala sarflanmaydi
		var short := Support.lacks(S, 0)
		ok((short != "") == (d.id in ["heal", "tunnel", "surge"]), "%s: shart: %s" % [id, short])
		match d.id:
			"heal":
				src.x = x; src.y = y
				S.create_unit(0, "rifle", x + 30, y).hp = 10
			"tunnel":
				src.x = x; src.y = y + 40
				S.create_building(0, "hq", hq.x - 5, hq.y - 5)
				for i in 7: S.create_unit(0, "rifle", (hq.x + i % 3) * 32 + 16, (hq.y + 3 + i / 3) * 32 + 16)
			"surge": p.power = 400
		eq(Support.lacks(S, 0), "", id + ": shart bajarildi")
		var foe := S.create_unit(1, "htank", x, y)
		var own := S.create_unit(0, "ltank", x + 20, y)
		var prey := S.create_unit(1, "ltank", x, y + 300)
		Combat.kill(S, prey, 0, own)
		ok(is_equal_approx(p.sup, 1.0 + DB.units.ltank.cost / 25.0), "%s: jang shkalani surmadi (%f)" % [id, p.sup])
		ok(Support.use(S, 0, x, y) != "" and p.sup > 0, id + ": to'lmasdan ishladi")
		p.sup = d.full
		if d.aim:
			S.vis[0].fill(0)
			ok(Support.use(S, 0, x, y) != "" and p.sup == d.full, id + ": ko'rinmagan joyga ishladi")
			S.vis[0].fill(1)
		var n := S.entities.size()
		var hp := foe.hp
		eq(Support.use(S, 0, x, y), "", id + ": ishlamadi")
		eq(p.sup, 0.0, id + ": shkala bo'shamadi")
		if d.id == "rush":
			ok(is_equal_approx(S.speed_mult(own) / S.speed_mult(foe), d.k), "shiddat: %f" % S.speed_mult(own))
			S.time += d.dur + 1
			ok(is_equal_approx(S.speed_mult(own), S.speed_mult(foe)), "shiddat tugamadi")
		# saqlash: yo'ldagi zarba va shkala tiklanadi
		p.sup = 42.0
		var R := Sim.restore(bytes_to_var(var_to_bytes(S.serialize())))
		ok(R.players[0].sup == 42.0 and R.players[0].perks == p.perks and R.strikes.size() == S.strikes.size(), id + ": saqlash")
		var old := S.serialize()
		for q: Dictionary in old.players: q.erase("perks")
		var O := Sim.restore(bytes_to_var(var_to_bytes(old)))
		ok(O.players[0].perks.is_empty(), id + ": eski saqlashda qoida o'zgardi")
		R.close()
		O.close()
		for i in 60: Combat.update_strikes(S, 0.1)
		match d.id:
			"frost": ok(foe.frozen_t > S.time and own.frozen_t == 0, "ayoz")
			"drop": ok(S.entities.size() == n + Support.DROP and S.entities[-1].kind == "rifle" and S.entities[-1].owner == 0, "desant")
			"cargo": ok(S.entities.size() == n + 1 and S.entities[-1].kind == "ltank" and S.entities[-1].owner == 0, "yuk")
			"tunnel": eq(S.entities.filter(func(e: Ent) -> bool: return e.kind == "rifle" and U.hyp(e.x - x, e.y - y) < 32 * 5).size(), Support.SQUAD, "yer osti yo'li")
			"barrage": ok(foe.hp < hp and own.hp == own.max_hp, "zarba: %f -> %f" % [hp, foe.hp])
		src.dead = true
		Support.update(S)
		ok(not p.sup_on, id + ": obyekt yo'qoldi, yordam to'lyapti")
		S.close()

## Kuchaytirish: faqat Tadqiqot markazi bilan, 2 baravar narxga; bu payt bino ishlamaydi; zavoddan veteran chiqadi
func kuchaytirish() -> void:
	var S := Sim.new(12345, 64)
	S.ai.enabled = false
	var p := S.players[0]
	p.credits = 100000
	var hq: Ent = S.entities.filter(func(e: Ent) -> bool: return e.kind == "hq" and e.owner == 0)[0]
	var put := func(k: String, dx: int, dy: int) -> Ent: return S.create_building(0, k, hq.tx + dx, hq.ty + dy)
	var fac: Ent = put.call("factory", 4, 0)
	var bar: Ent = put.call("barracks", 8, 0)
	var pw: Ent = put.call("power", 4, 5)
	for i in 4: put.call("power", 7 + i * 2, 5)
	var ref: Ent = put.call("refinery", 0, 5)
	var gun: Ent = put.call("cannon", 11, 1)
	Economy.count_and_power(S)
	ok(Economy.plus_why(S, fac) == "Kerak: " + DB.buildings.tech.name and not Economy.start_plus(S, fac), "markazsiz boshlandi")
	var tech: Ent = put.call("tech", 11, 8)
	Economy.count_and_power(S)
	for b: Ent in [hq, put.call("wall", 0, 10), put.call("orbital", 14, 8)]: ok(Economy.plus_why(S, b) != "", "kuchaytirilmasin: " + b.kind)
	var run := func(b: Ent, sec: float) -> void:
		for i in int(sec * 10):
			Economy.count_and_power(S)
			Combat.update_building(S, b, 0.1)
	# puli asta ketadi, bekor qilinsa hammasi qaytadi
	var was := p.credits
	ok(Economy.start_plus(S, fac), "boshlanmadi: " + Economy.plus_why(S, fac))
	run.call(fac, 5)
	ok(fac.plus_p > 0 and absf(was - p.credits - fac.plus_p) < 0.1, "pul hisobi: %f" % fac.plus_p)
	# yagona zavod kuchaytirilayotganda ishlab chiqarmaydi
	Economy.enqueue(S, 0, "scout")
	Economy.production(S, 0, 1)
	ok(p.queues.vehicle.progress == 0 and Economy.spawn(S, 0, "scout") == null, "kuchaytirilayotgan zavod ishladi")
	Economy.cancel_plus(S, fac)
	ok(absf(p.credits - was) < 0.1 and fac.plus_p < 0, "pul qaytmadi")
	ok(Economy.spawn(S, 0, "scout").rank() == 0, "oddiy zavoddan veteran chiqdi")
	var slow := Economy.build_time(S, 0, "ltank")
	# markaz yo'qolsa to'xtab turadi
	Economy.start_plus(S, fac)
	tech.dead = true
	run.call(fac, 5)
	ok(fac.plus_p == 0, "markazsiz davom etdi")
	tech.dead = false
	run.call(fac, 41)
	ok(fac.plus and absf(was - p.credits - DB.buildings.factory.cost * 2) < 1, "narxi 2 baravar emas: %f" % (was - p.credits))
	ok(is_equal_approx(fac.max_hp, DB.buildings.factory.hp * 1.5) and is_equal_approx(fac.hp, fac.max_hp), "HP")
	ok(Economy.build_time(S, 0, "ltank") < slow * 0.7, "tezlik")
	var tank := Economy.spawn(S, 0, "ltank")
	ok(tank.rank() == 1 and tank.kills == 0, "texnika veteran emas")
	tank.kills = 4
	ok(tank.rank() == 2, "elita")
	Economy.start_plus(S, bar)
	run.call(bar, 21)
	var man := Economy.spawn(S, 0, "rifle")
	ok(bar.plus and man.rank() == 1, "robot veteran emas")
	# veteranlik garnizonda ham saqlanadi
	var house := S.create_building(2, "house", hq.tx + 4, hq.ty + 10)
	house.garrison.append({kind = "rifle", owner = 0, hp = 50.0, kills = man.kills, vet = man.vet, cool = 0.0})
	house.owner = 0
	Combat.evacuate(S, house)
	ok(S.entities[-1].kind == "rifle" and S.entities[-1].rank() == 1, "garnizonda veteranlik yo'qoldi")
	# stansiya: o'zi ishlab turadi, keyin uch baravar
	Economy.count_and_power(S)
	var e0 := p.power
	Economy.start_plus(S, pw)
	run.call(pw, 1)
	eq(p.power, e0, "kuchaytirilayotgan stansiya")
	run.call(pw, 21)
	Economy.count_and_power(S)
	eq(p.power, e0 + 200, "stansiya energiyasi")
	# minora: qurol, saqlash
	Economy.start_plus(S, gun)
	run.call(gun, 1)
	ok(gun.target == 0, "kuchaytirilayotgan minora")
	run.call(gun, 21)
	var w: Dictionary = DB.buildings.cannon.weapon
	ok(gun.weapon.dmg == w.dmg * 2 and gun.weapon.range == w.range + 1, "minora quroli")
	Economy.start_plus(S, ref)
	run.call(ref, 3)
	var R := Sim.restore(bytes_to_var(var_to_bytes(S.serialize())))
	var g2 := R.get_ent(gun.id)
	ok(g2.plus and g2.weapon.dmg == w.dmg * 2 and g2.max_hp == gun.max_hp and is_equal_approx(R.get_ent(ref.id).plus_p, ref.plus_p) and R.get_ent(man.id).rank() == 1, "saqlash")
	ok(DB.buildings.cannon.weapon.dmg == w.dmg and w.dmg != gun.weapon.dmg, "umumiy balans o'zgardi")
	R.close()
	# egallansa: chala kuchaytirish bekor, tayyori saqlanadi
	Combat.take(ref, 1)
	Combat.take(gun, 1)
	ok(ref.plus_p < 0 and gun.plus, "egallash")
	# markaz: ikkita yaxshilash birga
	ok(Economy.start_research(S, 0, "mining") and not Economy.start_research(S, 0, "ammo"), "bittadan ortiq yaxshilash")
	Economy.start_plus(S, tech)
	run.call(tech, 1)
	var r0 := p.research_p
	Economy.research(S, 0, 1)
	eq(p.research_p, r0, "kuchaytirilayotgan markaz tadqiq qildi")
	run.call(tech, 31)
	ok(tech.plus and Economy.start_research(S, 0, "ammo") and not Economy.start_research(S, 0, "armor"), "ikkinchi yaxshilash")
	for i in 2000: Economy.research(S, 0, 0.1)
	ok(p.upgrades.has("mining") and p.upgrades.has("ammo") and p.research2 == "", "ikkalasi tugamadi")
	# sotish: kuchaytirish pulining ham yarmi qaytadi
	was = p.credits
	Economy.sell(S, fac)
	ok(absf(p.credits - was - DB.buildings.factory.cost * 1.5) < 101, "sotish: %f" % (p.credits - was))
	S.close()

func eq(got: Variant, want: Variant, what: String) -> void:
	ok(got == want, "%s: %s, kutilgan %s" % [what, got, want])
