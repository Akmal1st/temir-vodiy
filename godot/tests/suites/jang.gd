extends "res://tests/suite.gd"
## Zarar, joy taktikasi, egallash, garnizon, minoralar, havo, superqurol, robotli mashina, buzish

const TESTS := {
	ornashish = KERAK,
	maxsus_amal = KERAK,
	artilleriya_otirishi = KERAK,
	energiya = KERAK,
	relsli_top = KERAK,
	aerodromlar = KERAK,
	kvadrokopter = KERAK,
	kvadrokopter_xavf = KERAK,
	zalp = KERAK,
	samolyot_tamiri = KERAK,
	kema_tamiri = KERAK,
	koprik_kema = KERAK,
	suv_qoidasi = KERAK,
	zarar = KERAK,
	yurib_otish = KERAK,
	egallash = KERAK,
	garnizon = KERAK,
	kopriklar = KERAK,
	superqurol = KERAK,
	aviatsiya = KERAK,
	joy = KERAK,
	krater = KERAK,
	qoya = KERAK,
	pistirma = KERAK,
	minoralar = KERAK,
	robotli_mashina = KERAK,
	mashinaga_chiqish = KERAK,
	koloniya_qurollari = KERAK,
	sekinlashtirish = KERAK,
	buzish = KERAK,
}

## Zarar jadvali: har birlik nishonning zirhiga mos zarar beradi, otish oralig'i va masofasi bo'yicha otadi
func zarar() -> void:
	var a := _arena()
	var S: Sim = a[0]
	var c: Vector2i = a[1]
	for g: Dictionary in [DB.units, DB.buildings]: for k: String in g: for wh: String in DB.c.WARHEAD:
		ok(DB.c.WARHEAD[wh].has(g[k].armor), "zirh jadvali: %s %s" % [wh, k])
	for kind: String in ["rifle", "rocket", "ltank", "htank", "arty"]:
		var u := S.create_unit(0, kind, c.x * 32 + 16, c.y * 32 + 16)
		var w: Dictionary = u.weapon
		var t := S.create_unit(1, "htank", u.x + (w.range - 0.5) * 32, u.y)
		var eye := S.create_unit(0, "scout", t.x - 64, t.y + 80)   # uzoqqa otadigan qurolga nishonni ko'rsatadi
		eye.stance = Ent.CEASE
		t.stance = Ent.CEASE
		t.max_hp = 1e6
		t.hp = 1e6
		t.dir = PI   # yuzi otuvchiga qaragan: yo'nalish koeffitsiyenti 1
		S.compute_visibility()
		S.give(u, {type = "attack", target = t.id})
		_run(S, 12)
		var shots: float = 12.0 / w.rate * w.get("burst", 1) * (2 if w.get("twin", false) else 1) * w.get("volley", 1)
		var want: float = shots * w.dmg * DB.c.WARHEAD[w.warhead].heavy * Combat.PACE * (u.def.aim.mult if u.def.has("aim") else 1.0)   # Nişonçi tank joyida turibdi
		ok(1e6 - t.hp > want * 0.7 and 1e6 - t.hp < want * 1.2, "%s: 12 soniyada %.0f zarar, kutilgani %.0f" % [kind, 1e6 - t.hp, want])
		ok(U.hyp(u.x - c.x * 32 - 16, u.y - c.y * 32 - 16) < 8, kind + ": masofada turib joyidan siljidi")
		for e: Ent in [u, t, eye]: e.dead = true
		S.projectiles.clear()
		_run(S, 0.1)
	S.close()

## Muhandis binoni egallaydi, bino sotiladi
func egallash() -> void:
	var S := _yard()
	var c := _open_field(S)
	var b := S.create_building(1, "power", c.x, c.y - 2)
	S.order_enter(_beside(S, 0, "engineer", b), b)
	_run(S, 6)
	ok(b.owner == 0, "muhandis binoni egallamadi")
	var money := S.players[0].credits
	ok(Economy.sell(S, b) > 0 and S.players[0].credits > money, "sotish")
	ok(b.dead and S.bld[b.ty * S.W + b.tx] == 0 and S.path.passable(b.ty * S.W + b.tx, Pathfinder.LAND), "sotilgan bino o'rni bo'shamadi")
	S.close()

func garnizon() -> void:
	var S := _yard()
	var c := _open_field(S)
	var house: Ent = null
	for e in S.entities: if e.kind == "house" and house == null: house = e
	S.order_enter(_beside(S, 0, "rifle", house), house)
	_run(S, 6)
	ok(house.garrison.size() == 1 and house.owner == 0, "garnizon")
	var foe: Ent = _beside(S, 1, "rifle", house)
	_run(S, 8)
	ok(foe.dead, "garnizon otmadi")
	Combat.evacuate(S, house)
	ok(house.owner == 2 and house.garrison.is_empty() and _count(S, "rifle") > 0, "garnizondan chiqish")
	S.close()

## Ko'prik buziladi, muhandis tiklaydi, radarda ham ko'rinadi
func kopriklar() -> void:
	var S := _yard()
	var br: Ent = null
	for e in S.entities: if e.kind == "bridge" and br == null: br = e
	ok(br != null, "xaritada ko'prik yo'q")
	if br:
		var tiles := br.tiles
		# radar ham ko'prikning buzilgani va tiklanganini ko'rsatadi
		var mini := Minimap.new()
		mini.start(S)
		var at := Vector2i(tiles[0] % S.W, tiles[0] / S.W)
		var whole := mini._im.get_pixelv(at)
		var tank := S.create_unit(0, "ltank", br.x, br.y)
		Combat.kill(S, br, 1, null)
		ok(tank.dead and not S.effects.any(func(f: Dictionary) -> bool: return f.type in ["scorch", "hulk", "toss"]), "suv ustida krater yoki korpus qoldi")
		ok(S.ruins.size() == 1 and S.ruins[0].tiles == tiles, "qoldig'i yo'q")
		mini._paint_spans()
		ok(not mini._im.get_pixelv(at).is_equal_approx(whole), "buzilgan ko'prik radarda butun")
		ok(S.brg[tiles[0]] == 0, "ko'prik buzilmadi")
		var p := S.path.nearest_free(int(br.x / 32), int(br.y / 32), int(br.x / 32), int(br.y / 32), 8)
		S.create_unit(0, "engineer", p.x * 32 + 16, p.y * 32 + 16)
		_run(S, 21)
		ok(S.brg[tiles[0]] == 1, "ko'prik tiklanmadi")
		mini._paint_spans()
		ok(mini._im.get_pixelv(at).is_equal_approx(whole), "tiklangan ko'prik radarda yo'q")
		mini.free()
	S.close()

func superqurol() -> void:
	var S := _yard()
	var sw := S.create_building(0, "orbital", S.starts[0].x - 5, S.starts[0].y - 2)
	S.players[0].low_power = false
	sw.charge = sw.def.superweapon.charge
	var hq: Ent = null
	for e in S.entities: if e.kind == "hq" and e.owner == 1: hq = e
	hq.seen = true   # ko'rilmagan nishonga zarar tegmaydi
	ok(Combat.fire_super(S, sw, hq.x, hq.y), "superqurol uchmadi")
	_run(S, sw.def.superweapon.delay + 1)
	ok(hq.dead or hq.hp < hq.max_hp * 0.6, "superqurol zarari (%d/%d)" % [hq.hp, hq.max_hp])
	S.close()

## Samolyot urib qaytadi, o'q-dori oladi; to'rttasi o'z maydonchasida turadi
func aviatsiya() -> void:
	var S := _yard()
	var c := _open_field(S)
	var af := S.create_building(0, "airfield", c.x, c.y - 2)
	var jet := S.create_unit(0, "jet", af.x, af.y)
	for i in 3: S.create_building(0, "power", S.starts[0].x - 6 + i * 3, S.starts[0].y - 6)
	var tank := S.create_unit(1, "harvester", af.x + 128, af.y)   # aerodrom ko'rish doirasida
	S.compute_visibility()
	jet.home = af.id
	S.order_attack(jet, tank)
	_run(S, 25)
	ok(tank.hp < tank.max_hp, "samolyot urmadi")
	ok(jet.dead or (jet.landed and jet.ammo == int(jet.def.ammo)), "samolyot qaytib o'q-dori olmadi (o'q-dori %d, %s)" % [jet.ammo, jet.order])
	# to'rt samolyot: har biri o'z maydonchasida, bir tomonga qaragan; biri yo'qolsa qolganlari joyidan qo'zg'almaydi
	if not jet.dead: jet.dead = true
	var fleet: Array[Ent] = []
	for i in 4:
		var q := S.create_unit(0, "bomber" if i % 2 else "jet", af.x - 200, af.y - 60)
		q.home = af.id
		fleet.append(q)
	_run(S, 12)
	var spots := {}
	for q in fleet:
		spots[(Vector2(q.x - af.x, q.y - af.y)).round()] = true
		ok(q.landed and absf(U.ang_diff(q.dir, Combat.PARK)) < 0.05, "%s qo'nib, tekis turibdi (%.2f)" % [q.kind, q.dir])
	ok(spots.size() == 4 and spots.keys().all(func(v: Vector2) -> bool: return Combat.SLOTS.slice(0, 4).has(v)), "to'rtta alohida maydoncha: %s" % [spots.keys()])
	var stay := Vector2(fleet[3].x, fleet[3].y)
	fleet[0].dead = true
	_run(S, 2)
	ok(Vector2(fleet[3].x, fleet[3].y) == stay and fleet[3].landed, "qo'shnisi yo'qolsa ham joyida turadi")
	S.close()

