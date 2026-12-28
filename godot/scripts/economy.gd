class_name Economy
## Ruda, pul, energiya, ishlab chiqarish navbatlari, qurilish va ta'mir

const T := U.TILE

static func cat_of(kind: String) -> String:
	if DB.buildings.has(kind): return "defense" if DB.buildings[kind].get("defense", false) else "building"
	return DB.units[kind].cat

static func is_struct(cat: String) -> bool:
	return cat == "building" or cat == "defense"

static func cost_of(kind: String) -> int:
	return int(DB.def_of(kind).cost)

## Koloniya chegirmasi bilan
static func price(p: Player, kind: String) -> int:
	return roundi(cost_of(kind) * float(p.perks.get("cost", {}).get(kind, 1.0)))

## Navbatdagi narx: To'liq quvvat paytida arzonroq
static func due(S: Sim, p: Player, kind: String) -> float:
	return price(p, kind) * (float(Support.info(p).price) if Support.active(S, p, "surge") else 1.0)

const RESERVE := 8.0       # minoralar batareyasi (soniya); 20 soniyada qayta to'ladi

## Energiya yetmasa minoralar avval batareyada ishlaydi, tugagach o'chadi (Combat.powered). Energiya qaytsa darhol yonadi
static func reserve(S: Sim, p: Player, dt: float) -> void:
	var was := p.batt
	p.batt = maxf(0, was - dt) if p.low_power else minf(RESERVE, was + dt * RESERVE / 20)
	if p.owner != 0 or not p.low_power or not S.mission.is_empty() or was <= 0: return
	if was < RESERVE and p.batt > 0: return   # faqat boshlanishi va tugashi aytiladi
	if not S.entities.any(func(e: Ent) -> bool: return e.owner == 0 and not e.dead and e.def.get("defense", false) and e.def.power < 0): return
	if p.batt > 0: S.alert("Energiya yetmayapti: %d soniyadan keyin minoralar öçadi" % ceili(p.batt))
	else: S.notify("lost", "Minoralar öçdi! Elektr stansiyasi quring yoki ta'mirlang", "blackout")

static func count_and_power(S: Sim) -> void:
	for p in S.players:
		p.counts = {}
		p.plus = {}
		p.idle = {}
		p.power = 0
		p.power_used = 0
	var prod: Array[float] = []
	prod.resize(S.players.size())
	prod.fill(0.0)
	S.domes.clear()
	for e in S.entities:
		if e.is_unit and e.def.has("dome") and not e.dead: S.domes.append(e)
		if e.is_unit or e.dead: continue
		var p := S.players[e.owner]
		p.counts[e.kind] = p.counts.get(e.kind, 0) + 1
		if e.plus: p.plus[e.kind] = p.plus.get(e.kind, 0) + 1
		elif e.plus_p >= 0: p.idle[e.kind] = p.idle.get(e.kind, 0) + 1
		var pw: float = e.def.power * (DB.plus[e.kind].get("power", 1.0) if e.plus else 1.0)
		# Qurilayotgan bino energiya bermaydi, lekin iste'moli darhol hisobga olinadi
		if pw > 0:
			if e.built >= 1: prod[e.owner] += pw * (p.perks.get("power", 1.0) if e.kind == "power" else 1.0) * (0.5 + 0.5 * e.hp / e.max_hp)
		else: p.power_used -= int(pw)
	for p in S.players:
		if Support.active(S, p, "surge"): p.power_used += int(Support.info(p).need)   # To'liq quvvat ortiqcha energiyani yeydi
		p.power = roundi(prod[p.owner])
		p.low_power = p.power_used > prod[p.owner]

## Bo'sh satr — mumkin, aks holda sababi ("-" — umuman qurilmaydi)
static func blocked(S: Sim, owner: int, kind: String, producing := false) -> String:
	var p := S.players[owner]
	var d := DB.def_of(kind)
	var cat := cat_of(kind)
	if not d.get("buildable", true) and (is_struct(cat) or not producing): return "-"   # eski saqlashda boshlangan birlik tugallanadi
	if d.has("faction") and int(d.faction) != p.faction: return "Boşqa fraksiyaniki"
	if d.has("superweapon") and not S.supers: return "Superqurollar öçirilgan"
	if d.has("superweapon") and p.counts.has(kind): return "Faqat bitta superqurol"
	if d.has("colony") and d.colony != p.colony: return "Boşqa koloniyaniki"
	if kind in p.perks.get("ban", []): return "Koloniyangiz buni qurmaydi"
	var need := missing(p, kind)
	if need != "": return "Kerak: " + DB.buildings[need].name
	if d.get("plane", false) and plane_room(S, owner, producing) <= 0: return "Aerodromda joy yöq"
	return ""

## Shu turga yo'l ochadigan, hali yo'q bino yoki "" (panelda bunday turlar ko'rinmaydi: Sidebar._sync_open)
static func missing(p: Player, kind: String) -> String:
	var prod: String = DB.c.PRODUCER[cat_of(kind)]
	if not p.counts.has(prod): return prod
	for r: String in DB.def_of(kind).req:
		if not has(p, r): return r
	return ""

