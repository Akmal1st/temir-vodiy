class_name Support
## Koloniya yordami: tekin, lekin faqat tirik maxsus obyekt va Aerodrom bilan ishlaydi.
## Shkala (Player.sup) vaqt bilan to'ladi, dushman obyekti yo'q qilinsa — tezroq. Ma'lumoti balance.json PERKS da
## (jang boshida Player.perks ga olinadi; kampaniya va eski saqlashlarda bo'sh, ya'ni hech narsa o'zgarmaydi).

const T := U.TILE
const DROP := 5            # desantdagi robotlar soni
const SQUAD := 5           # yer osti yo'lidan chiqadigan robotlar
const GUNS := 4            # zarbada qatnashadigan bunkerlar (har biri 2 tadan snaryad)

static func info(p: Player) -> Dictionary:
	return p.perks.get("support", {})

static func objects(S: Sim, owner: int) -> Array[Ent]:
	var out: Array[Ent] = []
	var kind: String = info(S.players[owner]).get("from", "")
	for e in S.entities: if e.kind == kind and e.owner == owner and not e.dead and (e.is_unit or e.built >= 1): out.append(e)
	return out

## Bo'sh satr — shkala to'lyapti yoki tayyor
static func why(S: Sim, owner: int) -> String:
	if not Economy.works(S, owner, "airfield"): return "Kerak: " + DB.buildings.airfield.name
	return "" if not objects(S, owner).is_empty() else "Kerak: " + DB.def_of(info(S.players[owner]).from).name

static func ready(p: Player) -> bool:
	return p.sup_on and p.sup >= info(p).full

## Soniyada bir marta
static func update(S: Sim) -> void:
	for p in S.players:
		if p.perks.is_empty() or p.lost: continue
		p.sup_on = why(S, p.owner) == ""
		if p.sup_on: _add(S, p, 1.0)

static func _add(S: Sim, p: Player, v: float) -> void:
	var full: float = info(p).full
	if p.sup >= full: return
	p.sup = minf(full, p.sup + v)
	if p.sup >= full and p.owner == 0: S.notify("ready", info(p).name + " tayyor!", "armed")

## Yo'q qilingan dushman obyektining narxi shkalani suradi: $25 — bir soniya
static func on_kill(S: Sim, killer: int, e: Ent) -> void:
	var p := S.players[killer]
	if p.sup_on and e.owner != 2 and S.is_enemy(e.owner, killer): _add(S, p, float(e.def.get("cost", 0)) / 25.0)

## Joy hozir ko'rinib turishi kerak: yordamni maxsus obyekt yoki qo'shin yo'naltiradi
static func bad_spot(S: Sim, owner: int, x: float, y: float) -> String:
	if x < 0 or y < 0 or x >= S.W * T or y >= S.H * T: return "Xarita taşqarisi"
	var i := S.tile_of(x, y)
	if not S.vis[owner][i]: return "Bu joy hozir körinmayapti"
	if info(S.players[owner]).id == "drop" and not S.path.passable(i, Pathfinder.LAND): return "Bu yerga tuşib bölmaydi"
	if info(S.players[owner]).id == "tunnel":
		if not S.path.passable(i, Pathfinder.LAND): return "Bu yerdan çiqib bölmaydi"
		if not objects(S, owner).any(func(e: Ent) -> bool: return U.hyp(e.x - x, e.y - y) <= info(S.players[owner]).radius * T): return "Çayon-robotdan 3 katak içida bölsin"
	return ""

## Yordam turining o'z sharti: bo'lmasa shkala bekorga sarflanmaydi
static func lacks(S: Sim, owner: int) -> String:
	var p := S.players[owner]
	match str(info(p).id):
		"heal": if wounded(S, owner).is_empty(): return "Kvadrokopter yonida yaralangan robot yöq"
		"tunnel": if squad(S, owner).is_empty(): return "Bazada böş turgan robot yöq"
		"barrage": if not Combat.powered(S, objects(S, owner)[0]): return "Energiya yetmayapti: bunkerlar öçiq"
		"cargo": if dock(S, objects(S, owner)[-1]).x < 0: return "Qal'a yonida quruqlik yöq"
		"surge": if p.power - p.power_used < info(p).need: return "Ortiqça %d energiya kerak" % info(p).need
	return ""

## Vaqtinchalik yordam (Shiddat, Quvvat pardasi, To'liq quvvat) hozir ishlayaptimi
static func active(S: Sim, p: Player, id: String) -> bool:
	return p.rush_t > S.time and info(p).get("id", "") == id

static func wounded(S: Sim, owner: int) -> Array[Ent]:
	var out: Array[Ent] = []
	var src := objects(S, owner)
	var r: float = info(S.players[owner]).radius * T
	for e in S.entities:
		if e.owner != owner or e.dead or not e.infantry or e.hp >= e.max_hp: continue
		if src.any(func(m: Ent) -> bool: return U.hyp(m.x - e.x, m.y - e.y) <= r): out.append(e)
	return out