## Balandlik, ko'rish, o'rmon, yo'nalishli zirh
func joy() -> void:
	var a := _arena()
	var S: Sim = a[0]
	var c: Vector2i = a[1]
	S.relief = true
	for p in S.players: p.split = false   # ikkala tomonda masofasi bir xil tank
	# maydonning o'ng yarmi tepalik (x >= c.x + 6)
	for y in range(c.y - 3, c.y + 4): for x in range(c.x + 6, c.x + 15): S.height[y * S.W + x] = 1
	S.cover.fill(0)
	var mk := func(o: int, k: String, x: float, y := 0.0) -> Ent:
		var e := S.create_unit(o, k, (c.x + x) * 32 + 16, (c.y + y) * 32 + 16)
		e.hs = "idle"
		e.stance = Ent.HOLD
		return e
	var clear := func() -> void:
		for e in S.entities: if e.is_unit: e.dead = true
		S.step(U.TICK)
	for o in 2:
		# tepadagi tank 5.5 + 1 masofadan otadi, pastdagi otolmaydi
		var hi: Ent = mk.call(o, "htank", 8.0)
		var lo: Ent = mk.call(1 - o, "htank", 1.8)
		S.compute_visibility()
		ok(S.spots(o, lo) and not S.spots(1 - o, hi), "ko'rish: tepa pastni ko'radi, past tepani yo'q (ega %d)" % o)
		_run(S, 6)
		ok(lo.hp < lo.max_hp and hi.hp == hi.max_hp, "tepalik masofasi (ega %d): past %d, tepa %d" % [o, lo.hp, hi.hp])
		ok(S.spots(1 - o, hi), "tepadan otgan fosh bo'lmadi (ega %d)" % o)
		clear.call()
		# havodagi birlik tepani ochadi
		hi = mk.call(o, "htank", 9.0)
		mk.call(1 - o, "heli", 5.0)
		S.compute_visibility()
		ok(S.spots(1 - o, hi), "havodan ko'rish (ega %d)" % o)
		clear.call()
	# zarar koeffitsiyentlari
	var hit := func(t: Ent, from: Ent, wh: String) -> float:
		t.hp = t.max_hp
		Combat.damage(S, t, 10, wh, from)
		return (t.max_hp - t.hp) / (10 * DB.c.WARHEAD[wh][t.armor] * Combat.PACE)
	var t: Ent = mk.call(1, "ltank", 3.0)
	var g: Ent = mk.call(0, "ltank", 5.0)
	var r: Array[float] = []
	for d in [0.0, PI / 2, PI]:
		t.dir = d
		r.append(hit.call(t, g, "shell"))
	ok(is_equal_approx(r[0], 1) and is_equal_approx(r[1], 1.15) and is_equal_approx(r[2], 1.3), "yo'nalish %s" % [r])
	ok(is_equal_approx(hit.call(t, g, "artillery"), 1), "artilleriya yo'nalishga bog'liq bo'lmasin")
	var h: Ent = mk.call(0, "ltank", 8.0)
	t.dir = 0
	ok(is_equal_approx(hit.call(t, h, "shell"), 1.15), "tepadan zarar")
	var man: Ent = mk.call(1, "rifle", 2.0, 2.0)
	ok(is_equal_approx(hit.call(man, g, "bullet"), 1), "himoyasiz piyoda")
	S.cover[S.tile_of(man.x, man.y)] = 1
	ok(is_equal_approx(hit.call(man, g, "bullet"), 0.75) and is_equal_approx(hit.call(man, g, "fire"), 1), "o'rmon himoyasi")
	S.close()

## Har minora 360° otadi va faqat o'z nishoniga
func minoralar() -> void:
	# --- minoralar: 360°, har biri o'z vazifasi bo'yicha
	for k: String in DB.buildings:
		var role := Combat.role(DB.buildings[k])
		if role == "" or k == "vortex": continue
		ok(role == ("air" if k in ["flak", "ironshield"] else "ground"), k + ": vazifasi")
		var a := _arena()
		var S: Sim = a[0]
		var c: Vector2i = a[1]
		var tw := S.create_building(0, k, c.x + 6, c.y)
		for i in 3: S.create_building(0, "power", S.starts[0].x - 5 + i * 2, S.starts[0].y + 3)
		for n in 4:
			var foes: Array[Ent] = []
			for kind: String in ["ltank", "heli"]:
				var at := Vector2(tw.x, tw.y) + Vector2.from_angle(n * TAU / 4 + 0.3) * 32 * 5
				var u := S.create_unit(1, kind, at.x, at.y)
				u.stance = Ent.CEASE
				u.hp = 9000
				u.max_hp = 9000
				foes.append(u)
			S.compute_visibility()
			_run(S, 6)
			ok((foes[0].hp < 9000) == (role == "ground") and (foes[1].hp < 9000) == (role == "air"), "%s, %d-tomon: tank %d, vertolyot %d" % [k, n, foes[0].hp, foes[1].hp])
			for u in foes: u.dead = true
		if k == "cannon": _reload(S, "minora").close()
		S.close()

## Chiqish, tushish, omon qolish, ta'mir, taqsimlash, saqlash
func mashinaga_chiqish() -> void:
	var a := _arena()
	var S: Sim = a[0]
	var c: Vector2i = a[1]
	var v := S.create_unit(0, "scout", c.x * 32 + 16, c.y * 32 + 16)
	var near := S.create_unit(0, "engineer", v.x, v.y - 40)
	var far := S.create_unit(0, "engineer", v.x + 90, v.y)
	for u: Ent in [near, far]: S.order_enter(u, v)
	Combat._enter_or_capture(S, far, 0.03)
	ok(v.kind == "scout" and not far.dead, "uzoqdan chiqib oldi")
	Combat._enter_or_capture(S, near, 0.03)
	ok(v.kind == "scout_engineer" and near.dead, "yonida turgan robot mashinaga chiqmadi")
	S.close()