## Talab bajarilganmi. Eski alohida Radar (saqlashlar va missiyalarda) Aerodrom o'rnini bosadi, faqat unda samolyot joyi yo'q
static func has(p: Player, kind: String) -> bool:
	return p.counts.has(kind) or kind == "airfield" and p.counts.has("radar")

static func plane_room(S: Sim, owner: int, producing := false) -> int:
	var n: int = S.players[owner].counts.get("airfield", 0) * 4
	for e in S.entities:
		if e.plane and e.owner == owner and not e.dead: n -= 1
	if not producing:
		for k: String in S.players[owner].queues.air.list:
			if DB.units[k].get("plane", false): n -= 1
	return n

static func build_time(S: Sim, owner: int, kind: String) -> float:
	var p := S.players[owner]
	var prod: String = DB.c.PRODUCER[cat_of(kind)]
	var n := maxi(1, p.counts.get(prod, 1) - p.idle.get(prod, 0))
	var fast: float = DB.plus[prod].get("fast", 0.0) if p.plus.get(prod, 0) > 0 else 0.0
	var t := price(p, kind) / 75.0 / (1 + 0.4 * (n - 1) + fast) / p.build_mult / (2.0 if Support.active(S, p, "surge") else 1.0)
	return maxf(1.5, t * 2 if p.low_power else t)

const QUEUE := 30   # har bo'limda (piyoda, texnika, havo, dengiz) navbatdagi birliklar

static func enqueue(S: Sim, owner: int, kind: String, count := 1) -> bool:
	if blocked(S, owner, kind) != "": return false
	var cat := cat_of(kind)
	var q: Player.Queue = S.players[owner].queues[cat]
	var added := false
	for k in count:
		if q.list.size() >= (1 if is_struct(cat) else QUEUE): break
		if k > 0 and DB.def_of(kind).get("plane", false) and plane_room(S, owner) <= 0: break
		q.list.append(kind)
		added = true
	return added

static func cancel(S: Sim, owner: int, kind: String) -> bool:
	var q: Player.Queue = S.players[owner].queues[cat_of(kind)]
	var i := q.list.rfind(kind)
	if i < 0: return false
	if i == 0:
		S.players[owner].credits += q.progress
		q.progress = 0
		q.ready = false
	q.list.remove_at(i)
	return true

## Eski saqlash: bo'limi o'zgargan bino (superqurollar endi Mudofaada) o'z navbatiga o'tadi, u band bo'lsa puli qaytadi
static func resort(p: Player) -> void:
	for cat: String in ["building", "defense"]:
		var q: Player.Queue = p.queues[cat]
		if q.list.is_empty() or cat_of(q.list[0]) == cat: continue
		var to: Player.Queue = p.queues[cat_of(q.list[0])]
		if to.list.is_empty():
			to.list.append(q.list[0])
			to.progress = q.progress
			to.ready = q.ready
		else: p.credits += q.progress
		q.list.clear()
		q.progress = 0
		q.ready = false

static func production(S: Sim, owner: int, dt: float) -> void:
	var p := S.players[owner]
	for cat in Player.CATS:
		var q: Player.Queue = p.queues[cat]
		if q.list.is_empty() or q.ready: continue
		var why := blocked(S, owner, q.list[0], true)
		if why != "":
			# Talab binosi yo'qolgan: pul qaytariladi, navbat to'xtab qolmaydi
			if is_struct(cat):
				if owner == 0: S.alert("%s bekor qilindi: %s" % [DB.buildings[q.list[0]].name, why])
				cancel(S, owner, q.list[0])
				continue
			var i := -1
			for k in q.list.size():
				if blocked(S, owner, q.list[k], true) == "":
					i = k
					break
			if i < 0: continue
			if q.progress > 0:
				p.credits += q.progress
				if owner == 0: S.alert("%s navbati vaqtinça töxtatildi: %s" % [DB.units[q.list[0]].name, why])
				q.progress = 0
			q.list.push_front(q.list.pop_at(i))
		var kind := q.list[0]
		var cost := due(S, p, kind)
		if q.progress >= cost - 0.01:
			if is_struct(cat):
				q.progress = cost
				q.ready = true
				if owner == 0: S.notify("ready", DB.buildings[kind].name + " qurilişga tayyor", "ready")
				continue
			# Chiqish joyi yo'q bo'lsa pul ham, birlik ham yo'qolmaydi
			q.retry_t -= dt
			if q.retry_t > 0: continue
			q.retry_t = 0.5
			if spawn(S, owner, kind):
				q.list.remove_at(0)
				q.progress = 0
				q.retry_t = 0
				q.warned = false
			elif owner == 0 and not q.warned:
				q.warned = true
				S.alert(DB.units[kind].name + ": çiqiş joyi yöq")
			continue
		if p.idle.get(DB.c.PRODUCER[cat], 0) >= p.counts.get(DB.c.PRODUCER[cat], 1): continue   # yagona zavodi kuchaytirilyapti
		var spend := minf(minf(cost / build_time(S, owner, kind) * dt, cost - q.progress), p.credits)
		if spend > 0:
			p.credits -= spend
			q.progress += spend