## Shtab atrofida bo'sh turgan qurolli robotlar
static func squad(S: Sim, owner: int) -> Array[Ent]:
	var out: Array[Ent] = []
	var hq: Ent = null
	for e in S.entities: if e.kind == "hq" and e.owner == owner and not e.dead: hq = e; break
	if hq == null: return out
	for e in S.entities:
		if out.size() < SQUAD and e.owner == owner and not e.dead and e.infantry and not e.is_air() and not e.weapon.is_empty() and e.kind != "scorpion" and e.order == "idle" and U.hyp(e.x - hq.x, e.y - hq.y) < T * 14: out.append(e)
	return out

## Qal'a yonidagi quruqlik (Shtabdan yetib borsa bo'ladigan)
static func dock(S: Sim, fort: Ent) -> Vector2i:
	var hq := S.starts[0 if fort.owner == 0 else S.sides.find(fort.owner)]
	for e in S.entities: if e.kind == "hq" and e.owner == fort.owner and not e.dead: hq = Vector2i(int(e.x / T), int(e.y / T)); break
	var from := S.path.nearest_free(hq.x, hq.y, hq.x, hq.y, 6)
	return S.path.nearest_free(int(fort.x / T), int(fort.y / T), from.x, from.y, 12)

## Bo'sh satr — ishga tushdi, aks holda sababi
static func use(S: Sim, owner: int, x := 0.0, y := 0.0) -> String:
	var p := S.players[owner]
	if p.perks.is_empty(): return "-"
	var d := info(p)
	var no := why(S, owner)
	if no == "" and p.sup < d.full: no = "Hali tayyor emas"
	if no == "": no = lacks(S, owner)
	if no == "" and d.aim: no = bad_spot(S, owner, x, y)
	if no != "": return no
	p.sup = 0.0
	match d.id:
		"frost":
			S.strikes.append({kind = "frost", x = x, y = y, t = 0.0, delay = 1.0, dmg = 0.0, radius = d.radius, owner = owner, done = false, dur = d.dur})
			S.sound("frost", x, y)
		"drop":
			S.strikes.append({kind = "drop", x = x, y = y, t = 0.0, delay = 2.5, dmg = 0.0, radius = 1.5, owner = owner, done = false})
			S.sound("drop", x, y)
		"barrage":
			var n := 0
			for b: Ent in objects(S, owner).slice(0, GUNS):
				b.tdir = atan2(y - b.y, x - b.x)
				S.sound("shot_howitzer", b.x, b.y)
				for k in 2:
					var a := randf() * TAU
					var r: float = randf() * T * 1.6 if n else 0.0
					S.strikes.append({kind = "shell", x = x + cos(a) * r, y = y + sin(a) * r, t = 0.0, delay = 1.4 + n * 0.3, dmg = d.dmg, radius = 1.6, owner = owner, done = false})
					n += 1
		"rush":
			p.rush_t = S.time + d.dur
			for e in S.entities:
				if e.owner == owner and not e.dead and rushes(e): S.fx("pulse", e.x, e.y, 0.5, e.radius * 1.6)
			var b := objects(S, owner)[0]
			S.sound("rush", b.x, b.y)
		"tremor":
			S.strikes.append({kind = "tremor", x = x, y = y, t = 0.0, delay = 1.6, dmg = d.dmg, radius = d.radius, owner = owner, done = false})
			S.sound("tremor", x, y)
		"heal":
			for e in wounded(S, owner):
				e.hp = minf(e.max_hp, e.hp + e.max_hp * d.k)
				for i in 3: S.fx("heal", e.x + (i - 1) * 7, e.y - (i - 1) * 7, 0.9, 0, 10, -0.15 * i)
			for m in objects(S, owner): S.fx("pulse", m.x, m.y, 0.8, d.radius * T)
			S.sound("heal", objects(S, owner)[0].x, objects(S, owner)[0].y)
		"tunnel":
			S.strikes.append({kind = "tunnel", x = x, y = y, t = 0.0, delay = 2.0, dmg = 0.0, radius = 1.2, owner = owner, done = false, ids = squad(S, owner).map(func(e: Ent) -> int: return e.id)})
			S.sound("tunnel", x, y)
		"veil":
			p.rush_t = S.time + d.dur
			for g in objects(S, owner): S.fx("pulse", g.x, g.y, 0.8, g.def.dome.radius * T)
			S.sound("veil", objects(S, owner)[0].x, objects(S, owner)[0].y)
		"cargo":
			var fort: Ent = objects(S, owner)[-1]
			var c := dock(S, fort)
			S.strikes.append({kind = "cargo", x = (c.x + 0.5) * T, y = (c.y + 0.5) * T, t = 0.0, delay = 2.5, dmg = 0.0, radius = 1.0, owner = owner, done = false, fx = fort.x, fy = fort.y})
			S.sound("cargo", fort.x, fort.y)
		"surge":
			p.rush_t = S.time + d.dur
			for e in S.entities: if e.owner == owner and not e.dead and not e.is_unit and (e.kind == d.from or DB.c.PRODUCER.values().has(e.kind)): S.fx("pulse", e.x, e.y, 0.9, e.radius * 1.4)
			S.sound("surge", objects(S, owner)[0].x, objects(S, owner)[0].y)
	if owner != 0 and (d.aim or S.is_enemy(owner, 0)):
		var text := "%s: %s!" % ["Duşman" if S.is_enemy(owner, 0) else "Ittifoqçi", d.name]
		if d.aim: S.alert(text, x, y)
		else: S.alert(text)
	return ""