func robotli_mashina() -> void:
	var a := _arena()
	var S: Sim = a[0]
	var c: Vector2i = a[1]
	var mk := func(o: int, k: String, x: float, y: float) -> Ent: return S.create_unit(o, k, (c.x + x) * 32, (c.y + y) * 32)
	var n := 0
	for kind: String in DB.units:
		var d: Dictionary = DB.units[kind]
		if not d.has("pilot"): continue
		n += 1
		var v: Ent = mk.call(0, "scout", 2, 0)
		var u: Ent = mk.call(0, d.pilot, 0, 0)
		v.hp = v.max_hp / 2
		v.kills = 3
		u.hp = 40
		ok(S.board([u], [v]) == 1, kind + ": buyruq")
		_run(S, 5)
		ok(u.dead and v.kind == kind and v.def == d and is_equal_approx(v.hp, d.hp / 2) and v.kills == 3, "%s: aylanmadi (%s)" % [kind, v.kind])
		ok(v.weapon == d.get("weapon", {}) and v.sight == d.sight and is_equal_approx(v.speed, d.speed), kind + ": xossalar")
		ok(d.cost == DB.units.scout.cost + DB.units[d.pilot].cost, kind + ": narx")
		var u2: Ent = mk.call(0, "rifle", 0, 0)
		ok(not Combat.can_board(u2, v), kind + ": band mashina")
		u2.dead = true
		if n == 1: _reload(S, kind).close()
		if n % 2:
			var out := Combat.unload(S, v)
			ok(out.kind == d.pilot and out.hp == 40 and v.kind == "scout" and is_equal_approx(v.hp, v.max_hp / 2) and v.garrison.is_empty(), kind + ": tushish")
			out.dead = true
			v.dead = true
		else:
			Combat.kill(S, v, 1, null)
			var alive := S.entities.filter(func(e: Ent) -> bool: return e.kind == d.pilot and not e.dead)
			ok(alive.size() == 1 and alive[0].hp == 20, kind + ": robot omon qolmadi")
			for e: Ent in alive: e.dead = true
		_run(S, 0.1)
	ok(n == 7, "%d tur" % n)
	# begona mashina va kvadrokopter mumkin emas; robotlar mashinalarga bittadan taqsimlanadi
	ok(not Combat.can_board(mk.call(0, "rifle", 0, 0), mk.call(1, "scout", 9, 6)) and not Combat.can_board(mk.call(0, "medic", 0, 0), mk.call(0, "scout", 2, 0)), "taqiqlar")
	for e in S.entities: if e.is_unit: e.dead = true
	_run(S, 0.1)
	var bots: Array[Ent] = [mk.call(0, "rifle", 0, 0), mk.call(0, "rocket", 0, 1), mk.call(0, "rifle", 0, 2)]
	var cars: Array[Ent] = [mk.call(0, "scout", 3, 0), mk.call(0, "scout", 3, 2)]
	ok(S.board(bots, cars) == 2, "taqsimlash")
	_run(S, 6)
	ok(cars.all(func(v: Ent) -> bool: return v.def.has("pilot")) and bots.filter(func(u: Ent) -> bool: return not u.dead).size() == 1, "ikki mashina to'lmadi")
	ok(Campaign._trained(S, "scout") == 2 and Campaign._trained(S, "rifle") == 2, "vazifa hisobi: robotli mashina")
	# ta'mirchi texnikani tiklaydi, robotni emas
	var fix: Ent = mk.call(0, "scout_engineer", 5, 1)
	var tank: Ent = mk.call(0, "htank", 6, 1)
	var bot: Ent = mk.call(0, "rifle", 5, 2)
	tank.hp = 100
	bot.hp = 50
	_run(S, 2)
	ok(absf(tank.hp - 128) < 2 and bot.hp == 50, "ta'mirchi: %.0f, %.0f" % [tank.hp, bot.hp])
	ok(fix.weapon.is_empty(), "ta'mirchi qurolsiz")
	S.close()

## Gumbaz, seysmik zarba, chayon belgisi
func koloniya_qurollari() -> void:
	var S := Sim.new(7, 48)
	S.ai.mode = "off"
	var c := Vector2(S.starts[0] + Vector2i(5, 5)) * 32.0
	var tank := S.create_unit(0, "ltank", c.x, c.y)
	S.create_unit(0, "aegis", c.x + 40, c.y)
	Economy.count_and_power(S)
	var hp := tank.hp
	Combat.damage(S, tank, 100, "shell", null, 1, Vector2.INF)
	var with_dome := hp - tank.hp
	hp = tank.hp
	S.domes.clear()
	Combat.damage(S, tank, 100, "shell", null, 1, Vector2.INF)
	ok(absf(with_dome / (hp - tank.hp) - 0.7) < 0.01, "gumbaz: zarar %.2f" % (with_dome / (hp - tank.hp)))
	for e in S.entities.duplicate(): if e.is_unit and e.owner == 0: Combat.kill(S, e, -1, null)   # sinovga aralashmasin
	for k: String in ["seismic", "scorpion"]:
		var u := S.create_unit(1, k, c.x + 110, c.y + 90)
		var t := S.create_unit(0, "htank", c.x, c.y + 90)
		t.stance = Ent.CEASE
		S.compute_visibility()
		u.target = t.id
		u.order = "attack"
		_run(S, 4)
		if k == "seismic": ok(t.slow_t > 0 and is_equal_approx(t.slow_k, 0.45), "seysmik: sekinlashtirish %s" % t.slow_k)
		else: ok(t.mark_t > 0, "chayon: belgi")
		ok(t.hp < t.max_hp, k + ": zarar yo'q")
		for e: Ent in [u, t]: Combat.damage(S, e, 1e6, "super", null, 2, Vector2.INF)
	S.close()

## Sekinlashtirish: ta'sir ostidagi tank bir xil vaqtda kamroq yo'l bosadi
func sekinlashtirish() -> void:
	var a := _arena()
	var S: Sim = a[0]
	var c: Vector2i = a[1]
	var went: Array[float] = []
	for slow in [false, true]:
		var u := S.create_unit(0, "ltank", c.x * 32 + 16, c.y * 32 + 16)
		var x := u.x
		if slow:
			u.slow_t = S.time + 10
			u.slow_k = 0.45
		S.order_move(u, u.x + 320, u.y)
		_run(S, 3)
		went.append(u.x - x)
		u.dead = true
		_run(S, 0.1)
	ok(went[0] > 60 and went[1] > went[0] * 0.4 and went[1] < went[0] * 0.75, "sekinlashgan tank yo'li: %s" % [went])
	S.close()

## Har bir daraxt va neytral bino buziladi
func buzish() -> void:
	var S := Sim.new(11, 64)
	S.ai.enabled = false
	var home := Vector2(S.starts[0])
	# atrofida yo'li bor eng yaqin o'rmon katagi
	var tile := -1
	for i in S.W * S.H:
		if S.terrain[i] != U.Ter.TREE or S.trees_at(i) < 2: continue
		if not MapGen.NB4.any(func(d: Vector2i) -> bool: return S.path.passable(i + d.y * S.W + d.x, Pathfinder.LAND)): continue
		if tile < 0 or home.distance_to(Vector2(i % S.W, i / S.W)) < home.distance_to(Vector2(tile % S.W, tile / S.W)): tile = i
	ok(tile >= 0, "o'rmon topilmadi")
	S.explored.fill(1)
	var n := S.trees_at(tile)
	var at := Vector2(tile % S.W, tile / S.W)
	var tank := func(kind := "ltank") -> Ent:
		var p := S.path.nearest_free(int(at.x), int(at.y), S.starts[0].x, S.starts[0].y, 8)
		return S.create_unit(0, kind, p.x * 32 + 16, p.y * 32 + 16)
	# bitta daraxt: faqat u yiqiladi, katak hali o'rmon
	var u: Ent = tank.call()
	S.give(u, {type = "attack", target = S.tree_id(tile, 0)})
	_run(S, 1)
	ok(u.order == "attack", "daraxtga hujum buyrug'i")
	var hurt := S.get_ent(S.tree_id(tile, 0))
	_run(S, 12)
	ok(not S.tree_up(tile, 0) and hurt.dead and S.trees_left(tile) == n - 1 and S.terrain[tile] == U.Ter.TREE, "bitta daraxt (%d dan %d qoldi)" % [n, S.trees_left(tile)])
	ok(u.order == "idle", "daraxt yiqilgach buyruq tugamadi")
	# yarim yiqilgan holat va shikast saqlanadi
	S.hurt_tree(S.tree_id(tile, 1), 40)
	var S2 := Sim.restore(bytes_to_var(var_to_bytes(S.serialize())))
	ok(S2.trees_left(tile) == n - 1 and S2.get_ent(S2.tree_id(tile, 1)).hp == 60, "saqlashda daraxt HP si")
	S2.close()
	# qolganlari navbat bilan: katak ochiladi, yo'l va qurilish xaritasi to'liq hisobga teng
	for k in range(1, n): S.give(u, {type = "attack", target = S.tree_id(tile, k)}, k > 1)
	_run(S, 25)
	ok(S.trees_left(tile) == 0 and S.terrain[tile] == U.Ter.GRASS and S.path.passable(tile, Pathfinder.LAND), "katak ochilmadi")
	S2 = Sim.restore(bytes_to_var(var_to_bytes(S.serialize())))
	ok(S2.terrain == S.terrain and S2.cover == S.cover, "saqlashda ochilgan katak")
	var lab := S.path.regions(Pathfinder.LAND)
	var full := S2.path.regions(Pathfinder.LAND)
	var pair := {}
	var bad := 0
	for i in S.W * S.H:
		if S.path.passable(i, Pathfinder.LAND) != S2.path.passable(i, Pathfinder.LAND): bad += 1
		elif lab[i]:
			if not pair.has(lab[i]): pair[lab[i]] = full[i]
			elif pair[lab[i]] != full[i]: bad += 1
	ok(bad == 0, "yo'l xaritasida %d farq" % bad)
	S2.close()
	S.order_move(u, at.x * 32 + 16, at.y * 32 + 16)
	_run(S, 6)
	ok(S.tile_of(u.x, u.y) == tile, "ochilgan katakka tank kirmadi")
	# superqurol va artilleriya yaqindagi daraxtlarni yiqitadi, himoya xaritasi yangilanadi
	var count := func(S: Sim) -> int:
		var c := 0
		for i in S.W * S.H: if S.terrain[i] == U.Ter.TREE: c += S.trees_left(i)
		return c
	var was: int = count.call(S)
	S.strikes.append({kind = "orbital", x = at.x * 32, y = at.y * 32 + 90, t = 0.0, delay = 0.1, dmg = 900.0, radius = 4.0, owner = 0, done = false})
	_run(S, 1)
	var after: int = count.call(S)
	ok(after < was, "superqurol o'rmonga tegmadi")
	var cov := S.cover.duplicate()
	S.cover.fill(0)
	S._make_cover()
	ok(cov == S.cover, "o'rmon himoyasi eskirgan")
	# hamma daraxt buziladi
	for i in S.W * S.H: for k in S.trees_at(i): S.hurt_tree(S.tree_id(i, k), 1e6)
	ok(count.call(S) == 0 and not S.terrain.has(U.Ter.TREE), "yiqilmagan daraxt qoldi")
	print("daraxt: jami %d, superqurol %d tasini yiqitdi" % [was, was - after])
	# neytral binolar: buyruq bilan buziladi, o'zicha nishon bo'lmaydi
	for kind: String in ["house", "workshop", "derrick", "watchtower"]:
		var b: Ent = null
		for e in S.entities: if e.kind == kind and e.owner == 2 and b == null: b = e
		if b == null:
			ok(false, "xaritada yo'q: " + kind)
			continue
		b.seen = true
		var p := S.path.nearest_free(b.tx + b.w, b.ty + b.h, b.tx, b.ty, 6)
		var t := S.create_unit(0, "htank", p.x * 32 + 16, p.y * 32 + 16)
		t.def = t.def.duplicate()
		var hp := b.hp
		b.def = b.def.duplicate()
		b.def.erase("hold")   # yonidagi tank uni egallab olmasin
		_run(S, 3)
		ok(b.hp == hp, "neytral bino o'zicha nishon bo'ldi: " + kind)
		S.give(t, {type = "attack", target = b.id})
		_run(S, 6)
		ok(b.hp < hp, "neytral binoga otmadi: " + kind)
		b.hp = minf(b.hp, 20)
		_run(S, 5)
		ok(b.dead and S.get_ent(b.id) == null, "neytral bino buzilmadi: " + kind)
	# bombardimonchi ham
	var hs: Array = S.entities.filter(func(e: Ent) -> bool: return e.owner == 2 and not e.is_unit and e.kind != "bridge")
	if not hs.is_empty():
		var h: Ent = hs[0]
		h.seen = true
		var jet := S.create_unit(0, "bomber", h.x - 100, h.y)
		var hp := h.hp
		S.give(jet, {type = "attack", target = h.id})
		_run(S, 5)
		ok(h.hp < hp, "bombardimonchi neytral binoga")
	S.close()
	# raqib qurishga joy topmasa, o'rmonni tozalaydi
	S = Sim.new(11, 64)
	var hq: Ent = S.ai._find("hq")
	for k in 3: S.create_unit(1, "htank", hq.x + 60 + k * 30, hq.y + 80)
	was = count.call(S)
	ok(S.ai._clear_woods(Vector2(hq.x, hq.y)), "raqib o'rmon tozalashi")
	_run(S, 25)
	ok(count.call(S) < was and S.ai.used.get("wood", 0) > 0, "raqib daraxt kesmadi")
	S.close()