# ---------- Yaxshilashlar (Tadqiqot markazi) ----------
static func has_tech(S: Sim, owner: int) -> bool: return works(S, owner, "tech")

## Shu bino qurib bitkazilganmi (eski alohida radar Aerodrom o'rnini bosadi)
static func works(S: Sim, owner: int, kind: String) -> bool:
	return has(S.players[owner], kind) and S.entities.any(func(e: Ent) -> bool: return (e.kind == kind or kind == "airfield" and e.kind == "radar") and e.owner == owner and e.built >= 1 and not e.dead)

static func research_blocked(S: Sim, owner: int, id: String) -> String:
	var p := S.players[owner]
	if DB.upgrades[id].has("old"): return "-"   # faqat eski saqlashlarda
	if p.upgrades.has(id): return "Ötkazib bölingan"
	if p.research == id or p.research2 == id: return "Ötkazilmoqda"
	if p.research != "" and (p.research2 != "" or p.plus.get("tech", 0) == 0): return "Bir vaqtda faqat %s yaxşilaş" % ("ikkita" if p.research2 != "" else "bitta")
	if p.idle.get("tech", 0) >= p.counts.get("tech", 1): return "Tadqiqot markazi kuçaytirilmoqda"
	if not has_tech(S, owner): return "Kerak: " + DB.buildings.tech.name
	var need: String = DB.upgrades[id].get("need", "")
	return "" if need == "" or has(p, need) else "Kerak: " + DB.buildings[need].name

static func start_research(S: Sim, owner: int, id: String) -> bool:
	if research_blocked(S, owner, id) != "": return false
	var p := S.players[owner]
	if p.research == "":
		p.research = id
		p.research_p = 0.0
	else:
		p.research2 = id
		p.research2_p = 0.0
	return true

static func cancel_research(S: Sim, owner: int, id := "") -> void:
	var p := S.players[owner]
	if id != "" and p.research2 == id:
		p.credits += p.research2_p
		p.research2 = ""
		p.research2_p = 0.0
		return
	p.credits += p.research_p
	p.research = ""
	p.research_p = 0.0

## Pul asta-sekin sarflanadi; markaz yo'qolsa to'xtab turadi, energiya yetmasa ikki baravar sekin
static func research(S: Sim, owner: int, dt: float) -> void:
	var p := S.players[owner]
	if p.research == "" and p.research2 == "" or not has_tech(S, owner) or p.idle.get("tech", 0) >= p.counts.get("tech", 1): return
	if p.research != "":
		p.research_p += _study(S, p, p.research, p.research_p, dt)
		if p.research_p >= DB.upgrades[p.research].cost - 0.01:
			var id := p.research
			p.research = ""
			p.research_p = 0.0
			_learned(S, p, id)
	if p.research2 != "" and p.plus.get("tech", 0) > 0:
		p.research2_p += _study(S, p, p.research2, p.research2_p, dt)
		if p.research2_p >= DB.upgrades[p.research2].cost - 0.01:
			var id := p.research2
			p.research2 = ""
			p.research2_p = 0.0
			_learned(S, p, id)

static func _study(_S: Sim, p: Player, id: String, done: float, dt: float) -> float:
	var d: Dictionary = DB.upgrades[id]
	var spend := minf(minf(d.cost / d.time * dt * (0.5 if p.low_power else 1.0), d.cost - done), p.credits)
	p.credits -= spend
	return spend

static func _learned(S: Sim, p: Player, id: String) -> void:
	var owner := p.owner
	p.upgrades[id] = true
	if id == "engine":
		for e in S.entities: if e.is_unit and e.owner == owner and not e.infantry: e.speed = S.base_speed(e)
	if id == "sat" and owner == 0: S.explored.fill(1)   # qora parda ko'tariladi, dushman esa faqat ko'rinib turgan joyda bilinadi
	if owner == 0: S.notify("ready", DB.upgrades[id].name + ": yaxşilaş tayyor", "upgrade")

# ---------- Binolarni kuchaytirish (docs/bino-kuchaytirish-rejasi.md) ----------
## Sababi yoki "" (mumkin). Faqat Tadqiqot markazi bor paytda; shtab, superqurol, devor va neytral binolar kirmaydi
static func plus_why(S: Sim, b: Ent) -> String:
	if b == null or b.dead or b.is_unit: return "Öz binongiz ustiga bosing"
	if not DB.plus.has(b.kind): return "Bu bino kuçaytirilmaydi"
	if not S.mission.is_empty(): return "Missiyalarda kuçaytiriş yöq"
	if b.plus: return "Bu bino allaqaçon kuçaytirilgan"
	if b.built < 1: return "Bino hali qurilyapti"
	return "" if has_tech(S, b.owner) else "Kerak: " + DB.buildings.tech.name

static func plus_price(S: Sim, b: Ent) -> int:
	return price(S.players[b.owner], b.kind) * 2

static func plus_time(cost: float) -> float: return clampf(cost / 100, 20, 40)