## Jangovar yer texnikasi (yig'uvchi va Ko'chma shtabdan tashqari): tezlik afzalligi va cheklovi shunga tegishli
static func rushes(e: Ent) -> bool:
	return e.is_unit and e.mode == Pathfinder.LAND and not e.infantry and not e.weapon.is_empty()

## Muzlatish, desant, silkinish, yer osti yo'li va yuk (snaryad — oddiy zarba, Combat.update_strikes)
static func land(S: Sim, k: Dictionary) -> void:
	if k.kind == "frost":
		var r: float = k.radius * T
		S.fx("shock", k.x, k.y, 0.8, r)
		for e in S.entities:
			if not e.is_unit or e.dead or e.is_air() or not S.is_enemy(e.owner, k.owner) or U.hyp(e.x - k.x, e.y - k.y) > r: continue
			e.frozen_t = maxf(e.frozen_t, S.time + k.dur)
			S.fx("bubble", e.x, e.y, k.dur, e.radius + 4)
		return
	if k.kind == "tremor":
		var r: float = k.radius * T
		S.fx("shock", k.x, k.y, 1.0, r)
		S.fx("crack", k.x, k.y, 12, r)
		for i in 10: S.fx("dust", k.x + cos(i * 2.4) * r * 0.25 * (i % 4), k.y + sin(i * 2.4) * r * 0.25 * (i % 4), 1.4, 0, 0, -0.05 * i)
		for e: Ent in S.entities.duplicate():
			if e.is_unit or e.dead or e.owner == 2 or not S.is_enemy(e.owner, k.owner) or Combat._blast_dist(k.x, k.y, e) > r: continue
			Combat.damage(S, e, k.dmg, "super", null, k.owner, Vector2(k.x, k.y))
			S.fx("dust", e.x, e.y, 1.2)
		S.hurt_rocks(k.x, k.y, r, 1000, 0.0, k.owner)   # yer silkinsa, labdagi qoyalar qulaydi
		S.shake = 9
		return
	var tx := int(k.x / T)
	var ty := int(k.y / T)
	if k.kind == "tunnel":
		var bot := S.bot_of(k.owner)
		var n := 0
		for id: int in k.ids:
			var u := S.get_ent(id)
			if u == null or u.dead or u.owner != k.owner: continue
			var c := S.path.nearest_free(tx + n % 3 - 1, ty + n / 3, tx, ty, 4)
			if c.x < 0: continue
			S.fx("dust", u.x, u.y, 0.9)
			S.order_stop(u)
			u.x = (c.x + 0.5) * T; u.y = (c.y + 0.5) * T
			u.lx = u.x; u.ly = u.y; u.nx = u.x; u.ny = u.y; u.gx = u.x; u.gy = u.y
			for i in 3: S.fx("dust", u.x + (i - 1) * 6, u.y, 1.0, 0, 0, -0.1 * i)
			if bot: bot.dropped(u, k.x, k.y)
			n += 1
		S.sound("leave", k.x, k.y)
		return
	if k.kind == "cargo":
		var c := S.path.nearest_free(tx, ty, tx, ty, 5)
		if c.x < 0: return
		var u := S.create_unit(k.owner, "ltank", (c.x + 0.5) * T, (c.y + 0.5) * T)
		S.fx("dust", u.x, u.y, 0.9)
		S.sound("leave", u.x, u.y)
		return
	for i in DROP:
		var u := S.create_unit(k.owner, "rifle", (tx + (0.5 if i == 4 else 0.3 + 0.4 * (i % 2))) * T, (ty + (0.5 if i == 4 else 0.3 + 0.4 * (i / 2))) * T)
		u.dir = i * TAU / DROP
		S.fx("smoke", u.x, u.y, 0.8, 6)
		var bot := S.bot_of(k.owner)
		if bot: bot.dropped(u, k.x, k.y)
	S.sound("leave", k.x, k.y)