## Piyoda robot buyruq bo'yicha yurib borayotib ham yo'lidagi dushmanga otadi, joyiga yetadi; snayper to'xtamasdan otmaydi
func yurib_otish() -> void:
	for kind: String in ["rifle", "rocket", "sniper"]:
		var a := _arena()
		var S: Sim = a[0]
		var c: Vector2i = a[1]
		var u := S.create_unit(0, kind, c.x * 32 - 80, c.y * 32 + 16)
		var t := S.create_unit(1, "htank", c.x * 32 + 16, c.y * 32 + 80)
		t.stance = Ent.CEASE
		S.compute_visibility()
		var x0 := u.x
		S.give(u, {type = "move", x = u.x + 180, y = u.y})
		_run(S, 3.5)
		ok(u.order == "move", kind + ": hali yo'lda")
		ok((t.hp < t.max_hp) == (kind != "sniper"), kind + ": yurib otish")
		_run(S, 3.5)
		ok(u.dead or u.x > x0 + 120, kind + ": to'xtamay bordi")
		S.close()

## Snayper pistirmasi: yashirinadi, eng yaqin robotni bitta o'q bilan yiqitadi, yana yashirinadi; yaqindan payqaladi, texnikaga otmaydi
func pistirma() -> void:
	var a := _arena()
	var S: Sim = a[0]
	var c: Vector2i = a[1]
	var mk := func(o: int, k: String, x: float, y := 0.0) -> Ent:
		var e := S.create_unit(o, k, (c.x + x) * 32 + 16, (c.y + y) * 32 + 16)
		e.stance = Ent.CEASE if o == 1 else Ent.HUNT
		return e
	var run := func(sec: float) -> void:
		for i in int(sec * 30): S.step(1.0 / 30)
	S.cover.fill(0)
	S.players[1].level = "easy"   # avval qidiruvsiz
	var sn: Ent = mk.call(0, "sniper", 0)
	run.call(2.5)
	ok(sn.cloaked and not S.spots(1, sn), "2 soniyada yashirinmadi")
	var tank: Ent = mk.call(1, "ltank", 5, 1)
	run.call(1.0)
	ok(tank.hp == tank.max_hp and sn.cloaked, "tankka otib o'zini oshkor qildi")
	var dear: Ent = mk.call(1, "guard", 5)   # eng yaqini, zirhlisi ham bitta o'qda
	var second: Ent = mk.call(1, "rifle", 6)
	var cheap: Ent = mk.call(1, "rocket", 7, -1)
	run.call(1.0)
	ok(dear.dead and not cheap.dead and not second.dead, "eng yaqini bitta o'qda yiqilmadi: %s" % [[dear.hp, cheap.hp, second.hp]])
	ok(not sn.cloaked and S.spots(1, sn), "otgach ko'rinmadi")
	run.call(2.0)
	ok(not second.dead and not cheap.dead, "yashirinmay turib yana otdi")
	run.call(2.6)
	ok(second.dead and not cheap.dead, "qayta yashirinib, keyingisini tanlamadi")
	ok(U.hyp(sn.x - c.x * 32 - 16, sn.y - c.y * 32 - 16) < 8, "joyidan siljidi")
	run.call(4.5)
	ok(cheap.dead, "oxirgisi qoldi")
	run.call(4.5)
	var spy: Ent = mk.call(1, "medic", 2)
	S.step(1.0 / 30)
	ok(sn.cloaked and S.spots(1, sn), "2 katakdagi dushman payqamadi")
	spy.x += 64; spy.nx = spy.x
	S.step(1.0 / 30)
	ok(not S.spots(1, sn), "4 katakdan payqaldi")
	# missiyada eski qoida
	S.mission = {id = "x"}
	ok(not Combat.ambusher(S, sn), "missiyada ham pistirma")
	S.mission = {}
	# o'rmonda tezroq yashirinadi
	S.cover.fill(1)
	sn.fired_t = S.time - 3.1
	S.step(1.0 / 30)
	ok(sn.cloaked, "o'rmonda 3 soniyada yashirinmadi")
	S.cover.fill(0)
	run.call(1.0)
	# raqib o'q kelgan tomonni qidiradi
	S.players[1].level = "hard"
	for e: Ent in S.entities.duplicate(): if e.is_unit and e != sn: e.dead = true
	S.entities = S.entities.filter(func(e: Ent) -> bool: return not e.dead)
	S._cells_t = -1
	var hit: Ent = mk.call(1, "guard", 7)
	var pal: Ent = mk.call(1, "ltank", 9)
	pal.stance = Ent.HUNT
	S.compute_visibility()
	run.call(1.0)
	ok(hit.dead and pal.order == "amove" and U.hyp(pal.ox - sn.x, pal.oy - sn.y) < 32 * 4, "raqib qidirmadi: %s" % pal.order)
	S.close()