static func start_plus(S: Sim, b: Ent) -> bool:
	if b.plus_p >= 0 or plus_why(S, b) != "": return false
	b.plus_p = 0.0
	b.target = 0
	b.lock = 0
	S.sound("boost", b.x, b.y)
	return true

static func cancel_plus(S: Sim, b: Ent) -> void:
	if b.plus_p < 0: return
	S.players[b.owner].credits += b.plus_p
	b.plus_p = -1.0

## Pul asta sarflanadi, bino bu payt ishlamaydi (elektr stansiyasidan tashqari). Markaz yo'q yoki pul tugasa kutib turadi
static func plus_step(S: Sim, p: Player, b: Ent, dt: float) -> void:
	if not p.counts.has("tech"): return
	var cost := float(plus_price(S, b))
	var spend := minf(minf(cost / plus_time(cost) * dt * (0.5 if p.low_power else 1.0), cost - b.plus_p), p.credits)
	p.credits -= spend
	b.plus_p += spend
	if b.plus_p < cost - 0.01: return
	b.plus_p = -1.0
	b.plus = true
	var k: float = DB.plus[b.kind].hp
	b.max_hp *= k
	b.hp *= k
	arm(b)
	S.fx("pulse", b.x, b.y, 0.6, b.w * T)
	if b.owner == 0: S.notify("ready", b.def.name + " kuçaytirildi", "upgrade")

## Kuchaytirilgan minoraning quroli: zarari ko'p, masofasi uzoqroq
static func arm(b: Ent) -> void:
	var d: Dictionary = DB.plus.get(b.kind, {})
	if not b.plus or not d.has("dmg") or not b.def.has("weapon"): return
	b.weapon = b.def.weapon.duplicate()
	b.weapon.dmg *= d.dmg
	b.weapon.range += d.reach

static func pulse_of(b: Ent) -> Dictionary:
	var pl: Dictionary = b.def.pulse
	if not b.plus: return pl
	pl = pl.duplicate()
	pl.dmg *= DB.plus[b.kind].dmg
	pl.radius += DB.plus[b.kind].reach
	return pl

static func spawn(S: Sim, owner: int, kind: String) -> Ent:
	var d: Dictionary = DB.units[kind]
	var prod: String = DB.c.PRODUCER[d.cat]
	var p := S.players[owner]
	var b := S.get_ent(p.primary.get(d.cat, 0))
	if b == null or b.dead or b.kind != prod or b.owner != owner or b.built < 1 or b.plus_p >= 0:
		b = null
		for e in S.entities:
			if e.kind == prod and e.owner == owner and not e.dead and e.built >= 1 and e.plus_p < 0:
				if b == null or e.plus: b = e
				if b.plus: break   # asosiy bino tanlanmagan bo'lsa, kuchaytirilganidan chiqadi
	if b == null: return null
	var u: Ent
	if d.get("air", false):
		if d.get("plane", false) and not Combat.has_pad(S, b):   # asosiy Aerodrom to'la: bo'sh joylisida yasaladi
			var o := Combat.free_airfield(S, owner, b.x, b.y)
			if o: b = o
		u = S.create_unit(owner, kind, b.x, b.y)
		if u.plane: u.home = b.id
	else:
		var c := S.path.nearest_free(b.tx + b.w / 2, b.ty + b.h, b.tx, b.ty, 10 if Sim.big_ship(d) else 6, S.way_of(d, Pathfinder.WATER) if d.get("naval", false) else Pathfinder.LAND)
		if c.x < 0: return null
		u = S.create_unit(owner, kind, c.x * T + T / 2.0, c.y * T + T / 2.0)
	if b.plus: u.vet = int(DB.plus[b.kind].get("vet", 0))
	p.stats.units_built += 1
	if b.rally != Vector2.INF and kind != "harvester" and not u.plane: S.order_move(u, b.rally.x, b.rally.y)
	if owner == 0:
		S.notify("unit", d.name + " tayyor")
		S.sound("new_" + u.kind)
	return u

# ---------- Qurilish ----------
static func place(S: Sim, owner: int, tx: int, ty: int, cat: String) -> Ent:
	var q: Player.Queue = S.players[owner].queues[cat]
	if not q.ready or q.list.is_empty() or not S.can_place(q.list[0], tx, ty, owner, true): return null
	var kind := q.list[0]
	var b := S.create_building(owner, kind, tx, ty, false)
	if Combat.role(b.def) != "": b.tdir = default_face(S, owner, b.x, b.y)
	q.list.remove_at(0)
	q.ready = false
	q.progress = 0
	S.players[owner].stats.buildings_built += 1
	if kind == "refinery":
		var c := S.path.nearest_free(tx + 1, ty + b.h, tx, ty, 5)
		if c.x >= 0:
			var h := S.create_unit(owner, "harvester", c.x * T + T / 2.0, c.y * T + T / 2.0)
			h.hs = "wait"
			h.htimer = 1.5
	S.sound("build", b.x, b.y)
	return b

const WALL_MAX := 60   # bir chizishda eng ko'pi

## Devor chizig'i: asosiy o'q bo'ylab, keyin burchak (L shakl). box: a va b burchakli to'rtburchak halqa
static func wall_line(a: Vector2i, b: Vector2i, box := false) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var d := b - a
	if box and d.x and d.y:
		out = wall_line(a, b)
		for q in wall_line(b, a): if not out.has(q): out.append(q)
		return out.slice(0, WALL_MAX)
	var s := d.sign()
	if absi(d.x) >= absi(d.y):
		for i in absi(d.x) + 1: out.append(Vector2i(a.x + s.x * i, a.y))
		for i in range(1, absi(d.y) + 1): out.append(Vector2i(b.x, a.y + s.y * i))
	else:
		for i in absi(d.y) + 1: out.append(Vector2i(a.x, a.y + s.y * i))
		for i in range(1, absi(d.x) + 1): out.append(Vector2i(a.x + s.x * i, b.y))
	return out.slice(0, WALL_MAX)

## Devor navbatsiz: chiziqdagi hamma bo'sh kataklar pul yetguncha birdan quriladi. Qurilgan bo'laklar soni
static func place_walls(S: Sim, owner: int, a: Vector2i, b: Vector2i, box := false) -> int:
	var p := S.players[owner]
	if blocked(S, owner, "wall") != "": return 0
	while p.queues.defense.list.has("wall"): cancel(S, owner, "wall")   # eski saqlashda navbatda qolgan devor
	var n := 0
	var cost := price(p, "wall")
	for c in wall_line(a, b, box):
		if p.credits < cost: break
		if not S.can_place("wall", c.x, c.y, owner, true): continue
		p.credits -= cost
		S.create_building(owner, "wall", c.x, c.y, false)
		n += 1
	if n: S.sound("wall", (b.x + 0.5) * T, (b.y + 0.5) * T)
	return n

## Minora qurilganda qaraydigan tomon (faqat ko'rinish va devor joyi uchun; hamma tomonga otadi): shtabdan tashqariga, biroz dushman tomonga
static func default_face(S: Sim, owner: int, x: float, y: float) -> float:
	var p := Vector2(x, y)
	var out := Vector2.ZERO
	for e in S.entities:
		if e.kind == "hq" and e.owner == owner and not e.dead: out = (p - Vector2(e.x, e.y)).normalized()
	var foe := (S.foe_start(owner, p / T) * T - p).normalized()
	var v := out + foe * 0.8
	return (v if v.length() > 0.1 else foe).angle()

## Sotilgan summa yoki -1 (sotib bo'lmaydi)
static func sell(S: Sim, b: Ent) -> int:
	if b.dead or b.is_unit or b.kind == "house" or b.kind == "bridge" or b.def.has("point"): return -1
	var refund := int(b.def.get("sellValue", price(S.players[b.owner], b.kind)) * 0.5 * (b.hp / b.max_hp))
	if b.plus: refund += int(plus_price(S, b) * 0.5 * (b.hp / b.max_hp))
	cancel_plus(S, b)
	var crew := b.built >= 1 and refund >= 200
	if crew: refund -= cost_of("rifle")
	S.players[b.owner].credits += refund
	b.dead = true
	S.mark_bld(b, 0)
	S.fx("exp", b.x, b.y, 0.5, 20)
	if crew:
		var c := S.path.nearest_free(b.tx + b.w / 2, b.ty + b.h, b.tx, b.ty, 4)
		if c.x >= 0: S.create_unit(b.owner, "rifle", c.x * T + T / 2.0, c.y * T + T / 2.0)
	S.sound("sell", b.x, b.y)
	return refund

static func deploy(S: Sim, u: Ent) -> bool:
	if u.kind != "mcv" or u.dead: return false
	var tx := floori(u.x / T) - 1
	var ty := floori(u.y / T) - 1
	if not S.can_place("hq", tx, ty, u.owner, false, u.id): return false
	u.dead = true
	S.create_building(u.owner, "hq", tx, ty, false)
	S.sound("deploy", u.x, u.y)
	return true

# ---------- Zaxira yig'uvchi ----------
const AID_WAIT := 30.0

## Tomon boshi berk holatda: Shtab va Ruda zavodi bor, yig'uvchi yo'q, yangisiga (yoki yangi Ruda zavodiga) pul ham yo'q.
## Birinchi yig'uvchisi ruda yetkazmay halok bo'lgan tomon ham shunga kiradi. Ikkala tomonga teng qoida; kampaniyada yo'q
static func aid_due(S: Sim, p: Player) -> bool:
	if p.aid_used or not S.mission.is_empty() or p.stats.harvested <= 0 and p.stats.units_lost <= 0 or not p.counts.has("hq") or not p.counts.has("refinery"): return false
	var money := p.credits
	for c: String in p.queues: if not p.queues[c].ready: money += p.queues[c].progress
	if money >= cost_of("harvester" if p.counts.has("factory") else "refinery"): return false
	return not S.entities.any(func(e: Ent) -> bool: return e.kind == "harvester" and e.owner == p.owner and not e.dead)