## Android o'rnashadi: yurmaydi, uzoqroq va tezroq otadi, kam zarar oladi; yurish buyrug'ida turib ketadi
func ornashish() -> void:
	seed(6)
	var S := Sim.new(5, 48)
	S.bot_of(1).enabled = false
	var f := _open_field(S)
	var c := (Vector2(f) + Vector2(0.5, 0.5)) * 32
	S.show_all = true
	var run := func(sec: float) -> void: for i in int(sec * 30): S.step(1.0 / 30)
	var a := S.create_unit(0, "rifle", c.x, c.y)
	var g: Dictionary = a.def.dig
	ok(S.dig_in([a] as Array[Ent]) == 1 and a.dug, "o'rnashmadi")
	run.call(g.time * 0.5)
	ok(a.dig > 0 and a.dig < 1 and a.weapon.range == a.def.weapon.range, "birdan o'rnashdi")
	run.call(g.time)
	ok(a.dig == 1 and a.weapon.range == g.weapon.range, "quroli almashmadi")
	# zarar: o'qdan kam, minomyotdan to'liq
	var b := S.create_unit(0, "rifle", c.x, c.y + 96)
	for wh: String in ["bullet", "artillery"]:
		a.hp = 100; b.hp = 100
		Combat.damage(S, a, 10, wh, null, 1)
		Combat.damage(S, b, 10, wh, null, 1)
		ok(absf((100 - a.hp) / (100 - b.hp) - float(g.armor if wh == "bullet" else g.shell)) < 0.01, "qalqon: " + wh)
	b.dead = true
	a.hp = 100
	# uzoqroq otadi, quvmaydi
	var foe := S.create_unit(1, "guard", c.x + 32 * 5, c.y)
	foe.stance = Ent.CEASE
	var x0 := a.x
	S.compute_visibility()
	run.call(2)
	ok(foe.hp < foe.max_hp and a.x == x0, "o'rnashgan android otmadi yoki siljidi: %s" % [[foe.hp, a.x - x0, a.target, a.dig]])
	foe.x += 32 * 4
	run.call(2)
	ok(a.x == x0 and a.dug, "nishonni quvib ketdi")
	# saqlash
	var S2 := _reload(S, "ornashish")
	var a2 := S2.get_ent(a.id)
	ok(a2.dug and a2.dig == 1 and a2.weapon.range == g.weapon.range, "saqlashda holati yo'qoldi")
	S2.close()
	# yurish buyrug'i: avval turadi, keyin yuradi
	S.give(a, {type = "move", x = c.x - 32 * 4, y = c.y})
	run.call(g.time * 0.5)
	ok(a.x == x0 and not a.dug, "turmasdan yurdi")
	run.call(3)
	ok(a.x < x0 - 32 and a.dig == 0 and a.weapon.range == a.def.weapon.range, "yo'lga chiqmadi")
	S.close()
	# mashinaga chiqqan androidda qalqon qolmaydi, boshqa robot o'rnashmaydi
	ok(not DB.units.scout_rifle.has("dig") and not DB.units.guard.has("dig"), "ortiqcha tur o'rnashadi")

## Energiyasiz minora: batareya tugagach otmaydi, energiya qaytsa darhol otadi; missiyada eski qoida
func energiya() -> void:
	var S := Sim.new(5, 64)
	S.bot_of(1).enabled = false
	S.show_all = true
	for e in S.entities: if e.is_unit: e.dead = true
	var f := _open_field(S)
	var tw: Array[Ent] = []
	for q in ["cannon", "vortex", "railgun", "howitzer"].size(): tw.append(S.create_building(0, ["cannon", "vortex", "railgun", "howitzer"][q], f.x, f.y - 3 + q))
	var sw := S.create_building(0, "orbital", S.starts[0].x - 5, S.starts[0].y - 2)
	sw.charge = sw.def.superweapon.charge
	var p := S.players[0]
	var foe := S.create_unit(1, "htank", (f.x + 3.5) * 32, (f.y + 0.5) * 32)
	foe.stance = Ent.CEASE
	foe.max_hp = 1e6
	foe.hp = 1e6
	S.compute_visibility()
	var hurt := func(sec: float) -> float:
		var h := foe.hp
		_run(S, sec)
		return h - foe.hp
	ok(hurt.call(4) > 0 and p.low_power, "batareyada ham otishi kerak")
	_run(S, 6)
	ok(p.batt == 0 and not Combat.powered(S, tw[0]), "batareya tugamadi: %.1f" % p.batt)
	ok(hurt.call(8) == 0, "energiyasiz minora otdi")
	ok(tw.all(func(b: Ent) -> bool: return b.target == 0), "nishon ushlab turibdi")
	# Pulemyot minorasiga energiya kerak emas: sarflamaydi va o'chmaydi
	var used := p.power_used
	var gun := S.create_building(0, "turret", f.x, f.y + 2)
	ok(hurt.call(4) > 0 and p.batt == 0 and p.power_used == used, "Pulemyot minorasi energiyasiz otmadi")
	S.mission = {id = "sinov"}
	ok(Combat._pace_of(S, gun) == 1 and Combat._pace_of(S, tw[0]) < 1, "missiyada sekin otdi")
	S.mission = {}
	gun.hp = 0
	Combat.kill(S, gun, 1, null)
	ok(not Combat.fire_super(S, sw, foe.x, foe.y) and sw.charge > 0, "energiyasiz superqurol uchdi")
	var S2 := _reload(S, "energiya")
	ok(S2.players[0].batt == 0, "batareya saqlanmadi")
	S2.close()
	S.mission = {id = "sinov"}
	ok(Combat.powered(S, tw[0]), "missiyada eski qoida emas")
	S.mission = {}
	for i in 6: S.create_building(0, "power", S.starts[0].x - 8 + i * 2, S.starts[0].y + 4)
	_run(S, 2)
	ok(not p.low_power and hurt.call(4) > 0, "energiya qaytgach otmadi")
	ok(p.batt > 0 and p.batt < Economy.RESERVE, "batareya birdan to'ldi: %.1f" % p.batt)
	S.close()

## Relsli to'p: aniq qaragachgina otadi, eng ko'p nishon teshadigan yo'nalishni tanlaydi, bino burchagini ham uradi
func relsli_top() -> void:
	var a := _arena()
	var S: Sim = a[0]
	var c: Vector2i = a[1]
	for i in 3: S.create_building(0, "power", S.starts[0].x - 5 + i * 2, S.starts[0].y + 3)
	var tw := S.create_building(0, "railgun", c.x + 6, c.y)
	var mk := func(k: String, dx: float, dy: float, hp := 9000.0) -> Ent:
		var u := S.create_unit(1, k, tw.x + dx * 32, tw.y + dy * 32)
		u.stance = Ent.CEASE
		u.max_hp = hp
		u.hp = hp
		return u
	# yaqinda yolg'iz robot, boshqa tomonda qatorda uch tank
	var lone: Ent = mk.call("rifle", 0, 2.5, 80.0)
	var row: Array[Ent] = []
	for i in 3: row.append(mk.call("htank", 3 + i * 1.6, 0))
	S.compute_visibility()
	var miss := 0.0
	var shots := 0
	var was := 0.0
	for i in 30 * 7:
		S.step(U.TICK)
		if tw.fired_t > was:
			was = tw.fired_t
			shots += 1
			if shots == 1:
				ok(row.all(func(u: Ent) -> bool: return u.hp < 9000) and lone.hp == 80, "qatordagi uch tankni tanlamadi")
				miss = absf(U.ang_diff(tw.tdir, atan2(row[0].y - tw.y, row[0].x - tw.x)))
	ok(shots >= 2 and shots <= 4 and miss < 0.04, "otish: %d marta, burchak farqi %.3f" % [shots, miss])
	for u in row: u.dead = true
	_run(S, 4)
	ok(lone.dead, "yolg'iz robotga otmadi")
	# yonma-yon turgan nishon ham uriladi
	var close: Ent = mk.call("htank", 0.9, 0.3)
	_run(S, 4)
	ok(close.hp < 9000, "yaqin nishonga otmadi")
	ok(Combat._crosses(Vector2.ZERO, Vector2(300, 0), Rect2(100, -60, 64, 64)) and not Combat._crosses(Vector2.ZERO, Vector2(300, 0), Rect2(100, 10, 64, 64)) and not Combat._crosses(Vector2.ZERO, Vector2(80, 0), Rect2(100, -60, 64, 64)), "bino bilan kesishish")
	S.close()