static func miner_aid(S: Sim, p: Player, dt: float) -> void:
	if p.aid_used or floorf(S.time) == floorf(S.time - dt): return   # soniyada bir marta
	p.aid_t = p.aid_t + 1 if aid_due(S, p) else 0.0
	if p.aid_t < AID_WAIT: return
	for h in S.entities:
		if h.kind != "hq" or h.owner != p.owner or h.dead or h.built < 1: continue
		var c := S.path.nearest_free(h.tx + h.w / 2, h.ty + h.h, h.tx, h.ty, 6)
		if c.x < 0: continue
		S.create_unit(p.owner, "harvester", c.x * T + T / 2.0, c.y * T + T / 2.0)
		p.aid_used = true
		if p.owner == 0: S.notify("unit", "Ştab zaxira yiğuvçisini yubordi (bir marta)")
		return

# ---------- Ta'mir va daromad ----------
static func repair(p: Player, b: Ent, dt: float) -> void:
	if b.hp >= b.max_hp:
		b.repairing = false
		return
	var heal := minf(b.max_hp - b.hp, 40 * dt)
	var cost: float = heal / b.max_hp * b.def.cost * 0.3
	if p.credits >= cost:
		p.credits -= cost
		b.hp += heal

static func income(S: Sim, p: Player, b: Ent, dt: float) -> void:
	b.inc_t += dt
	if b.inc_t < b.def.income.every: return
	b.inc_t = 0
	p.credits += b.def.income.amount
	p.stats.harvested += b.def.income.amount
	if b.owner == 0 and not b.def.has("point"): S.sound("cash", b.x, b.y)

## Ustaxona: Temir qo'l yaqindagi o'z texnikasini bepul ta'mirlaydi
static func repair_arm(S: Sim, b: Ent, dt: float) -> void:
	b.arm_t -= dt
	if b.arm_t > 0: return
	b.arm_t = 0.5
	var best: Ent = null
	var bd: float = b.def.repairArm.radius * T * (2.0 if b.plus else 1.0)
	for u in S.entities:
		if not u.is_unit or u.dead or u.owner != b.owner or u.mode != Pathfinder.LAND or u.hp >= u.max_hp: continue
		var d := Combat.dist_to(u, b)
		if d <= bd:
			bd = d
			best = u
	if best == null: return
	best.hp = minf(best.max_hp, best.hp + best.max_hp * b.def.repairArm.rate * (1.0 if b.plus else 0.5))
	b.tdir = atan2(best.y - b.y, best.x - b.x)
	S.fx("spark", best.x, best.y, 0.3, 3, 8)

## Har soniyada: ustaxona (3 katak, 12%, narxning 15%), Aerodrom (qo'ngan samolyot) va Kema zavodi (yonidagi kema): 8%, 15% va zavod yonidagi dala ta'miri (4.5 katak, 4%, 30%)
static func field_repair(S: Sim) -> void:
	for p in S.players:
		var k := p.up("nano", 0.0)
		if k <= 0: continue
		for u in S.entities:
			if u.is_unit and u.owner == p.owner and not u.dead and u.hp < u.max_hp and S.time - u.hit_t > 8: u.hp = minf(u.max_hp, u.hp + u.max_hp * k)
	var shops: Array[Ent] = []
	for e in S.entities:
		if (e.kind == "depot" or e.kind == "factory" or e.kind == "airfield" or e.kind == "shipyard") and not e.dead and e.built >= 1 and e.owner != 2 and e.plus_p < 0: shops.append(e)
	if shops.is_empty(): return
	for u in S.entities:
		if not u.is_unit or u.dead or u.owner == 2 or u.hp >= u.max_hp: continue
		var depot := false
		var shop := false
		var best := false  # kuchaytirilgan ustaxona yoki maydoncha: ikki baravar tez, ustaxonada tekin
		var pad := false   # Aerodromda qo'nib turgan samolyot, ustida kutayotgan vertolyot
		for b in shops:
			if b.owner != u.owner: continue
			var d := U.hyp(u.x - b.x, u.y - b.y)
			var here := false
			if u.naval or b.kind == "shipyard": here = u.naval and b.kind == "shipyard" and d < T * (8.0 if b.plus else 5.5)   # Kema zavodi faqat kemalarni
			elif b.kind == "airfield": here = u.landed and (u.home == b.id or d < T * 3) or (u.is_air() and not u.plane and not u.infantry and u.target == 0 and not u.moving() and d < T * 3.5)
			elif b.kind == "depot":
				if d < T * (4 if u.is_air() else 3) * (2 if b.plus else 1):
					depot = true
					best = best or b.plus
			else: shop = shop or d < T * 4.5
			if here:
				pad = true
				best = best or b.plus
		var p := S.players[u.owner]
		var fast := 2.0 if best else 1.0
		if (depot and _pay_repair(p, u, 0.12 * fast, 0.0 if best else 0.15)) or (pad and not depot and _pay_repair(p, u, 0.08 * fast, 0.15)):
			if randf() < 0.6: S.fx("spark", u.x, u.y, 0.3, 3, maxf(8, u.alt()))
		elif shop and not u.infantry and not u.is_air() and u.target == 0 and not u.moving() and _pay_repair(p, u, 0.04, 0.3):
			if randf() < 0.5: S.fx("spark", u.x, u.y, 0.3, 3, 8)

static func _pay_repair(p: Player, u: Ent, rate: float, price: float) -> bool:
	var heal := minf(u.max_hp - u.hp, u.max_hp * rate)
	var cost: float = heal / u.max_hp * u.def.cost * price
	if p.credits < cost: return false
	p.credits -= cost
	u.hp += heal
	return true

# ---------- Ruda ----------
static func regrow(S: Sim) -> void:
	for w in S.wells:
		for k in 2:
			var x := w % S.W + U.jround((randf() - 0.5) * 5)
			var y := w / S.W + U.jround((randf() - 0.5) * 5)
			if S.gen != 1:   # tomir bo'ylab o'sadi: kon vaqt o'tib kvadratga aylanib qolmasin
				for t in 4:
					if S.vein(w, y * S.W + x) < 2.6: break
					x = w % S.W + U.jround((randf() - 0.5) * 9)
					y = w / S.W + U.jround((randf() - 0.5) * 9)
			if x < 0 or y < 0 or x >= S.W or y >= S.H: continue
			var i := y * S.W + x
			if S.path.passable(i, Pathfinder.LAND): 
				S.ore[i] = mini(450, S.ore[i] + 35)
				S.ore_seen[i] = true

static func _find_ore(S: Sim, cx: int, cy: int, max_r: int, u: Ent) -> int:
	var claimed := {}
	var lab := S.path.regions(Pathfinder.LAND)
	var home := lab[S.tile_of(u.x, u.y)]
	for e in S.entities:
		if e.kind == "harvester" and e.owner == u.owner and e != u and not e.dead and e.ore_tile >= 0: claimed[e.ore_tile] = true
	for r in max_r + 1:
		var best := -1
		var bd := 1e9
		var fallback := -1
		for y in range(maxi(0, cy - r), mini(S.H - 1, cy + r) + 1):
			var stp := 1 if absi(y - cy) == r else maxi(1, 2 * r)
			for x in range(cx - r, cx + r + 1, stp):
				if x < 0 or x >= S.W: continue
				var i := y * S.W + x
				if S.ore[i] <= 0 or lab[i] != home or not S.path.passable(i, Pathfinder.LAND): continue
				if claimed.has(i):
					if fallback < 0: fallback = i
					continue
				var d := U.hyp(x - cx, y - cy)
				if d < bd:
					bd = d
					best = i
		if best >= 0: return best
		if fallback >= 0 and r > 3: return fallback
	return -1

static func _nearest_ref(S: Sim, u: Ent) -> Ent:
	var best: Ent = null
	var bd := 1e9
	for e in S.entities:
		if e.is_unit or e.dead or e.owner != u.owner or e.built < 1 or not (e.kind == "refinery" or e.def.has("dock")): continue
		var d := U.hyp(e.x - u.x, e.y - u.y) + (1e5 if e.plus_p >= 0 else 0.0)   # kuchaytirilayotgani eng oxirida
		if d < bd:
			bd = d
			best = e
	return best

# Qabul joyiga aylanib borish vaqtini shu ikkisi qoplaydi (o'zgartirilsa, ruda daromadini solishtiring)
const DIG := 80.0         # har 0.35 s da qaziladigan ruda
const UNLOAD := 60.0      # har 0.15 s da to'kiladigan ruda
const BACK_IN := 2.0      # maydonchaga to'g'rilanib, orqasi bilan kirib, kuzovini ko'targuncha
const PULL_OUT := 1.0     # kuzovini tushirib, oldinga chiqquncha
const DOCK_WAIT := 1.5   # qabul joyi band yoki to'silgan bo'lsa, zavod yonida shuncha kutib, turgan joyidan to'kadi

## Zavodning qabul joyi: o'ng (+x) yoni; to'silgan bo'lsa old yoni
static func dock_of(S: Sim, r: Ent) -> Vector2:
	for c: Vector2i in [Vector2i(r.tx + r.w, r.ty + 1), Vector2i(r.tx + r.w, r.ty + r.h - 1)]:
		if c.x < S.W and c.y < S.H and S.path.passable(c.y * S.W + c.x, Pathfinder.LAND): return (Vector2(c) + Vector2(0.5, 0.5)) * T
	return Vector2(r.tx + 1.5, r.ty + r.h + 0.5) * T

static func _dock_busy(S: Sim, u: Ent, r: Ent) -> bool:
	for cell in S.near(r.x, r.y, T * 4.0):
		for e: Ent in cell:
			if e != u and e.kind == "harvester" and (e.hs == "unload" or e.hs == "undock") and e.ref_id == r.id and not e.dead: return true
	return false