## Kvadrokopter: yaradorni o'zi topadi, bo'lishib oladi, qaytadi, jangchilardan oldinga o'tib ketmaydi
func kvadrokopter_xavf() -> void:
	# hamrohlari yo'q bo'lgan Kvadrokopter dushmanga uchib bormaydi
	var S := _yard()
	var c := _open_field(S)
	var mk := func(o: int, k: String, dx: float) -> Ent: return S.create_unit(o, k, c.x * 32 + 16 + dx * 32, c.y * 32 + 16)
	var pal: Ent = mk.call(0, "rifle", -9)
	pal.stance = Ent.CEASE
	var m: Ent = mk.call(0, "medic", -2)
	var foe: Ent = mk.call(1, "htank", 6)
	foe.stance = Ent.CEASE
	foe.hp = foe.max_hp
	S.order_move(m, foe.x, foe.y, true)
	var near := INF
	for i in 300:
		S.step(U.TICK)
		near = minf(near, U.hyp(m.x - foe.x, m.y - foe.y) / 32)
	ok(near > 4 and not m.dead, "dushmanga %.1f katakkacha uchib bordi" % near)
	# qurollilardan oldinga o'tmaydi
	foe.dead = true
	pal.x = c.x * 32 + 16; m.x = pal.x + 40; m.hp = m.max_hp
	S.order_group([pal, m] as Array[Ent], pal.x - 320, pal.y, true)
	var ahead := 0.0
	for i in 150:
		S.step(U.TICK)
		if i > 60: ahead = maxf(ahead, pal.x - m.x)
	ok(ahead < 40, "robotlardan %d piksel oldinda" % ahead)
	S.close()

func zalp() -> void:
	# Temir qalqon: bir otishda to'rtta raketa, ketma-ket chiqadi
	var S := _yard()
	var c := _open_field(S)
	for i in 3: S.create_building(0, "power", S.starts[0].x - 6 + i * 3, S.starts[0].y - 6)
	var b := S.create_building(0, "ironshield", c.x, c.y)
	var h := S.create_unit(1, "bomber", b.x + 120, b.y)
	h.hp = 5000; h.max_hp = 5000
	S.players[0].low_power = false
	Combat.fire(S, b, h, b.weapon)
	ok(S.projectiles.size() == 4 and S.projectiles.map(func(p: Dictionary) -> float: return p.t).min() < -0.3, "raketalar soni %d" % S.projectiles.size())
	S.close()

func samolyot_tamiri() -> void:
	# qo'ngan samolyot Aerodromda, ustida turgan vertolyot ham pulga ta'mirlanadi
	var S := _yard()
	var c := _open_field(S)
	var af := S.create_building(0, "airfield", c.x, c.y - 2)
	var j := S.create_unit(0, "jet", af.x, af.y)
	j.home = af.id
	var h := S.create_unit(0, "heli", af.x + 40, af.y + 40)
	j.hp = 60; h.hp = 60
	var was := S.players[0].credits
	_run(S, 20)
	ok(j.landed and j.hp == j.max_hp and h.hp == h.max_hp, "ta'mir: samolyot %d/%d, vertolyot %d/%d" % [j.hp, j.max_hp, h.hp, h.max_hp])
	ok(S.players[0].credits != was, "ta'mir puli olinmadi")
	S.close()

func kema_tamiri() -> void:
	# Kema zavodi yonidagi kema ta'mirlanadi, uzoqdagisi yo'q
	var S := _yard()
	var a := Vector2i(-1, -1)
	for y in range(3, S.H - 6): for x in range(3, S.W - 6): if a.x < 0 and S.why_not("shipyard", x, y, 0, false) == "": a = Vector2i(x, y)
	ok(a.x >= 0, "kema zavodiga joy yo'q")
	var y := S.create_building(0, "shipyard", a.x, a.y)
	var p := S.path.nearest_free(int(y.x / 32), int(y.y / 32), int(y.x / 32), int(y.y / 32), 8, Pathfinder.WATER)
	var k := S.create_unit(0, "gunboat", p.x * 32 + 16, p.y * 32 + 16)
	var far := S.create_unit(0, "gunboat", k.x, k.y)
	far.x += 640
	for u: Ent in [k, far]:
		u.stance = Ent.CEASE
		u.hp = 50
	for i in 20: Economy.field_repair(S)
	ok(k.hp == k.max_hp and far.hp == 50, "kema %d/%d, uzoqdagisi %d" % [k.hp, k.max_hp, far.hp])
	S.close()

func koprik_kema() -> void:
	# daryo ustidagi ko'prik: butunligida ustidan yuriladi, ostidan o'tilmaydi; buzilsa kemalar o'tadi
	var S := Sim.new(1, 112, 0, "normal", "", "", true, true, 101)
	S.ai.enabled = false
	var n := 0
	for e in S.entities.duplicate():
		if e.kind != "bridge" or S.terrain[e.tiles[0]] != U.Ter.WATER: continue
		n += 1
		ok(Array(e.tiles).all(func(i: int) -> bool: return S.path.passable(i, Pathfinder.LAND) and not S.path.passable(i, Pathfinder.WATER) and S.path.passable(i, Pathfinder.SUB)), "butun ko'prik")
		Combat.kill(S, e, 1, null)
		ok(Array(e.tiles).all(func(i: int) -> bool: return not S.path.passable(i, Pathfinder.LAND) and S.path.passable(i, Pathfinder.WATER)), "buzilgan ko'prik ostidan kema o'tmaydi")
	ok(n > 0, "daryo ustida ko'prik yo'q")
	S.close()

func suv_qoidasi() -> void:
	# sayoz suvda robot yuradi (sekin, o'rnashmaydi), tank yurmaydi; yirik kema chuqurda qoladi; suvosti kemasi sayozda ko'rinadi
	var S := Sim.new(11, 96, 0, "normal", "", "", true, true, 3)
	S.ai.enabled = false
	for e in S.entities: if e.is_unit: e.dead = true
	var P := S.path
	var wade := -1
	var deep := -1
	for i in S.terrain.size():
		var x := i % S.W
		var y := i / S.W
		if x < 4 or y < 4 or x > S.W - 5 or y > S.H - 5: continue
		if wade < 0 and P.passable(i, Pathfinder.FOOT) and not P.passable(i, Pathfinder.LAND): wade = i
		if deep < 0 and P.passable(i, Pathfinder.DEEP) and P.regions(Pathfinder.DEEP).count(P.regions(Pathfinder.DEEP)[i]) > 60: deep = i
	ok(wade > 0 and deep > 0, "sayoz yoki chuqur suv topilmadi")
	var at := func(i: int) -> Vector2: return Vector2(i % S.W, i / S.W) * 32 + Vector2(16, 16)
	var w: Vector2 = at.call(wade)
	var bank := P.nearest_free(wade % S.W, wade / S.W, wade % S.W, wade / S.W)
	var u := S.create_unit(0, "rifle", bank.x * 32 + 16, bank.y * 32 + 16)
	var tank := S.create_unit(0, "htank", u.x, u.y)
	S.give(u, {type = "move", x = w.x, y = w.y})
	S.give(tank, {type = "move", x = w.x, y = w.y})
	_run(S, 6)
	ok(S.wading(u) and S.speed_mult(u) == Sim.WADE_SLOW, "robot sayoz suvga kirmadi")
	ok(P.passable(S.tile_of(tank.x, tank.y), Pathfinder.LAND), "tank suvga kirdi")
	ok(S.dig_in([u] as Array[Ent]) == 0 and not u.dug, "suvda o'rnashdi")
	# yirik kema sayoz suvga yuborilsa ham chuqurda qoladi, gavdasi qirg'oqqa chiqmaydi
	var d: Vector2 = at.call(deep)
	var ship := S.create_unit(0, "cruiser", d.x, d.y)
	var sub := S.create_unit(0, "sub", d.x, d.y)
	var out := 0
	S.give(ship, {type = "move", x = w.x, y = w.y})
	for k in 300:
		S.step(0.05)
		if S.shoal[S.tile_of(ship.x, ship.y)] > 0: out += 1
	ok(out == 0, "yirik kema sayoz suvda (%d)" % out)
	ok(sub.cloaked, "suvosti kemasi chuqurda ko'rinib turibdi")
	for i in S.terrain.size(): if S.shoal[i] > 0 and P.passable(i, Pathfinder.SUB):
		sub.x = at.call(i).x; sub.y = at.call(i).y
		break
	S.step(0.05)
	ok(not sub.cloaked, "suvosti kemasi sayozda yashirin")
	# bino qo'yilganda qatlamlar to'liq hisob bilan bir xil yangilanadi
	S.create_building(0, "wall", bank.x, bank.y)
	var full := Pathfinder.new(S)
	for m: int in Pathfinder.BUILT:
		var bad := 0
		for i in S.terrain.size(): if P.passable(i, m) != full.passable(i, m): bad += 1
		ok(bad == 0 and P._masks(m) == full._masks(m), "%d-qatlam yangilanmadi" % m)
		for i in S.terrain.size(): if S.wells.has(i) == false and full._pass[m][i] != full._open(i, m): bad += 1
		ok(bad == 0, "%d-qatlam: _open farq qiladi" % m)
	# saqlash: yangi jang qoidasi qoladi, eskisida yo'q
	var data := S.serialize()
	var S2 := Sim.restore(data)
	ok(S2.tide and S2.get_ent(ship.id).way == Pathfinder.DEEP, "saqlashdan keyin qoida yo'qoldi")
	S2.close()
	data.erase("tide")
	var S3 := Sim.restore(data)
	ok(not S3.tide and S3.get_ent(ship.id).way == Pathfinder.WATER, "eski jangda yangi qoida")
	S3.close()
	S.close()

func kvadrokopter() -> void:
	var a := _arena()
	var S: Sim = a[0]
	var c: Vector2i = a[1]
	var mk := func(o: int, k: String, dx: float, dy := 0.0) -> Ent: return S.create_unit(o, k, (c.x + dx) * 32 + 16, (c.y + dy) * 32 + 16)
	var m: Ent = mk.call(0, "medic", 0)
	var post := Vector2(m.x, m.y)
	var g: Ent = mk.call(0, "guard", 6)
	var far: Ent = mk.call(0, "guard", 13)
	g.hp = 200
	far.hp = 100
	_run(S, 13)
	ok(g.hp == g.max_hp, "yaradorga bormadi (%d)" % g.hp)
	ok(far.hp == 100, "juda uzoqqa ketdi")
	_run(S, 6)
	ok(Vector2(m.x, m.y).distance_to(post) < 40, "joyiga qaytmadi")
	# "Joyingda tur": qimirlamaydi
	g.hp = 100
	m.stance = Ent.HOLD
	_run(S, 3)
	ok(g.hp == 100 and Vector2(m.x, m.y).distance_to(post) < 40, "joyida turmadi")
	m.stance = 0
	# aniq yurish buyrug'ida yaradorga chalg'imaydi
	S.give(m, {type = "move", x = post.x, y = post.y + 90})
	_run(S, 1)
	ok(m.order == "move" and absf(m.x - post.x) < 20, "buyruqdan chalg'idi")
	# ikkitasi ikki yaradorga bo'linadi, bitta robotda ta'mir qo'shilmaydi
	for u: Ent in [m, g, far]: u.dead = true
	S.step(U.TICK)
	var two: Array[Ent] = [mk.call(0, "medic", 5), mk.call(0, "medic", 5, 1)]
	var hurt: Array[Ent] = [mk.call(0, "guard", 0), mk.call(0, "guard", 11)]
	for u in hurt: u.hp = 60
	_run(S, 1)
	ok(two[0].otarget != two[1].otarget and two[0].otarget and two[1].otarget, "bitta yaradorga yopirildi")
	hurt[1].dead = true
	for u in two:
		u.x = hurt[0].x + 20
		u.y = hurt[0].y
	hurt[0].hp = 60
	_run(S, 2)
	ok(absf(hurt[0].hp - 84) < 2, "ta'mir qo'shilib ketdi: %.1f" % hurt[0].hp)
	# hujumkor yurish: yonidagi robot jang qilayotganda oldinga o'tib ketmaydi
	for u: Ent in [two[0], two[1], hurt[0]]: u.dead = true
	S.step(U.TICK)
	m = mk.call(0, "medic", 0)
	g = mk.call(0, "guard", 1)
	var foe: Ent = mk.call(1, "guard", 5)
	foe.stance = Ent.CEASE
	foe.max_hp = 9000
	foe.hp = 9000
	S.compute_visibility()
	for u: Ent in [m, g]: S.give(u, {type = "amove", x = post.x + 13 * 32, y = post.y})
	_run(S, 8)
	ok(foe.hp < 9000 and m.x < foe.x - 40 and m.order == "amove", "jangchidan o'tib ketdi (%d)" % (foe.x - m.x))
	foe.dead = true
	_run(S, 14)
	ok(absf(m.x - post.x - 13 * 32) < 60 and m.order == "idle", "jangdan keyin yo'lida davom etmadi")
	S.close()

## Bir nechta Aerodrom: samolyotlar bo'sh joyga taqsimlanadi, to'lasiga yopirilmaydi
func aerodromlar() -> void:
	var S := _yard()
	var c := _open_field(S)
	for i in 5: S.create_building(0, "power", S.starts[0].x - 8 + i * 3, S.starts[0].y - 6)
	var af: Array[Ent] = []
	for i in 2: af.append(S.create_building(0, "airfield", c.x + i * 5 - 2, c.y - 2))
	S.players[0].primary["air"] = af[0].id
	var fleet: Array[Ent] = []
	for i in 6: fleet.append(Economy.spawn(S, 0, "jet"))
	var at := func(b: Ent) -> int: return fleet.filter(func(u: Ent) -> bool: return not u.dead and u.home == b.id).size()
	ok(at.call(af[0]) == 4 and at.call(af[1]) == 2, "taqsimot: %d / %d" % [at.call(af[0]), at.call(af[1])])
	_run(S, 5)
	var spots := {}
	for u in fleet: spots[Vector2(u.x, u.y).round()] = true
	ok(spots.size() == 6 and fleet.all(func(u: Ent) -> bool: return u.landed), "ustma-ust qo'ndi: %d joy" % spots.size())
	# eski saqlash: hammasi bitta Aerodromga yozilgan bo'lsa ham ortiqchasi ko'chadi
	for u in fleet:
		u.home = af[0].id
		u.pad = -1
	_run(S, 14)
	ok(at.call(af[0]) == 4 and at.call(af[1]) == 2, "ortiqchasi ko'chmadi: %d / %d" % [at.call(af[0]), at.call(af[1])])
	# boshqa Aerodrom ustiga yuborilgan samolyot o'sha yerda qoladi
	var u: Ent = fleet.filter(func(q: Ent) -> bool: return q.home == af[0].id)[0]
	S.give(u, {type = "move", x = af[1].x, y = af[1].y})
	_run(S, 10)
	ok(u.home == af[1].id and u.landed, "boshqa Aerodromga ko'chmadi")
	# Aerodrom buzilsa, qolgani sig'adiganini oladi
	af[0].dead = true
	_run(S, 14)
	ok(at.call(af[1]) == 6 and fleet.filter(func(q: Ent) -> bool: return q.pad >= 0 and q.pad < 4).size() == 4, "buzilgandan keyin: %d" % at.call(af[1]))
	S.close()

## Artilleriya o'tirganda uzoqroqqa otadi, yurish buyrug'ida turadi
func artilleriya_otirishi() -> void:
	seed(6)
	var S := Sim.new(5, 64)
	S.bot_of(1).enabled = false
	S.show_all = true
	var f := _open_field(S)
	var c := (Vector2(f) + Vector2(0.5, 0.5)) * 32
	var side := 1.0
	var run := func(sec: float) -> void: for i in int(sec * 30): S.step(1.0 / 30)
	var a := S.create_unit(0, "arty", c.x, c.y)
	a.stance = Ent.HOLD
	var g: Dictionary = a.def.dig
	ok(g.weapon.range > a.def.weapon.range, "o'tirganda masofa oshmaydi")
	var foe := S.create_unit(1, "htank", c.x + side * 32 * (a.def.weapon.range + 1.5), c.y)
	foe.stance = Ent.CEASE
	S.create_unit(0, "scout", foe.x, foe.y + 96).stance = Ent.CEASE   # nishonni ko'rsatib turadi
	S.compute_visibility()
	run.call(5)
	ok(foe.hp == foe.max_hp, "tik turib uzoqqa otdi")
	S.dig_in([a] as Array[Ent])
	run.call(g.time * 0.5)
	ok(a.dig > 0 and a.dig < 1, "birdan o'tirdi")
	run.call(9)
	ok(a.dig == 1 and foe.hp < foe.max_hp, "o'tirib uzoqqa otmadi: %s" % [[a.dig, foe.hp, a.target]])
	var x0 := a.x
	S.give(a, {type = "move", x = c.x + side * 32 * 3, y = c.y})
	run.call(g.time * 0.5)
	ok(a.x == x0 and not a.dug, "turmasdan yurdi")
	run.call(5)
	ok(absf(a.x - x0) > 32 and a.dig == 0 and a.weapon.range == a.def.weapon.range, "yo'lga chiqmadi")
	S.close()