static func harvester(S: Sim, u: Ent, dt: float) -> void:
	var cap: float = u.def.capacity
	if u.order != "idle":
		if S.move_along(u, dt):
			# qo'lda yurgizilgan yig'uvchi biroz kutib, ishiga qaytadi ("Joyida tur" yoki "To'xta" buni bekor qiladi)
			u.order = "idle"
			u.hs = "idle" if u.stance == Ent.HOLD else "wait"
			u.htimer = 3
		return
	match u.hs:
		"seek":
			var here := S.tile_of(u.x, u.y)
			var c := u.pref_tile if u.pref_tile >= 0 else here
			var i := _find_ore(S, c % S.W, c / S.W, 14, u)
			if i < 0:
				var r := _nearest_ref(S, u)
				if r: i = _find_ore(S, floori(r.x / T), floori(r.y / T), maxi(S.W, S.H), u)
			u.ore_tile = i
			if i < 0:
				u.hs = "wait"
				u.htimer = 4
				return
			S.route(u, (i % S.W) * T + T / 2.0, (i / S.W) * T + T / 2.0)
			u.hs = "goto"
		"goto":
			var arrived := S.move_along(u, dt)
			if u.ore_tile < 0 or S.ore[u.ore_tile] <= 0:
				u.hs = "seek"
				u.pref_tile = u.ore_tile
			elif arrived:
				var here := S.tile_of(u.x, u.y)
				if S.ore[here] > 0:
					u.hs = "mine"
					u.htimer = 0.3
					u.ore_tile = here
				else:
					u.pref_tile = u.ore_tile
					u.hs = "seek"
					u.tries += 1
					if u.tries > 4:
						u.hs = "wait"
						u.htimer = 3
						u.tries = 0
		"mine":
			var i := S.tile_of(u.x, u.y)
			if S.ore[i] <= 0:
				u.pref_tile = i
				u.hs = "return" if u.cargo >= cap * 0.8 else "seek"
				return
			u.htimer -= dt
			if u.htimer <= 0:
				u.htimer = 0.35
				var take := minf(minf(DIG, S.ore[i]), cap - u.cargo)
				S.ore[i] -= int(take)
				u.cargo += take
				if S.is_rich(i): u.bonus += take * Sim.RICH_BONUS
				u.tries = 0
				if randf() < 0.5: for k in 2: randf()   # ilgari shu yerda chang otilardi; tasodifiy sonlar tartibi o'zgarmasin
			if u.cargo >= cap:
				u.pref_tile = i
				u.hs = "return"
				u.ore_tile = -1
		"return":
			var r := S.get_ent(u.ref_id)
			if r == null or r.dead or r.owner != u.owner or r.plus_p >= 0: r = _nearest_ref(S, u)
			if r == null:
				u.hs = "wait"
				u.htimer = 3
				return
			u.ref_id = r.id
			var d := dock_of(S, r)
			S.route(u, d.x, d.y)
			u.htimer = DOCK_WAIT
			u.hs = "toref"
		"toref":
			var r := S.get_ent(u.ref_id)
			if r == null or r.dead or r.owner != u.owner:   # buzilgan yoki egallab olingan
				u.hs = "return"
				u.ref_id = 0
				return
			var near := Combat.dist_to(u, r) < T * 0.9
			var d := dock_of(S, r)
			var here := near and U.hyp(u.x - d.x, u.y - d.y) < T
			var arrived := false if here else S.move_along(u, dt)   # joyida turib navbatini kutadi
			if near: u.htimer -= dt
			if near and (u.htimer <= 0 or here and not _dock_busy(S, u, r)):
				u.hs = "unload"
				u.htimer = BACK_IN
				u.clear_path()
			elif arrived and not near:
				u.tries += 1
				u.hs = "wait" if u.tries > 5 else "return"
				u.htimer = 2
		"unload":
			var r := S.get_ent(u.ref_id)
			if r == null or r.dead or r.owner != u.owner:   # buzilgan yoki egallab olingan
				u.hs = "return"
				return
			u.dir = U.turn(u.dir, 0.0 if u.x > r.x + r.w * T / 2.0 else -PI / 2, dt * 3)   # qabul joyida oldi tashqariga
			if r.plus_p >= 0: return   # zavod kuchaytirilyapti: kutib turadi
			u.htimer -= dt
			if u.htimer <= 0:
				u.htimer = 0.15
				var amt := minf(UNLOAD * (2.0 if r.plus else 1.0), u.cargo)
				var extra := u.bonus * amt / u.cargo if u.cargo > 0 else 0.0
				u.bonus -= extra
				u.cargo -= amt
				var p := S.players[u.owner]
				var gain: float = (amt + extra) * p.income_mult * float(p.perks.get("ore", 1.0)) * r.def.get("dock", 1.0) * p.up("mining") * (DB.plus[r.kind].get("ore", 1.0) if r.plus else 1.0)
				p.credits += gain
				p.stats.harvested += gain
				if u.owner == 0: S.sound("unload", u.x, u.y)
			if u.cargo <= 0:
				if u.owner == 0: S.sound("cash", u.x, u.y)
				u.cargo = 0
				u.hs = "undock"
				u.htimer = PULL_OUT
				u.tries = 0
		"undock":
			u.htimer -= dt
			if u.htimer <= 0: u.hs = "seek"
		"wait":
			u.htimer -= dt
			if u.htimer <= 0: u.hs = "return" if u.cargo >= cap * 0.5 else "seek"
		_:
			if u.moving(): S.move_along(u, dt)