## Krater: superqurol qoldiradi, piyodaga pana, texnikaga to'siq, bino qurilsa yoki vaqti o'tsa yo'qoladi
func krater() -> void:
	seed(4)
	var S := Sim.new(5, 48)
	S.bot_of(1).enabled = false
	var f := _open_field(S)
	S.cover.fill(0)
	var c := (Vector2(f) + Vector2(0.5, 0.5)) * 32
	S.strikes.append({kind = "missile", x = c.x, y = c.y, t = 0.0, delay = 0.1, dmg = 10.0, radius = 3.6, owner = 0, done = false})
	for i in 10: S.step(1.0 / 30)
	ok(S.craters.size() == 1, "krater qolmadi: %d" % S.craters.size())
	S.add_crater(c.x + 10, c.y, 20)
	ok(S.craters.size() == 1 and S.craters[0].r > 60, "ustma-ust tushgani qo'shilmadi")
	var hit := func(kind: String, x: float, wh: String) -> float:
		var u := S.create_unit(1, kind, x, c.y)
		Combat.damage(S, u, 10, wh, null, 0, Vector2(x + 50, c.y))
		var d: float = u.max_hp - u.hp
		u.dead = true
		return d
	var far: float = c.x + S.craters[0].r + 20
	ok(is_equal_approx(hit.call("rifle", c.x, "bullet"), hit.call("rifle", far, "bullet") * Sim.COVER_MULT), "piyodaga pana bo'lmadi")
	ok(is_equal_approx(hit.call("rifle", c.x, "fire"), hit.call("rifle", far, "fire")), "olovdan himoya qildi")
	ok(is_equal_approx(hit.call("ltank", c.x, "bullet"), hit.call("ltank", far, "bullet")), "texnikaga pana bo'ldi")
	var tank := S.create_unit(0, "ltank", c.x, c.y)
	var bot := S.create_unit(0, "rifle", c.x, c.y)
	ok(S.speed_mult(tank) == Sim.CRATER_SLOW and S.speed_mult(bot) == 1.0, "tezlik")
	tank.x = far
	ok(S.speed_mult(tank) == 1.0, "chetda ham sekin")
	tank.dead = true
	bot.dead = true
	var S2 := _reload(S, "krater")
	ok(S2.craters.size() == 1 and S2.in_crater(c.x, c.y), "saqlashda yo'qoldi")
	S2.close()
	# raqib piyodasi yonidagi kraterga kirib oladi
	var u := S.create_unit(1, "rifle", far, c.y)
	var foe := S.create_unit(0, "rifle", c.x - 40, c.y)
	u.target = foe.id
	var ai := S.bot_of(1)
	ai._shelter([u] as Array[Ent])
	ok(u.order == "move" and ai.used.get("crater", 0) == 1, "raqib kraterga kirmadi")
	u.dead = true
	foe.dead = true
	S.step(1.0 / 30)
	S.create_building(0, "power", f.x - 1, f.y - 1)
	ok(S.craters.is_empty(), "bino ostida krater qoldi")
	S.add_crater(c.x + 320, c.y, 40)
	S.time += Sim.CRATER_LIFE + 1
	S.step(1.0 / 30)
	ok(S.craters.is_empty(), "krater vaqtida yo'qolmadi")
	S.close()

## Omonat qoya: jar labidagisi buziladi, pastdagilarni bosadi, tepadagiga tegmaydi, o'rni ochiladi
func qoya() -> void:
	ok(Sim.new(5, 48, 0, "normal", "", "", true, true, 1).loose.is_empty(), "eski generatorda omonat qoya bor")
	var S: Sim = null
	var tile := -1
	for sd in range(11, 17):
		S = Sim.new(sd, 96)
		for i: int in S.loose:
			var j := S.tile_of(S.loose[i].x, S.loose[i].y)
			if S.terrain[j] < 2 and not S.ramp[j] and S.height[j] < S.height[i] and not S.bld[j]: tile = i
		if tile >= 0: break
		S.close()
	ok(tile >= 0, "omonat qoya topilmadi")
	if tile < 0: return
	S.bot_of(1).enabled = false
	var at: Vector2 = S.loose[tile]
	var id := S.tree_id(tile, Sim.ROCK_K)
	var e := S.get_ent(id)
	ok(e != null and e.def.name == "Omonat qoya" and e.hp == Sim.ROCK_HP, "nishon emas")
	Combat.damage(S, e, 40, "bullet", null, 0, at)
	ok(S.get_ent(id).hp == Sim.ROCK_HP - 10, "o'q toshga kuchsiz bo'lsin: %d" % S.get_ent(id).hp)
	var S2 := _reload(S, "qoya")
	ok(S2.get_ent(id).hp == Sim.ROCK_HP - 10, "saqlashda HP")
	S2.close()
	var low := S.create_unit(1, "htank", at.x, at.y)
	var own := S.create_unit(0, "htank", at.x + 6, at.y)
	var top := S.create_unit(1, "htank", (tile % S.W + 0.5) * 32, (tile / S.W + 0.5) * 32)
	for u: Ent in [low, own, top]: u.stance = Ent.CEASE
	S.hurt_wood(top.x, top.y, 40, 1000, 0.0, 0)
	ok(S.fallen.has(tile) and S.get_ent(id) == null and S.terrain[tile] == U.Ter.GRASS and S.path.passable(tile, Pathfinder.LAND), "qulamadi yoki o'rni ochilmadi")
	ok(low.hp == low.max_hp, "tushmasdan urdi")
	for i in 30: S.step(1.0 / 30)
	ok(low.hp < low.max_hp and own.hp < own.max_hp, "ostidagilarga tegmadi")
	ok(top.hp == top.max_hp, "tepadagiga tegdi")
	S2 = _reload(S, "qoya2")
	ok(S2.fallen.has(tile) and S2.terrain[tile] == U.Ter.GRASS and S2.get_ent(id) == null, "saqlashda qayta tiklandi")
	S2.close()
	S.close()
	# raqib: ostidan o'tayotgan guruhga qoyani ag'daradi
	S = Sim.new(S.seed_, 96)
	S.show_all = true
	for e2 in S.entities: if e2.is_unit: e2.dead = true   # ostida o'ziniki tursa, raqib ag'darmaydi
	for q in 2: S.create_unit(0, "ltank", at.x + q * 8, at.y)
	var gun := S.create_unit(1, "htank", at.x, at.y)
	var ai := S.bot_of(1)
	for d in 12:   # qoyaga yetadigan, ammo ostida turmagan joy
		var p := at + Vector2.from_angle(d * TAU / 12) * 90
		if p.distance_to(Vector2(tile % S.W + 0.5, tile / S.W + 0.5) * 32) < gun.weapon.range * 32: gun.x = p.x; gun.y = p.y
	gun.target = S.entities[-2].id
	S.compute_visibility()
	ai.S.vis[1].fill(1)
	ai._rocks([gun] as Array[Ent])
	ok(ai.used.get("rocks", 0) == 1 and gun.target < 0, "raqib qoyani urmadi")
	S.close()

## Bitta `D` tugmasi: tanlovga qarab to'g'ri amalni tanlaydi
func maxsus_amal() -> void:
	var S := Sim.new(7, 74, 0, "normal", "", "", true, true, 13)
	var c := S.starts[0] * 32
	var mk := func(kind: String, k: int) -> Ent: return S.create_unit(0, kind, c.x + 60 + k * 30, c.y + 120)
	var rifle: Ent = mk.call("rifle", 0)
	var rocket: Ent = mk.call("rocket", 1)
	var car: Ent = mk.call("scout", 2)
	var tank: Ent = mk.call("ltank", 3)
	ok(Sim.special([tank]) == "" and Sim.special([]) == "", "tankda maxsus amal yo'q")
	ok(Sim.special([rifle, tank]) == "dig" and Sim.special([mk.call("arty", 4)]) == "dig", "o'rnashish")
	ok(Sim.special([rocket, car]) == "board", "mashinaga chiqish")
	ok(Sim.special([mk.call("mcv", 5), rifle, rocket, car]) == "deploy", "shtab birinchi")
	Combat._board(S, rocket, car)
	rocket.dead = true
	ok(Sim.special([car, tank]) == "unload", "mashinadan tushish")
	ok(Sim.special([car, rifle]) == "dig", "o'rnashtirganda robotlar tushib qolmaydi")
	rifle.dug = true
	ok(Sim.special([rifle, mk.call("scout", 6)]) == "dig", "o'rnashgani mashinaga chiqmaydi, avval turadi")
	S.close()
