class_name Sim
extends RefCounted
## O'yin holati, harakat va asosiy qadam. Renderdan mustaqil.
## Jang: combat.gd, iqtisod va qurilish: economy.gd, raqib: ai.gd.

const T := U.TILE

var theme := "kun"   # kun vaqti yoki fasl (Look): faqat ko'rinish
var seed_: int
var size: int
var faction: int
var difficulty: String
var relief := true
var gen := 3              # xarita generatori: 1 — birinchisi, etalonli (kampaniya, eski saqlashlar), 2 va 3 — MapGen2 (3: kichik xaritada ko'proq tepalik), 4 — cho'l, 5 — qish, 7 — marjon orollar (MapGen4), 6 — yarim orol (faqat eski saqlashlar; MapGen3, chap-o'ng simmetrik); 23 — tizmali vodiy (sinovda)
var mission := {}                       # {id, done, failed}: kampaniya; bo'sh — tezkor jang
var players: Array[Player] = []
var ai: AI
var bots: Array[AI] = []   # 3-egadan boshlab qo'shimcha kompyuter o'yinchilar
var lobby: Array = []      # tezkor jang ishtirokchilari: {faction, colony, difficulty, team, color, pos}; bo'sh — odatdagi ikki tomon
var sides: Array[int] = [0, 1]   # o'ynayotgan egalar (2 — neytral)
var team := PackedInt32Array([0, 1, -1])   # ega -> jamoa
var slots := 2             # xaritadagi baza joylari soni
var domes: Array[Ent] = [] # Gumbaz mashinalari (har qadamda yangilanadi)
var rival: AI = null       # sinov: o'yinchi o'rnida o'ynaydigan ikkinchi AI
var projectiles: Array[Dictionary] = []
var craters: Array = []                 # katta portlash chuqurlari {x, y, r, t}: t — yo'qoladigan vaqti; eskisi oldinda
var effects: Array[Dictionary] = []     # {type, x, y, z, t, dur, r, ...}: faqat ko'rinish uchun
var tide := false                      # suv qoidasi: sayoz va chuqur suv (kampaniya, `gen` 1 va eski saqlashlarda yo'q)
var shoal := PackedByteArray()           # sayoz suv: SHOAL — qirg'oq yonidagi katak, WADE — robot kecha oladigani; xaritadan hisoblanadi
var supers := true                      # superqurollar yoqilgan (Tezkor jang sahifasida tanlanadi)
var strikes: Array[Dictionary] = []     # superqurol zarbalari
var ruins: Array[Dictionary] = []       # buzilgan ko'priklar
var events: Array[Dictionary] = []      # {type, text, x, y}: interfeys o'qib tozalaydi
var sounds: Array[Array] = []           # [nom, x, y]: ovoz qismi uchun
var explored := PackedByteArray()
var vis: Array[PackedByteArray] = []     # ega -> u (va ittifoqchilari) ko'rayotgan kataklar
var _vis_n := 0
var ice := PackedByteArray()             # muz kataklari (qishki xarita): yurish mumkin, qurib bo'lmaydi; xaritadan qayta yasaladi
var cover := PackedByteArray()           # o'rmon yonidagi kataklar: piyodaga himoya
var vis_ver := 0
var over := ""                          # "win" / "loss"
var shake := 0.0
var last_alert := -99.0
var _rep_t := 0.0
var _vis_t := 0.0
var _well_t := 0.0
var _win_t := 1.0
var W: int
var H: int
var terrain: PackedByteArray
var ore: PackedInt32Array
var height: PackedInt32Array
var ramp: PackedByteArray
var wells: PackedInt32Array
var starts: Array[Vector2i]
var rect: Rect2
var bridge_spots: Array[PackedInt32Array]
var bld := PackedInt32Array()
var brg := PackedByteArray()
var bld_ver := 0
var entities: Array[Ent] = []
var by_id := {}
var next_id := 1
var time := 0.0
var path: Pathfinder

func _init(p_seed: int, p_size: int, p_faction := 0, p_difficulty := "normal", colony := "", ai_colony := "", place := true, p_relief := true, p_gen := 3, p_lobby: Array = []) -> void:
	seed_ = p_seed
	size = p_size
	faction = p_faction
	difficulty = p_difficulty
	lobby = p_lobby
	DB.set_factions(faction)
	var mine := DB.colonies_of(faction)
	var theirs := DB.colonies_of(1 - faction)
	if not mine.has(colony): colony = mine[0]
	if not theirs.has(ai_colony): ai_colony = theirs[absi(seed_ * 7 + 3) % theirs.size()]
	players = [Player.new(0, difficulty, faction, colony), Player.new(1, difficulty, 1 - faction, ai_colony), Player.new(2, difficulty, 2, "")]
	if not lobby.is_empty(): _join_lobby()
	ai = AI.new(self)
	for o in sides: if o > 2: bots.append(AI.new(self, o))
	relief = p_relief
	gen = p_gen
	if gen != 1:
		for p in players: if p.owner != 2:
			p.perks = Lobby.colony(p.colony).get("perks", {})
			p.split = true
	if gen > 100: size = MapBook.info(gen).size
	var m := MapGen.new(seed_, size, relief) if gen == 1 else MapBook.new(gen, slots) if gen > 100 else MapGen3.new(seed_, size, relief, gen, slots) if gen == 6 else MapGen4.new(seed_, size, relief, gen, slots) if coral() else MapGen2.new(seed_, size, relief, gen, slots)
	W = m.W; H = m.H
	terrain = m.terrain; ore = m.ore; height = m.height; ramp = m.ramp; ice = m.ice
	tide = gen != 1
	wells = m.wells; _all_spots = m.starts.duplicate(); starts = _seats(m.starts); rect = Rect2(m.rect.position.x, m.rect.position.y * 2 * U.KY, m.rect.size.x, m.rect.size.y * 2 * U.KY); bridge_spots = m.bridges
	bld.resize(W * H)
	brg.resize(W * H)
	explored.resize(W * H)
	for p in players:
		var v := PackedByteArray()
		if p.owner != 2: v.resize(W * H)
		vis.append(v)
	_make_cover()
	_find_loose()
	_make_rich(m.rich)
	if tide: _find_shoal()
	path = Pathfinder.new(self)
	if not place: return
	_place_start()
	if DB.buildings.has("derrick"): _fill_wells()
	if gen > 100: _place_marks(m.marks)
	else: _place_neutral()
	for t in bridge_spots: create_bridge(t)
	if gen < 100: _place_points()
	for e in entities:   # yo'llar boradigan joylar: bino keyin buzilsa ham yo'l o'zgarmaydi
		if not e.is_unit and e.owner == 2 and (e.kind == "bridge" or e.def.has("point") or e.kind == "workshop"): sites.append(["node", e.tx, e.ty, e.w, e.h])
	path.work = 0   # xarita yaratishdagi qidiruvlar birinchi qadam me'yoriga kirmaydi
	compute_visibility()

## Ega raqami: 0 — odam, 1, 3, 4... — kompyuter (2 neytral tomonga band)
static func owner_at(i: int) -> int:
	return i if i < 2 else i + 1

## Xaritada nechta baza joyi kerak (juft son: xarita simmetrik)
static func slots_for(n: int) -> int:
	return 2 if n <= 2 else 4 if n <= 4 else 6 if n <= 6 else 8

func _join_lobby() -> void:
	players.clear()
	sides.clear()
	team = PackedInt32Array()
	var tints: Array = []
	var looks: Array = []
	var levels: Array = DB.c.DIFFICULTY.keys()
	difficulty = levels[0]
	for i in lobby.size():
		var q: Dictionary = lobby[i]
		if i == 2:
			players.append(Player.new(2, difficulty, 2, ""))
			team.append(-1)
			tints.append(-1)
			looks.append(-1)
		var o := owner_at(i)
		players.append(Player.new(o, q.difficulty, int(q.faction), q.colony))
		sides.append(o)
		team.append(int(q.team))
		tints.append(int(q.color))
		looks.append(int(q.faction))
		if i and int(q.team) != int(lobby[0].team) and levels.find(q.difficulty) > levels.find(difficulty): difficulty = q.difficulty
	if players.size() < 3:
		players.append(Player.new(2, difficulty, 2, ""))
		team.append(-1)
		tints.append(-1)
		looks.append(-1)
	players[0].level = difficulty
	faction = players[0].faction
	slots = slots_for(lobby.size())
	DB.set_teams(tints, looks)

## Xarita joylari -> egalar bo'yicha (neytral uchun xaritadan tashqaridagi nuqta)
func _seats(spots: Array[Vector2i]) -> Array[Vector2i]:
	if lobby.is_empty(): return spots
	var out: Array[Vector2i] = []
	out.resize(players.size())
	out.fill(Vector2i(-999, -999))
	for i in lobby.size(): out[owner_at(i)] = spots[int(lobby[i].pos)]
	return out

## Nosimmetrik xarita: katak va binoning juftligi — o'zi, tenglik navbat bilan joylash va MapCheck orqali
func skew() -> bool:
	return gen > 10 and gen < 100

func coral() -> bool:
	return gen == 7 or gen == 17

## Baza qaragan tomon (xarita markaziga), 45 daraja aniqlikda
func facing(owner: int) -> float:
	if owner == 0 and lobby.is_empty() and gen < 6: return -PI / 4
	if owner == 2 or lobby.is_empty() and gen < 6: return PI * 3 / 4
	var d := Vector2(W, H) / 2 - Vector2(starts[owner])
	return roundf(d.angle() / (PI / 4)) * PI / 4

func bot_of(owner: int) -> AI:
	return ai if owner == 1 else rival if owner == 0 else null if owner == 2 else bots[owner - 3]

func friends(a: int, b: int) -> bool:
	return team[a] == team[b]

## Eng yaqin dushmanning boshlang'ich joyi (katak)
func foe_start(owner: int, from: Vector2) -> Vector2:
	var best := Vector2(W, H) / 2
	var bd := INF
	for o in sides:
		if not is_enemy(o, owner) or players[o].lost: continue
		var s := Vector2(starts[o]) + Vector2(0.5, 0.5)
		if s.distance_to(from) < bd:
			bd = s.distance_to(from)
			best = s
	return best

## Kampaniya missiyasi (tekis xaritada, koloniyalar bobga bog'langan)
static func for_mission(m: Dictionary, p_difficulty: String) -> Sim:
	var f := Campaign.faction_of(m)
	var S := Sim.new(int(m.seed), int(m.size), f, p_difficulty, DB.colonies_of(f)[0], DB.colonies_of(1 - f)[0], false, false, 1)
	Campaign.setup(S, m)
	S.theme = m.get("theme", "kun")
	S._place_neutral()
	S.compute_visibility()
	return S

# ---------- Saqlash ----------
const SAVE_V := 1
const SAVED: Array[String] = ["felled", "fallen", "wood_hp", "theme", "time", "next_id", "ore", "explored", "mission", "ruins", "strikes", "craters", "projectiles", "last_alert", "_rep_t", "_vis_t", "_well_t", "_win_t", "supers", "tide", "sites"]
static var _props := {}

static func _prop_names(o: Object, skip: Array) -> Array:
	var key: Variant = o.get_script()
	if not _props.has(key):
		_props[key] = o.get_property_list().filter(func(p: Dictionary) -> bool: return p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE).map(func(p: Dictionary) -> StringName: return StringName(p.name))
	if skip.is_empty(): return _props[key]
	var short := [key, skip]
	if not _props.has(short): _props[short] = _props[key].filter(func(n: String) -> bool: return not n in skip)
	return _props[short]

static func _pack(o: Object, skip: Array = []) -> Dictionary:
	var d := {}
	for n: StringName in _prop_names(o, skip): d[n] = o.get(n)
	return d

## Saqlashda yo'q maydonlar standart qiymatida qoladi (eski saqlashlar buzilmaydi)
static func _unpack(o: Object, d: Dictionary, skip: Array = []) -> void:
	for n: String in _prop_names(o, skip): if d.has(n): _put(o, n, d[n])

static func _put(o: Object, n: String, v: Variant) -> void:
	if v is Array: o.get(n).assign(v)
	else: o.set(n, v)

## Obyektsiz lug'at. Ichida jonli massivlar bor: darhol faylga yozish kerak.
func serialize() -> Dictionary:
	var d := serialize_base()
	d.entities = pack_ents(entities)
	return d

static func pack_ents(list: Array[Ent]) -> Array:
	return list.filter(func(e: Ent) -> bool: return not e.dead).map(func(e: Ent) -> Dictionary: return _pack(e, ["def", "weapon", "vis_key", "vis_list"]))

## Obyektlardan boshqa hammasi (avtosaqlash obyektlarni bo'lak-bo'lak o'raydi: Store.save_step)
func serialize_base() -> Dictionary:
	finish()
	var d := {v = SAVE_V, seed = seed_, size = size, faction = faction, difficulty = difficulty, relief = relief, gen = gen, lobby = lobby, ai = _pack(ai, ["S", "_ctx", "_todo"]), bots = bots.map(func(b: AI) -> Dictionary: return _pack(b, ["S", "_ctx", "_todo"]))}
	for n in SAVED: d[n] = get(n)
	d.players = players.map(func(p: Player) -> Dictionary:
		var q := _pack(p, ["queues"])
		q.queues = {}
		for c: String in p.queues: q.queues[c] = _pack(p.queues[c])
		return q)
	return d

static func restore(d: Dictionary) -> Sim:
	var S := Sim.new(int(d.seed), int(d.size), int(d.faction), d.difficulty, d.players[0].colony, d.players[1].colony, false, d.relief, int(d.get("gen", 1)), d.get("lobby", []))
	for n in SAVED: if d.has(n): _put(S, n, d[n])
	if not d.has("tide"): S.tide = false   # eski jang eski suv qoidasida davom etadi
	for i: int in S.felled: if S.trees_left(i) == 0: S._clear_wood(i)
	for i: int in S.fallen: S._clear_wood(i)
	_unpack(S.ai, d.ai, ["S"])
	for i in S.bots.size(): _unpack(S.bots[i], d.bots[i], ["S"])
	for i in S.players.size():
		var p: Dictionary = d.players[i]
		_unpack(S.players[i], p, ["queues"])
		if not p.has("perks"): S.players[i].perks = {}   # eski jang eski qoidada davom etadi
		if not p.has("split"): S.players[i].split = false
		for c: String in p.queues: if S.players[i].queues.has(c): _unpack(S.players[i].queues[c], p.queues[c])
		Economy.resort(S.players[i])
	for q: Dictionary in d.entities:
		if not DB.buildings.has(q.kind) and not DB.units.has(q.kind): continue
		var e := Ent.new()
		_unpack(e, q)
		if e.is_unit and (e.way < 0 or not S.tide): e.way = e.mode
		if e.rev.size() < Ent.OWNERS: e.rev.resize(Ent.OWNERS)   # eski saqlashlar
		if e.spot.size() < Ent.OWNERS: e.spot.resize(Ent.OWNERS)
		e.def = S.players[e.owner].def_of(e.kind)
		e.weapon = e.def.dig.weapon if e.dig >= 1 and e.def.has("dig") else e.def.get("weapon", {})
		Economy.arm(e)
		S.entities.append(e)
		S.by_id[e.id] = e
		if not e.is_unit: S.mark_bld(e, e.id)
		if e.waiting: S._path_q.append(e.id)
	S.compute_visibility()
	return S

func _place_start() -> void:
	for owner in sides:
		var s := starts[owner]
		create_building(owner, "hq", s.x - 1, s.y - 1)
		var turn := facing(owner) + PI / 4
		var spots := [[3, 2], [3, 3], [2, 3], [4, 2], [2, 4]]
		var kinds := ["ltank", "rifle", "rifle", "rifle", "rocket"]
		for i in 5:
			var q := Vector2i(Vector2(spots[i][0], -spots[i][1]).rotated(turn).round())
			var p := path.nearest_free(s.x + q.x, s.y + q.y, s.x, s.y, 5)
			if p.x >= 0: create_unit(owner, kinds[i], p.x * T + T / 2.0, p.y * T + T / 2.0)

## Tayyor xaritada chizib qo'yilgan neytral binolar
func _place_marks(marks: Array[Array]) -> void:
	for q in marks:
		var p: Vector2i = q[1]
		var e := create_building(2, q[0], p.x, p.y)
		if q[0] == "house":   # qishloq o'rtasidagisi eng baland, chetdagilari bir qavatli
			var near := marks.filter(func(z: Array) -> bool: return z[0] == "house" and (Vector2(z[1]) - Vector2(p)).length() < 14)
			var mid := Vector2.ZERO
			for z in near: mid += Vector2(z[1]) / near.size()
			var rank := near.filter(func(z: Array) -> bool: return (Vector2(z[1]) - mid).length() < (Vector2(p) - mid).length() - 0.01).size()
			e.floors = 3 if rank == 0 else 2 if rank * 2 < near.size() else 1

## Neytral fuqaro binolari va Ustaxona (simmetrik juftlar)
func _place_neutral() -> void:
	var R := U.Rng.new(seed_ + 99)
	var big := size > 80 or slots > 2
	var want := 4 if size >= 64 else 2
	if big: want = maxi(4, size / 32 * 2)
	var placed := 0
	if gen != 1: _place_towns()
	for tries in 80 if gen == 1 else 0:
		if placed >= want: break
		var fx := 0.2 + R.next() * 0.6
		var fy := 0.35 + R.next() * 0.55
		var p := Vector2i(floori(fx * W), floori(fy * H))
		if not _pair_ok("house", p, 12): continue
		var floors := 1 + floori(R.next() * 3)
		create_building(2, "house", p.x, p.y).floors = floors
		create_building(2, "house", _twin(p, 2).x, _twin(p, 2).y).floors = floors
		placed += 2
	var shops := 2 if big and size >= 128 else 1
	if skew():
		var spots: Array[Vector2i] = []
		for n in shops * 2:
			var at := _fair_spot(R, "workshop", 14, -1, spots)
			if at.x < 0: continue
			spots.append(at)
			create_building(2, "workshop", at.x, at.y)
		return
	for tries in 80:
		var fx := 0.3 + R.next() * 0.15
		var fy := 0.4 + R.next() * 0.2
		var p := Vector2i(floori(fx * W), floori(fy * H))
		if not _pair_ok("workshop", p, 14): continue
		create_building(2, "workshop", p.x, p.y)
		create_building(2, "workshop", _twin(p, 2).x, _twin(p, 2).y)
		shops -= 1
		if shops <= 0: break

## Shaharcha (foydalanuvchi qarori: uy yakka turmaydi, joylashuvi shaharsozlik qoidalari bo'yicha):
##   - markazda maydon, uni uch tomondan uylar o'raydi, to'rtinchi tomonidan katta ko'cha o'tadi;
##   - eng baland uy maydonning to'rida (o'qida), chetga borgan sari pasayadi: 3, 2, 1 qavat;
##   - uylar ko'chaga qarab bir chiziqda, oralarida tor ko'chalar; ortida tomorqa;
##   - joyi: tekis yer, suv, ko'prik yoki qiyalik yaqinida (yo'llar kesishadigan joy).
## Andoza (u, v): maydon 0..3 x 0..2, ko'cha v = 3..4. [u, v, qavat (0 — tasodifiy 1-2)]
const TOWN: Array[Array] = [[1, -2, 3], [-2, -2, 2], [4, -2, 2], [-2, 1, 0], [4, 1, 0], [-1, 5, 1], [2, 5, 1]]
const BEDS: Array[Rect2i] = [Rect2i(-6, -2, 3, 4), Rect2i(7, -2, 3, 4), Rect2i(-5, 6, 3, 3), Rect2i(5, 5, 4, 3)]   # tomorqalar
var sites: Array = []   # faqat ko'rinish: ["square" | "street" | "bed" | "node", x, y, eni, bo'yi] (yo'llar va tomorqalar shundan chiziladi)

func _place_towns() -> void:
	var R := U.Rng.new(seed_ + 99)
	var mids: Array[Vector2i] = []
	var home := _spots_all()
	var fed := {}   # nosimmetrik: shaharchalar har xil bazalar yonida
	for n in (2 if size >= 140 else 1) * (2 if skew() else 1):
		var best := {}
		for tries in 500:   # keyingilari — tor xarita (orollar): ixcham shaharcha, ko'chasi kalta
			var tight := tries >= 220
			if tight and not best.is_empty(): break
			var p := Vector2i(floori((0.12 + R.next() * 0.76) * W), floori((0.12 + R.next() * 0.76) * H))
			var turn := floori(R.next() * 8)
			var score := R.next()
			if not skew() and (_twin(p, 4) - p).length() < (12 if tight else 18) or mids.any(func(q: Vector2i) -> bool: return (q - p).length() < 24): continue
			if skew():
				var two := _near_two(p, home)
				if fed.has(two[0]) and fed.size() < slots: continue
				score -= (two[2] - two[1]) * 0.08   # ikki tomon ham yeta olsin
			var h0 := height[p.y * W + p.x]
			if not _flat_free(_town_rect(p, Rect2i(0, 0, 4, 3 if tight else 5), turn), h0): continue   # maydon va ko'cha
			var fit: Array[Array] = []
			for q in TOWN:
				var at := _town_rect(p, Rect2i(q[0], q[1], 2, 2), turn).position
				if at.x >= 0 and at.y >= 0 and at.x < W and at.y < H and height[at.y * W + at.x] == h0 and _pair_ok("house", at, 9 if tight else 13) and not _by_bridge(at, 2): fit.append([at, q[2]])
				elif q[2] == 3: break   # markaziy uy bo'lmasa, maydon ham bo'lmaydi
			if fit.size() < (3 if tight else 4): continue
			score += fit.size() + _passage(p)
			if score > best.get("score", 0.0): best = {score = score, p = p, turn = turn, fit = fit, h0 = h0}
		if best.is_empty(): continue
		mids.append_array([best.p, _twin(best.p, 4)])
		fed[_near_two(best.p, home)[0]] = true
		for q: Array in best.fit:
			var floors: int = q[1] if q[1] else 1 + floori(R.next() * 2)
			create_building(2, "house", q[0].x, q[0].y).floors = floors
			if skew(): continue
			var m := _twin(q[0], 2)
			create_building(2, "house", m.x, m.y).floors = floors
		var looks: Array[Array] = [["square", Rect2i(0, 0, 4, 3)], ["street", Rect2i(-5, 3, 14, 2)]]
		for b in BEDS: looks.append(["bed", b])
		for q in looks:
			var a := _town_rect(best.p, q[1], best.turn)
			var b := _twin_rect(a)
			if q[0] == "bed" and not (_flat_free(a, best.h0) and _flat_free(b, height[b.position.y * W + b.position.x])): continue
			if q[0] == "bed" and not (_level_ring(a) and _level_ring(b)): continue
			for z in ([a] if skew() else [a, b]): sites.append([q[0], z.position.x, z.position.y, z.size.x, z.size.y])

## Andozadagi to'rtburchak xaritada: turn — 1 biti u ni, 2 biti v ni aks ettiradi, 4 biti o'qlarni almashtiradi
func _town_rect(p: Vector2i, r: Rect2i, turn: int) -> Rect2i:
	var x := 4 - r.position.x - r.size.x if turn & 1 else r.position.x
	var y := 3 - r.position.y - r.size.y if turn & 2 else r.position.y
	return Rect2i(p + (Vector2i(y, x) if turn & 4 else Vector2i(x, y)), Vector2i(r.size.y, r.size.x) if turn & 4 else r.size)

## Atrofida ikki katakkacha balandlik bir xil va jarlik yo'q: tomorqa jar labiga ham, devoriga ham chiqmasin
func _level_ring(r: Rect2i) -> bool:
	var g := r.grow(2).intersection(Rect2i(0, 0, W, H))
	for y in range(g.position.y, g.end.y): for x in range(g.position.x, g.end.x):
		if height[y * W + x] != height[r.position.y * W + r.position.x] or terrain[y * W + x] == U.Ter.CHASM: return false
	return true

## Uy ko'prik og'zini to'smasin: ko'prikkacha kamida ikki bo'sh katak
func _by_bridge(p: Vector2i, w: int) -> bool:
	var r := Rect2i(p, Vector2i(w, w)).grow(2)
	return bridge_spots.any(func(t: PackedInt32Array) -> bool: return Array(t).any(func(i: int) -> bool: return r.has_point(Vector2i(i % W, i / W))))

## To'rtburchak shaharcha maydoni, ko'chasi yoki tomorqasiga tegadimi
func _on_site(r: Rect2i) -> bool:
	return sites.any(func(q: Array) -> bool: return q[0] != "node" and Rect2i(q[1], q[2], q[3], q[4]).intersects(r))

func _twin_rect(r: Rect2i) -> Rect2i:
	if skew(): return r
	if gen == 6: return Rect2i(r.position.y, r.position.x, r.size.y, r.size.x)
	return Rect2i(W - r.end.x, H - r.end.y, r.size.x, r.size.y)

func _flat_free(r: Rect2i, h0: int) -> bool:
	if r.position.x < 1 or r.position.y < 1 or r.end.x >= W or r.end.y >= H: return false
	for y in range(r.position.y, r.end.y): for x in range(r.position.x, r.end.x):
		var i := y * W + x
		if terrain[i] >= 2 or ice[i] or ramp[i] or height[i] != h0 or ore[i] > 0 or bld[i] or brg[i]: return false
	return true

## Shaharcha uchun qulay joy: suv yaqin (0.8), ko'prik yoki qiyalik yaqin (0.8)
func _passage(p: Vector2i) -> float:
	var wet := 0.0
	var way := 0.0
	for y in range(maxi(0, p.y - 10), mini(H, p.y + 14), 2): for x in range(maxi(0, p.x - 10), mini(W, p.x + 14), 2):
		var i := y * W + x
		if terrain[i] == U.Ter.WATER: wet = 0.8
		if ramp[i]: way = 0.8
	for t in bridge_spots:
		if (Vector2(t[0] % W, t[0] / W) - Vector2(p)).length() < 14: way = 0.8
	return wet + way

## Xarita nuqtalari (faqat Godot): Neft va Kuzatuv minoralari, simmetrik juftlar. Kampaniyada yo'q.
func _place_points() -> void:
	if not DB.buildings.has("derrick"): return   # sinovdagi JS balansi
	var R := U.Rng.new(seed_ + 177)
	var pairs := 2 if size >= 64 else 1
	if size > 80 or slots > 2: pairs = maxi(2, slots / 2 + (1 if size >= 128 else 0))
	for kind: String in ["derrick", "watchtower"]:
		var w := int(DB.buildings[kind].w)
		if skew():   # har bazaga bittadan, teng masofada; qolgani talashiladigan joylarda
			var spots: Array[Vector2i] = []
			for n in maxi(pairs * 2, slots):
				var at := _fair_spot(R, kind, 15, n if n < slots else -1, spots)
				if at.x < 0: continue
				spots.append(at)
				create_building(2, kind, at.x, at.y)
			continue
		for n in pairs:
			var best := Vector2i(-1, -1)
			var bs := -1e9
			for tries in 150:
				var fx := 0.15 + R.next() * 0.7
				var p := Vector2i(floori(fx * W), floori((0.15 + R.next() * 0.7) * H))
				var sc := R.next() * 3
				if not _pair_ok(kind, p, 15) or not _point_open(p, w): continue
				# kuzatuv minorasi tepalikda va markazga yaqin bo'lgani ma'qul
				if kind == "watchtower": sc += height[p.y * W + p.x] * 4 - U.hyp(p.x - W / 2.0, p.y - H / 2.0) * 0.15
				if sc > bs:
					bs = sc
					best = p
			if best.x < 0: continue
			create_building(2, kind, best.x, best.y)
			create_building(2, kind, _twin(best, w).x, _twin(best, w).y)

## Nosimmetrik xaritada neytral bino joyi. own — kimning yonida (starts tartibida), -1 — ikki bazaga teng masofada
func _fair_spot(R: U.Rng, kind: String, far: float, own: int, made: Array[Vector2i]) -> Vector2i:
	var w := int(DB.buildings[kind].w)
	if coral(): far = 8.0   # orollar kichik: bazaning o'z orolida ham bo'ladi
	var best := Vector2i(-1, -1)
	var bs := -1e9
	var home := _spots_all()
	var ideal := clampf(size / sqrt(slots) * 0.4, 18.0, 30.0)
	for tries in 260:
		var p := Vector2i(floori((0.08 + R.next() * 0.84) * W), floori((0.08 + R.next() * 0.84) * H))
		var sc := R.next() * 3
		if not _pair_ok(kind, p, far) or made.any(func(q: Vector2i) -> bool: return (q - p).length() < 12) or not _point_open(p, w) or _by_bridge(p, w) or _on_site(Rect2i(p, Vector2i(w, w))): continue
		if coral() and (water_near(p.x, p.y, 2) or water_near(p.x + w - 1, p.y + w - 1, 2)): continue   # tor qum yo'lakni to'smasin
		var near := _near_two(p, home)
		if own >= 0:
			if near[0] != own: continue
			sc -= absf(near[1] - ideal) * 0.8
		else: sc -= (near[2] - near[1]) * 0.8
		if kind == "watchtower": sc += height[p.y * W + p.x] * 5
		if sc > bs:
			bs = sc
			best = p
	return best

var _all_spots: Array[Vector2i] = []   # hamma baza joyi, bo'shlari ham (generator tartibida)
func _spots_all() -> Array[Vector2i]:
	return _all_spots if not _all_spots.is_empty() else starts

## [eng yaqin joy raqami, unga masofa, ikkinchisiga masofa]
func _near_two(p: Vector2i, home: Array[Vector2i]) -> Array:
	var k := 0
	var d1 := INF
	var d2 := INF
	for i in home.size():
		var d := (home[i] - p).length()
		if d < d1:
			d2 = d1
			d1 = d
			k = i
		elif d < d2: d2 = d
	return [k, d1, d2]

## Atrofi ochiq, bazadan borib bo'ladi va boshqa nuqtaga yaqin emas
func _point_open(p: Vector2i, w: int) -> bool:
	var lab := path.regions(Pathfinder.LAND)
	var home := path.nearest_free(starts[0].x, starts[0].y + 3, starts[0].x, starts[0].y + 3, 6)
	for y in range(p.y - 1, p.y + w + 1):
		for x in range(p.x - 1, p.x + w + 1):
			if x < 0 or y < 0 or x >= W or y >= H: return false
			var i := y * W + x
			if ramp[i] or lab[i] != lab[home.y * W + home.x]: return false
	for e in entities:
		if not e.is_unit and e.def.get("point", false) and U.hyp(e.tx - p.x, e.ty - p.y) < 8: return false
	return true

## Xarita generatori (JS dagi kabi) simmetriya paytida ko'p konlarning rudasini o'chirib yuboradi:
## bo'sh konlar boshlang'ich ruda bilan to'ldiriladi. JS bilan bir xil xarita uchun map_gen.gd o'zgartirilmaydi.
func _fill_wells() -> void:
	for w in wells:
		var m := _mir(w)
		if w > m: continue
		var cx := w % W
		var cy := w / W
		var r := 3.5 if _rich[w] else 3.0
		var tiles: Array[int] = []
		var full := false
		for y in range(maxi(0, cy - 4), mini(H, cy + 5)):
			for x in range(maxi(0, cx - 4), mini(W, cx + 5)):
				var i := y * W + x
				full = full or ore[i] > 0
				if U.hyp(x - cx, y - cy) <= r: tiles.append(i)
		if full: continue
		for i in tiles:
			var d := U.hyp(i % W - cx, i / W - cy)
			if U.hash2(i % W, i / W, 71) >= 1.1 - d / (r + 1): continue
			var v := U.jround((300 if _rich[w] else 200) + U.hash2(i % W, i / W, 72) * 150 - d * 25)
			for k: int in [i, _mir(i)]: if terrain[k] < 2 and not ramp[k]: ore[k] = v

## Konning tabiiy shakli: i katagi w kondan qancha "uzoq". Egilgan tomir, yonida bir-ikki alohida to'p; doira ham, romb ham emas
func vein(w: int, i: int) -> float:
	var a := U.hash2(w % W, w / W, 81) * PI
	var d := Vector2(i % W - w % W, i / W - w / W).rotated(-a)
	d.y += sin(d.x * 0.9 + a * 5) * 0.9
	var c := Vector2(d.x / 1.55, d.y / 0.85).length()
	for k in 2:
		var spot := Vector2.from_angle(a * 7 + k * 2.6) * (3.2 + U.hash2(w % W, k, 82) * 1.2)
		c = minf(c, 1.9 + 1.5 * Vector2(i % W - w % W, i / W - w / W).distance_to(spot))
	return c + (U.hash2(i % W, i / W, 83) - 0.5) * 1.1

## Yangi jangda (main.make_battle) konlar tabiiy shaklga keltiriladi: markazi zich, cheti siyrak. Har kondagi jami ruda o'zgarmaydi.
## Generator natijasi (etalonlar) va saqlangan janglarga tegmaydi: ruda saqlashda o'zi yoziladi
func shape_ore() -> void:
	if gen == 1: return
	var own := {}   # ruda katagi -> eng yaqin kon
	for i in ore.size():
		if ore[i] <= 0: continue
		var bd := 6.5
		for w in wells:
			var d := U.hyp(i % W - w % W, i / W - w / W)
			if d < bd:
				bd = d
				own[i] = w
	var lab := path.regions(Pathfinder.LAND)
	var taken := {}
	for i: int in own: taken[i] = true
	for w in wells:
		var m := _mir(w)
		if w > m or gen < 10 and U.hyp(w % W - m % W, w / W - m / W) < 11: continue   # o'rtadagi kon o'z juftligi bilan ustma-ust tushadi
		var old: Array[int] = []
		var sum := 0
		for i: int in own: if own[i] == w:
			old.append(i)
			sum += ore[i]
		if old.size() < 5: continue
		var pool := []
		for y in range(maxi(0, w / W - 5), mini(H, w / W + 6)):
			for x in range(maxi(0, w % W - 5), mini(W, w % W + 6)):
				var i := y * W + x
				if not old.has(i) and not (_vein_free(i, w, lab) and _vein_free(_mir(i), m, lab) and not taken.has(i) and not taken.has(_mir(i))): continue
				pool.append([-1.0 if i == w else vein(w, i), i])
		pool.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or a[0] == b[0] and a[1] < b[1])
		var n := mini(pool.size(), roundi(old.size() * 1.5))
		if n < old.size(): continue
		var all := 0.0
		for k in n: all += _vein_part(k, n)
		for i in old:
			ore[i] = 0
			ore[_mir(i)] = 0
		var left := sum
		for k in n:
			var i: int = pool[k][1]
			var v := left if k == n - 1 else mini(left, clampi(roundi(sum * _vein_part(k, n) / all), 20, 450))
			left -= v
			ore[i] = v
			ore[_mir(i)] = v
			taken[i] = true
			taken[_mir(i)] = true

static func _vein_part(k: int, n: int) -> float:
	return 0.12 + pow(1 - float(k) / n, 1.2)

func _vein_free(i: int, w: int, lab: PackedInt32Array) -> bool:
	if ore[i] > 0 or terrain[i] >= 2 or ramp[i] or ice[i] or bld[i] or height[i] != height[w] or lab[i] == 0 or wells.has(i) or _on_site(Rect2i(i % W, i / W, 1, 1)): return false
	for s in starts: if U.hyp(i % W - s.x, i / W - s.y) < 8: return false
	return true

## Boy ruda: ikkala bazadan ham uzoq konlar. Yig'uvchi undan 1.5 baravar pul oladi
const RICH_BONUS := 0.5
var _rich := PackedByteArray()

func _make_rich(only: PackedInt32Array) -> void:
	_rich.resize(W * H)
	for w in wells:
		var x := w % W
		var y := w / W
		if gen > 100:   # tayyor xaritada boy konlar chizmada belgilangan
			if not only.has(w): continue
		elif starts.any(func(s: Vector2i) -> bool: return U.hyp(s.x - x, s.y - y) < 14): continue
		for yy in range(maxi(0, y - 5), mini(H, y + 6)):
			for xx in range(maxi(0, x - 5), mini(W, x + 6)): _rich[yy * W + xx] = 1

func is_rich(i: int) -> bool:
	return _rich[i] == 1 and mission.is_empty()

## Xarita simmetriyasi: bw x bw o'lchamli bino va katakning juftligi
func _twin(p: Vector2i, bw: int) -> Vector2i:
	if skew(): return p
	return Vector2i(p.y, p.x) if gen == 6 else Vector2i(W - bw - p.x, H - bw - p.y)

func _mir(i: int) -> int:
	return i if gen > 10 else i % W * W + i / W if gen == 6 else W * H - 1 - i

func _pair_ok(kind: String, p: Vector2i, far: float) -> bool:
	var bw := int(DB.buildings[kind].w)
	var m := _twin(p, bw)
	if not skew() and absi(p.x - m.x) < 4 and absi(p.y - m.y) < 4: return false
	for s in starts:
		if U.hyp(s.x - p.x, s.y - p.y) < far or U.hyp(s.x - m.x, s.y - m.y) < far: return false
	return can_place(kind, p.x, p.y) and can_place(kind, m.x, m.y)

## Yer sharti: neytral (owner 2) binolar uchun o'z bazasiga yaqinlik talab qilinmaydi
func can_place(kind: String, tx: int, ty: int, owner := 2, near_base := false, ignore_unit := 0) -> bool:
	return why_not(kind, tx, ty, owner, near_base, ignore_unit) == ""

const YARD_WATER := 8   # Kema zavodi yonida kamida shuncha ochiq suv katagi

## Bo'sh satr — qurish mumkin, aks holda sababi.
## Suvda: Kema zavodi (faqat suv), `float` binolar (butunlay suvda, ponton ustida) va qirg'oq qal'asi (`coastal`: qirg'oq yoki suv)
func why_not(kind: String, tx: int, ty: int, owner := 2, near_base := false, ignore_unit := 0) -> String:
	var d: Dictionary = DB.buildings[kind]
	var bw := int(d.w)
	var bh := int(d.h)
	if tx < 0 or ty < 0 or tx + bw > W or ty + bh > H: return "Xarita taşqarisi"
	var naval: bool = d.get("naval", false)
	var i0 := ty * W + tx
	# ponton faqat o'yinchi va raqib qurganda; missiya va xarita joylashuvi quruqlikda qoladi
	var on_water: bool = naval or (near_base and d.get("float", false) and terrain[i0] == U.Ter.WATER)
	var h0 := height[i0]
	for y in range(ty, ty + bh):
		for x in range(tx, tx + bw):
			var i := y * W + x
			if owner == 0 and not explored[i]: return "Bu joy hali oçilmagan"
			if bld[i] or brg[i]: return "Joy band"
			if ore[i] > 0 or wells.has(i): return "Ruda ustiga qurib bölmaydi"
			if on_water:
				if terrain[i] != U.Ter.WATER: return "Butunlay suvda bölişi kerak"
			elif terrain[i] >= 2: return "Suv va quruqlik çegarasi" if near_base and terrain[i] == U.Ter.WATER and d.get("float", false) else "Bu yerga qurib bölmaydi"
			elif ice[i]: return "Muz ustiga qurib bölmaydi"
			elif ramp[i] or height[i] != h0: return "Yer tekis emas"
	# jar labi egri chiziladi: labga taqab qurilsa, binoning bir uchi havoda osilib qoladi (foydalanuvchi qarori: bir katak ichkarida)
	if not on_water and kind != "wall" and kind != "bridge" and (gen != 1 or near_base or ignore_unit) and _on_lip(tx, ty, bw, bh, h0): return "Jar labiga juda yaqin"
	if near_base and not _near_own_base(owner, tx, ty, bw, bh, 8 if on_water else 6 if d.get("wall", false) else 3): return "Bazadan uzoq"
	if d.get("coastal", false) and not on_water and not _touches_water(tx, ty, bw, bh): return "Suv yonida yoki suvda qurilişi kerak"
	if naval and near_base and _open_water(tx, ty, bw, bh) < YARD_WATER: return "Kemalar uçun oçiq suv yetarli emas"
	var r := Rect2(tx * T, ty * T, bw * T, bh * T)
	for e in entities:
		if e.is_unit and not e.dead and e.id != ignore_unit and e.mode != Pathfinder.AIR and r.has_point(Vector2(e.x, e.y)): return "Bu yerda birlik turibdi"
	return ""

## Yonida (burchagida ham) pastroq yer yoki jarlik bormi; qiyalik hisobga kirmaydi, u yerda chet tekis
func _on_lip(tx: int, ty: int, bw: int, bh: int, h0: int) -> bool:
	for y in range(maxi(0, ty - 1), mini(H, ty + bh + 1)): for x in range(maxi(0, tx - 1), mini(W, tx + bw + 1)):
		var i := y * W + x
		if not ramp[i] and not brg[i] and (height[i] < h0 or terrain[i] == U.Ter.CHASM): return true
	return false

## Bazadan shuncha katakdagi suv "o'ziniki" hisoblanadi (raqib ham shunday o'ylaydi)
const HOME_WATER := 14

## Shu jangda qurilishi (yoki chiqarilishi) mumkinmi: superqurol o'chirilgan bo'lsa yoki suv inshooti uchun baza yonida suv bo'lmasa, yo'q.
## Panel bunday tugmalarni ko'rsatmaydi. b — bazani kengaytirgan bino: suvga shu orqali yetilsa, tugma keyin ham ochiladi
func possible(kind: String, owner := 0, b: Ent = null) -> bool:
	var d := DB.def_of(kind)
	if d.has("superweapon") and not supers: return false
	if Economy.cat_of(kind) == "naval": return possible(DB.c.PRODUCER.naval, owner, b) and (not tide or not big_ship(d) or _deep_near(owner, b))
	var naval: bool = d.get("naval", false)
	if not naval and not d.get("coastal", false): return true
	var bw := int(d.w)
	var bh := int(d.h)
	var c := starts[0 if owner == 0 else sides.find(owner)] if b == null else Vector2i(tile_of(b.x, b.y) % W, tile_of(b.x, b.y) / W)
	var r := HOME_WATER
	for y in range(maxi(0, c.y - r), mini(H - bh, c.y + r) + 1): for x in range(maxi(0, c.x - r), mini(W - bw, c.x + r) + 1):
		if terrain[y * W + x] != U.Ter.WATER or not _all_water(x, y, bw, bh): continue
		if b != null and not _near_own_base(owner, x, y, bw, bh, 8): continue
		if not naval or _open_water(x, y, bw, bh, true) >= YARD_WATER: return true
	return false

## Bazaning yonida yirik kemalar suza oladigan chuqur suv bormi
func _deep_near(owner: int, b: Ent = null) -> bool:
	var c := starts[0 if owner == 0 else sides.find(owner)] if b == null else Vector2i(b.tx, b.ty)
	var r := HOME_WATER + 2
	var n := 0
	for y in range(maxi(0, c.y - r), mini(H, c.y + r + 1)): for x in range(maxi(0, c.x - r), mini(W, c.x + r + 1)):
		if terrain[y * W + x] == U.Ter.WATER and shoal[y * W + x] == 0: n += 1
	return n >= YARD_WATER

func _all_water(tx: int, ty: int, bw: int, bh: int) -> bool:
	for y in range(ty, ty + bh): for x in range(tx, tx + bw): if terrain[y * W + x] != U.Ter.WATER: return false
	return true

## Bino yonidan boshlanadigan yaxlit ochiq suv (YARD_WATER gacha sanaladi); bare — binolar hisobga olinmaydi
func _open_water(tx: int, ty: int, bw: int, bh: int, bare := false) -> int:
	var foot := Rect2i(tx, ty, bw, bh)
	var best := 0
	var seen := {}
	for y in range(ty - 1, ty + bh + 1):
		for x in range(tx - 1, tx + bw + 1):
			var todo: Array[Vector2i] = [Vector2i(x, y)]
			var n := 0
			while not todo.is_empty() and n < YARD_WATER:
				var c: Vector2i = todo.pop_back()
				if c.x < 0 or c.y < 0 or c.x >= W or c.y >= H or foot.has_point(c) or seen.has(c): continue
				seen[c] = true
				var i := c.y * W + c.x
				if terrain[i] != U.Ter.WATER or (bld[i] and not bare): continue
				n += 1
				for q: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]: todo.append(c + q)
			best = maxi(best, n)
	return best

## Suvdagi ponton bazani kengaytirmaydi (minoralar ko'ldan ko'lga "sakramasin"). Muhandis egallagan har bino, shu jumladan
## Neft minorasi va Ustaxona, atrofida qurishga ruxsat beradi; Kuzatuv minorasi (hold) — yo'q: uni istalgan birlik egallaydi
func _near_own_base(owner: int, tx: int, ty: int, bw: int, bh: int, r: int) -> bool:
	for e in entities:
		if e.is_unit or e.dead or e.owner != owner or e.afloat or e.kind == "house" or e.kind == "wall" or e.def.has("hold"): continue
		if maxi(maxi(e.tx - tx - bw, tx - e.tx - e.w), maxi(e.ty - ty - bh, ty - e.ty - e.h)) <= r: return true
	return false

func _touches_water(tx: int, ty: int, bw: int, bh: int) -> bool:
	for y in range(maxi(0, ty - 1), mini(H, ty + bh + 1)):
		for x in range(maxi(0, tx - 1), mini(W, tx + bw + 1)):
			if terrain[y * W + x] == U.Ter.WATER: return true
	return false

func _add(e: Ent) -> void:
	e.id = next_id
	next_id += 1
	entities.append(e)
	by_id[e.id] = e

func create_building(owner: int, kind: String, tx: int, ty: int, instant := true) -> Ent:
	var e := Ent.new()
	e.def = DB.buildings[kind]
	e.kind = kind; e.owner = owner
	e.tx = tx; e.ty = ty
	e.w = int(e.def.w); e.h = int(e.def.h)
	e.x = (tx + e.w / 2.0) * T; e.y = (ty + e.h / 2.0) * T
	_common(e)
	e.tdir = facing(owner)
	e.built = 1.0 if instant else 0.0
	e.seen = friends(owner, 0)
	e.coast = _touches_water(tx, ty, e.w, e.h)
	e.afloat = not e.flag("naval") and terrain[ty * W + tx] == U.Ter.WATER
	_add(e)
	if kind != "bridge": mark_bld(e, e.id)
	if not craters.is_empty(): _fill_craters(Rect2(tx * T, ty * T, e.w * T, e.h * T))
	return e

func _common(e: Ent) -> void:
	e.hp = e.def.hp
	e.max_hp = e.hp
	e.armor = e.def.armor
	e.sight = e.def.sight
	e.weapon = e.def.get("weapon", {})
	e.has_turret = e.def.get("turret", false)

## Katakni band qilish; ko'prik esa aksincha jarlik ustidan yo'l ochadi
func mark_bld(e: Ent, val: int) -> void:
	bld_ver += 1
	if e.kind == "bridge":
		for t in e.tiles: brg[t] = 1 if val else 0
		return
	for y in range(e.ty, e.ty + e.h):
		for x in range(e.tx, e.tx + e.w): bld[y * W + x] = val
	if val and path: _torn.append(Rect2(e.tx * T, e.ty * T, e.w * T, e.h * T))
	if path: path.changed(Rect2i(e.tx, e.ty, e.w, e.h))

func create_bridge(tiles: PackedInt32Array) -> Ent:
	var a := Vector2i(W, H)
	var b := Vector2i.ZERO
	for t in tiles:
		var p := Vector2i(t % W, t / W)
		a = a.min(p)
		b = b.max(p)
	var e := create_building(2, "bridge", a.x, a.y)
	e.w = b.x - a.x + 1; e.h = b.y - a.y + 1
	e.x = (e.tx + e.w / 2.0) * T; e.y = (e.ty + e.h / 2.0) * T
	e.tiles = tiles
	mark_bld(e, e.id)
	return e

func create_unit(owner: int, kind: String, x: float, y: float) -> Ent:
	var e := Ent.new()
	var d: Dictionary = players[owner].def_of(kind)
	e.is_unit = true
	e.def = d
	e.kind = kind; e.owner = owner
	e.x = x; e.y = y; e.lx = x; e.ly = y; e.nx = x; e.ny = y
	_common(e)
	e.radius = d.radius; e.speed = d.speed
	e.gx = x; e.gy = y
	e.cool = randf() * 0.5; e.scan_t = randf() * 0.5
	e.hs = "seek" if kind == "harvester" else ""
	e.plane = d.get("plane", false)
	e.ammo = int(d.get("ammo", 0))
	e.still_t = time
	if d.has("shield"): e.shield = d.shield.max
	e.infantry = d.get("infantry", false)
	e.naval = d.get("naval", false)
	e.mode = Pathfinder.AIR if d.get("air", false) else Pathfinder.WATER if e.naval else Pathfinder.LAND
	e.way = way_of(d, e.mode)
	e.speed = base_speed(e)
	e.dir = facing(owner)
	e.tdir = e.dir
	e.anim = randf() * 10
	_add(e)
	return e

## Mashina boshqa turga aylanadi (robot chiqdi yoki tushdi): HP ulushi, joyi, tajribasi va buyrug'i saqlanadi
func morph(e: Ent, kind: String) -> void:
	var f := e.hp / e.max_hp
	var sp: float = e.speed / e.def.speed
	e.kind = kind
	e.def = DB.units[kind]
	_common(e)
	e.hp = e.max_hp * f
	e.speed = e.def.speed * sp
	e.radius = e.def.radius
	e.way = way_of(e.def, e.mode)
	e.target = 0
	e.cool = 0.5
	e.cloaked = false
	e.dug = false
	e.dig = 0
	e.still_t = time
	e.vis_key = -1

## Tanlangan robotlar yaqin bo'sh mashinalarga taqsimlanadi. Nechta robot yo'lga chiqqanini qaytaradi
func board(units: Array[Ent], cars: Array[Ent], append := false) -> int:
	var n := 0
	var left := units.duplicate()
	for v in cars:
		var best: Ent = null
		for u: Ent in left:
			if Combat.can_board(u, v) and (best == null or U.hyp(u.x - v.x, u.y - v.y) < U.hyp(best.x - v.x, best.y - v.y)): best = u
		if best == null: continue
		left.erase(best)
		give(best, {type = "enter", target = v.id}, append)
		n += 1
	return n

# ---------- Suv: sayoz va chuqur ----------
const SHOAL := 1        # qirg'oqqa tegib turgan suv: yirik kemalar kirmaydi, suvosti kemasi ko'rinib qoladi
const WADE := 2         # shundan robot kecha oladigani. Tor daryoda (yonida chuqur suv yo'q) kechib bo'lmaydi: ko'priklar ahamiyati qoladi
const WADE_SLOW := 0.5

func _find_shoal() -> void:
	shoal.resize(W * H)
	for y in range(1, H - 1): for x in range(1, W - 1):
		var i := y * W + x
		if terrain[i] != U.Ter.WATER: continue
		for d: int in [-W - 1, -W, -W + 1, -1, 1, W - 1, W, W + 1]:
			if terrain[i + d] != U.Ter.WATER:
				shoal[i] = SHOAL
				break
	for y in range(1, H - 1): for x in range(1, W - 1):
		var i := y * W + x
		if shoal[i] == 0 or height[i] != 0: continue
		var bank := false
		for d: int in [-W, -1, 1, W]: bank = bank or terrain[i + d] < 2 and height[i + d] == 0
		if not bank: continue
		for d: int in [-W - 1, -W, -W + 1, -1, 1, W - 1, W, W + 1]:
			if terrain[i + d] == U.Ter.WATER and shoal[i + d] == 0:
				shoal[i] = WADE
				break

## Birlik turining yo'l qatlami
func way_of(d: Dictionary, mode: int) -> int:
	if not tide: return mode
	if d.get("infantry", false) and mode == Pathfinder.LAND: return Pathfinder.FOOT
	if mode == Pathfinder.WATER: return Pathfinder.SUB if d.get("sub", false) else Pathfinder.DEEP if big_ship(d) else mode
	return mode

static func big_ship(d: Dictionary) -> bool:
	return d.get("naval", false) and d.get("radius", 0) >= 15

## Birga yuradiganlarga umumiy qatlam: hammasi o'ta oladigani
static func _common_way(units: Array[Ent]) -> int:
	var w := units[0].way
	for u in units:
		if u.way == w or u.is_air(): continue
		if u.mode == Pathfinder.LAND: w = Pathfinder.LAND
		else: w = Pathfinder.DEEP if Pathfinder.DEEP in [u.way, w] else Pathfinder.WATER
	return w

## Suv kechayotgan robot
func wading(e: Ent) -> bool:
	if not tide or not e.is_unit or e.way != Pathfinder.FOOT: return false
	var i := tile_of(e.x, e.y)
	return shoal[i] > 0 and brg[i] == 0

func in_shoal(e: Ent) -> bool:
	return tide and shoal[tile_of(e.x, e.y)] > 0

## Ko'prik ostidagi suvosti kemasi
func under_bridge(e: Ent) -> bool:
	return e.way == Pathfinder.SUB and brg[tile_of(e.x, e.y)] > 0

# ---------- Harakat ----------
func tile_of(x: float, y: float) -> int:
	return floori(y / T) * W + floori(x / T)

const PATH_WORK := 500          # bir qadamda darhol qidiriladigan kataklar me'yori, ortig'i navbatga
const PATH_STEP := 1000         # navbat va to'xtab turgan uzoq qidiruvga bir qadamda ajratiladigani
const PATH_BIT := 300           # shundan bitta bo'lakda (kadrda) ko'pi bilan
var _path_q: Array[int] = []    # yo'li keyingi qadamlarga qoldirilgan birliklar
var ore_seen := {}              # ruda bo'lgan kataklar (chizish uchun: butun xaritani aylanmaslik)

## Buyruq yo'li. Katta xaritada butun guruh bir qadamda yo'l qidirsa, o'yin tutiladi: me'yordan oshgani navbatga qoladi
func route(u: Ent, px: float, py: float, how := FREE) -> void:
	if gen == 1 or u.mode == Pathfinder.AIR:
		set_path(u, px, py, _occupied(u) if how == DODGE else PackedByteArray())
		return
	if not _job.is_empty() and _job.u == u.id:
		if u.waiting and Vector2(px, py).distance_to(Vector2(_job.x, _job.y)) < T * 4:
			u.pi = 0
			u.path = PackedVector2Array([Vector2(_job.x, _job.y)])   # nishon ozgina siljidi: qidiruv davom etaveradi
			return
		_drop_job()
	_how.erase(u.id)
	u.pi = 0
	if path.work < PATH_WORK and _job.is_empty() and _path_q.is_empty() and _group_q.is_empty():
		_seek(u, px, py, how)
		if path.go(_job.q, PATH_WORK - path.work): _job_done()
		else:
			u.waiting = true
			u.path = PackedVector2Array([Vector2(px, py)])
		return
	u.path = PackedVector2Array([Vector2(px, py)])
	if how: _how[u.id] = how
	if not u.waiting or not _path_q.has(u.id): _path_q.append(u.id)
	u.waiting = true

# Uzoq qidiruv bitta kadrni to'xtatmasligi uchun bo'laklarga bo'linadi: `_job` — boshlangani (birlik yoki saf uchun)
enum { FREE, DODGE, CENTER }    # DODGE: tiqilgan birlik yonidagilarni ham aylanib o'tadi, CENTER: avval katagining markaziga qaytadi
var _job := {}
var _how := {}                  # navbatdagi birlikning FREE dan boshqa usuli
var _group_q: Array[Dictionary] = []   # umumiy yo'li hali qidirilmagan saflar

func _seek(u: Ent, px: float, py: float, how: int, again := 0) -> void:
	var avoid := _occupied(u) if how == DODGE else _parked(u)
	var gx := clampi(floori(px / T), 0, W - 1)
	var gy := clampi(floori(py / T), 0, H - 1)
	_job = {u = u.id, x = px, y = py, how = how, again = again, avoid = avoid,
		q = path.start(floori(u.x / T), floori(u.y / T), gx, gy, u.way, not u.infantry and u.radius >= 11, avoid)}

func _drop_job() -> void:
	path.drop(_job.q)
	_job = {}

func _job_done() -> void:
	var j := _job
	_job = {}
	# qidiruv davomida yo'l ustiga bino qurilgan bo'lsa, bir marta qaytadan
	var torn: bool = j.q.ver != bld_ver and j.again == 0 and j.q.path != null and not path._still_open(j.q.path, j.q.mode)
	if j.has("g"):
		if torn: _seek_group(j.g, 1)
		else: _group_done(j.g, j.q.path)
		return
	var u := get_ent(j.u)
	if u == null or u.dead: return
	if torn:
		_seek(u, j.x, j.y, j.how, 1)
		u.waiting = true
		u.path = PackedVector2Array([Vector2(j.x, j.y)])
		return
	_take_path(u, j.q.path, j.x, j.y, j.avoid)
	if j.how == CENTER:
		var c := tile_of(u.x, u.y)
		u.path.insert(0, Vector2((c % W) * T + T / 2.0, (c / W) * T + T / 2.0))

## Navbatdagi keyingi qidiruvni boshlaydi (saflar oldin). false: navbat bo'sh
func _next_job() -> bool:
	while not _group_q.is_empty():
		var g: Dictionary = _group_q.pop_front()
		if _group_waits(g):
			_seek_group(g)
			return true
	while not _path_q.is_empty():
		var u := get_ent(_path_q.pop_front())
		if u == null: continue
		var how: int = _how.get(u.id, FREE)
		_how.erase(u.id)
		if u.dead or not u.waiting: continue
		if u.path.is_empty():   # orada to'xtatilgan
			u.waiting = false
			continue
		_seek(u, u.path[-1].x, u.path[-1].y, how)
		return true
	return false

func _route_next() -> bool:
	if _job.is_empty() and not _next_job(): return false
	if not _job.has("g"):
		var u := get_ent(_job.u)
		if u == null or u.dead or not u.waiting or u.path.is_empty():
			if u != null: u.waiting = false
			_drop_job()
			return true
	if _job.q.done: _job_done()   # yo'lni tekislash ham ish: alohida bo'lakda
	else: path.go(_job.q, mini(PATH_BIT, PATH_STEP - path.work))
	return path.work < PATH_STEP

func set_path(u: Ent, px: float, py: float, avoid := PackedByteArray()) -> bool:
	u.waiting = false
	u.tight = 9999   # o'z yo'li: saf oralig'i majburlanmaydi
	var gx := clampi(floori(px / T), 0, W - 1)
	var gy := clampi(floori(py / T), 0, H - 1)
	u.pi = 0
	if u.mode == Pathfinder.AIR:
		if terrain[gy * W + gx] == U.Ter.EDGE:
			var n := path.nearest_free(gx, gy, gx, gy, 40, Pathfinder.AIR)
			if n.x >= 0:
				px = n.x * T + T / 2.0
				py = n.y * T + T / 2.0
		u.path = PackedVector2Array([Vector2(clampf(px, 4, W * T - 4), clampf(py, 4, H * T - 4))])
		return true
	if avoid.is_empty(): avoid = _parked(u)
	var p: Variant = path.find(floori(u.x / T), floori(u.y / T), gx, gy, u.way, not u.infantry and u.radius >= 11, avoid)
	return _take_path(u, p, px, py, avoid)

func _take_path(u: Ent, p: Variant, px: float, py: float, avoid: PackedByteArray) -> bool:
	u.waiting = false
	u.tight = 9999
	u.pi = 0
	if p == null:
		u.path = PackedVector2Array()
		return false
	var gx := clampi(floori(px / T), 0, W - 1)
	var gy := clampi(floori(py / T), 0, H - 1)
	var pts := PackedVector2Array()
	for i: int in p: pts.append(Vector2((i % W) * T + T / 2.0, (i / W) * T + T / 2.0))
	u.stuck_t = 0
	if pts.is_empty():
		# bo'sh yo'l: shu katakda turibdi yoki manzilga borib bo'lmaydi (u holda joyida qoladi)
		if tile_of(u.x, u.y) == gy * W + gx: pts.append(Vector2(px, py))
	elif tile_of(pts[-1].x, pts[-1].y) == gy * W + gx:
		pts[-1] = Vector2(px, py)   # oxirgi nuqta aniq maqsad
	u.path = path.smooth(Vector2(u.x, u.y), pts, 3.0 if u.infantry else u.radius * 0.6, u.way, avoid)
	return true

var _park := PackedByteArray()
var _park_t := -9.0

## Yo'li bor, lekin to'xtab otishayotgan birlik: boshqalar uchun turgan to'siq
func _fights(v: Ent) -> bool:
	return v.target != 0 and absf(v.x - v.lx) + absf(v.y - v.ly) < 0.2

## Turgan birliklar egallagan kataklar: yo'l ularni boshidanoq aylanib o'tadi (0.5 soniyada bir yangilanadi)
func _park_map(skip := {}) -> PackedByteArray:
	var m := PackedByteArray()
	m.resize(W * H)
	for v in entities: if v.is_unit and not v.dead and not v.is_air() and (not v.moving() or _fights(v)) and not skip.has(v): m[tile_of(v.x, v.y)] = 1
	return m

## Shu birlik uchun: yonidagilar hisobga olinmaydi (ular ham hozir buyruq olayotgan bo'lishi mumkin)
func _parked(u: Ent) -> PackedByteArray:
	if absf(time - _park_t) > 0.5:
		_park_t = time
		_park = _park_map()
	var m := _park
	var cx := floori(u.x / T)
	var cy := floori(u.y / T)
	for y in range(maxi(0, cy - 3), mini(H, cy + 4)):
		for x in range(maxi(0, cx - 3), mini(W, cx + 4)): if m[y * W + x]: m[y * W + x] = 0
	return m

## Yaqindagi to'xtab turgan birliklar egallagan kataklar
func _occupied(u: Ent) -> PackedByteArray:
	var m := PackedByteArray()
	m.resize(W * H)
	for v in entities:
		if not v.is_unit or v.dead or v == u or v.is_air() != u.is_air() or v.moving() and not _fights(v): continue
		if absf(v.x - u.x) > T * 8 or absf(v.y - u.y) > T * 8: continue
		m[tile_of(v.x, v.y)] = 1
	return m

## Yaxshilash va koloniya bilan hisoblangan doimiy tezlik
func base_speed(e: Ent) -> float:
	var p := players[e.owner]
	var v: float = e.def.speed
	if not e.infantry: v *= p.up("engine")
	return v * p.perks.speed if p.perks.has("speed") and Support.rushes(e) else v

func speed_mult(u: Ent) -> float:
	if u.frozen_t > time: return 0.0
	var k := 1.0 - u.slow_k if u.slow_t > time else 1.0
	if Support.active(self, players[u.owner], "rush") and Support.rushes(u): k *= Support.info(players[u.owner]).k
	if u.mode != Pathfinder.LAND: return k
	if ramp[tile_of(u.x, u.y)]: k *= 0.75
	if wading(u): k *= WADE_SLOW
	return k * CRATER_SLOW if not u.infantry and in_crater(u.x, u.y) else k

func _arrive(u: Ent) -> bool:
	u.path = PackedVector2Array()
	u.stuck_n = 0
	u.last = Vector2.INF
	u.mark = Vector2.INF
	u.jam = 0
	u.best_d = INF
	return true

## Yurishga harakat qilib, siljimayaptimi: joyida tebranib yoki aylanib turgan birlik ham tiqilgan hisoblanadi
func _no_progress(u: Ent, step: float, dt: float) -> bool:
	u.jam = maxf(0, u.jam - dt * 0.5)
	if u.mark == Vector2.INF:
		u.mark = Vector2(u.x, u.y)
		u.run = 0
		u.run_t = 0
		return false
	u.run += step
	u.run_t += dt
	if u.run_t < 1.0: return false
	var bad := u.run > 10 and u.mark.distance_to(Vector2(u.x, u.y)) < u.run * 0.25
	u.mark = Vector2.INF
	return bad

const CORNER := 22.0

## true — manzilga yetdi
func move_along(u: Ent, dt: float) -> bool:
	if u.waiting and not u.path.is_empty(): return false
	if u.pi >= u.path.size(): return _arrive(u)
	var wp := u.path[u.pi]
	var dx := wp.x - u.x
	var dy := wp.y - u.y
	var dist := U.hyp(dx, dy)
	var ang := atan2(dy, dx) if dist > 0.001 else u.dir
	var full := (minf(u.speed, u.pace) if u.pace > 0 else u.speed) * speed_mult(u)
	var sp := full
	if u.infantry: u.dir = ang
	else:
		var diff := absf(U.ang_diff(u.dir, ang))
		u.dir = U.turn(u.dir, ang, 5 * dt)
		if diff > 1.3: sp *= 0.25
		if not u.has_turret or u.target == 0: u.tdir = U.turn(u.tdir, u.dir, 6 * dt)
	var step := sp * dt
	u.anim += dt * sp * 0.15
	# Tiqilib qolish: oldinga qarab turib ham deyarli siljimasa
	if u.last != Vector2.INF and u.mode != Pathfinder.AIR and sp >= full * 0.9:
		if U.hyp(u.x - u.last.x, u.y - u.last.y) < step * 0.3: u.stuck_t += dt
		else: u.stuck_t = maxf(0, u.stuck_t - dt * 0.5)
		if u.stuck_t > 1.1 or _no_progress(u, step, dt):
			var goal := u.path[-1]
			u.stuck_n += 1
			u.stuck_t = 0
			u.last = Vector2.INF
			if U.hyp(goal.x - u.x, goal.y - u.y) < T * (1.2 + u.stuck_n * 0.4): return _arrive(u)
			route(u, goal.x, goal.y, DODGE)
			return false
	# Olomon ichida nuqtaga aniq yetolmay tebranib turgan birlik yetib kelgan hisoblanadi
	if u.pi == u.path.size() - 1 and dist < T * 1.5:
		if dist < u.best_d - 0.5:
			u.best_d = dist
			u.best_t = 0
		else:
			u.best_t += dt
			if u.best_t > 1.1: return _arrive(u)
	else:
		u.best_d = INF
		u.best_t = 0
	u.last = Vector2(u.x, u.y)
	if u.mode != Pathfinder.AIR:
		var la := minf(dist, T * 0.8) / maxf(dist, 0.001)
		if bld[tile_of(wp.x, wp.y)] or bld[tile_of(u.x + dx * la, u.y + dy * la)]:
			route(u, u.path[-1].x, u.path[-1].y)
			return false
	# burchakni yumaloq oladi: oraliq nuqtaga yaqinlashganda keyingisi ochiq ko'rinsa, o'shanga buriladi
	if dist < CORNER and dist > step and u.pi + 1 < u.path.size() and u.mode != Pathfinder.AIR and path.clear_line(Vector2(u.x, u.y), u.path[u.pi + 1], 3.0 if u.infantry else u.radius * 0.6, u.way):
		u.pi += 1
		return false
	if dist <= step:
		u.x = wp.x; u.y = wp.y
		u.pi += 1
		if u.pi >= u.path.size(): return _arrive(u)
	else:
		var nx := u.x + dx / dist * step
		var ny := u.y + dy / dist * step
		var here := tile_of(u.x, u.y)
		var next := tile_of(nx, ny)
		if u.mode != Pathfinder.AIR and next != here and path.passable(here, u.way) and not (path.passable(next, u.way) and path.step_ok(here, next, u.way)):
			# jarlikdan ham sakramasin (yopiq pastlikka tushib qolmaydi)
			# itarilgan birlik burchakni kesib o'tmasin: katak markazidan qayta yo'l
			if gen == 1:
				set_path(u, u.path[-1].x, u.path[-1].y)
				u.path.insert(0, Vector2((here % W) * T + T / 2.0, (here / W) * T + T / 2.0))
			else: route(u, u.path[-1].x, u.path[-1].y, CENTER)
			return false
		u.x = nx
		u.y = ny
	return false

## via: saf uchun tayyor yo'l (bo'sh bo'lsa, birlik yo'lni o'zi qidiradi)
func order_move(u: Ent, px: float, py: float, attack := false, via := PackedVector2Array()) -> void:
	u.target = 0
	u.tries = 0
	u.stuck_n = 0
	if u.kind == "harvester": u.hs = "idle"
	u.order = "amove" if attack else "move"
	u.ox = px; u.oy = py
	u.pace = 0
	u.form = 0
	if via.is_empty(): route(u, px, py)
	else:
		u.waiting = false
		u.pi = 0
		u.stuck_t = 0
		u.path = via

func order_attack(u: Ent, t: Ent) -> void:
	if u.weapon.is_empty() or not Combat.can_hit(u.weapon, t):
		order_move(u, t.x, t.y)
		return
	u.order = "attack"
	u.form = 0
	u.otarget = t.id
	u.target = t.id
	u.clear_path()
	u.repath_t = 0

func order_stop(u: Ent) -> void:
	u.queue.clear()
	u.patrol = false
	go_idle(u)
	if u.kind == "harvester": u.hs = "idle"

## Androidlar o'rnashadi, artilleriya o'tiradi; hammasi o'rnashgan bo'lsa, turadi. Nechta birlikka tegishli bo'lganini qaytaradi
## `D` shu tanlovda nima qiladi (bitta tugma, foydalanuvchi qarori): "deploy" — shtab joylashadi, "board" — robot bo'sh mashinaga chiqadi,
## "dig" — o'rnashadi yoki turadi, "unload" — robotlar mashinadan tushadi (faqat boshqa ish bo'lmasa: bexosdan tushib qolmasin)
static func special(units: Array) -> String:
	if units.any(func(u: Ent) -> bool: return u.kind == "mcv"): return "deploy"
	# har tur va holatdan bittasi yetadi: katta guruhda hamma juftlik tekshirilmaydi
	var uniq := {}
	for u: Ent in units: uniq[[u.kind, u.garrison.is_empty(), u.owner, u.dug]] = u
	var some := uniq.values()
	if some.any(func(v: Ent) -> bool: return some.any(func(u: Ent) -> bool: return not u.dug and Combat.can_board(u, v))): return "board"
	if some.any(func(u: Ent) -> bool: return u.def.has("dig")): return "dig"
	return "unload" if some.any(func(v: Ent) -> bool: return not v.garrison.is_empty()) else ""

func dig_in(units: Array[Ent]) -> int:
	var list := units.filter(func(u: Ent) -> bool: return u.def.has("dig") and not u.dead and not wading(u))
	var on := list.any(func(u: Ent) -> bool: return not u.dug)
	for u: Ent in list:
		if u.dug == on: continue
		order_stop(u)
		u.dug = on
		sound("brace", u.x, u.y)
	return list.size()

func go_idle(u: Ent) -> void:
	u.order = "idle"
	u.target = 0
	u.gx = u.x; u.gy = u.y
	_arrive(u)

## Muhandis: binoni egallash yoki ta'mirlash; piyoda: binoga kirish
func order_enter(u: Ent, b: Ent) -> void:
	u.order = "capture" if u.flag("engineer") and not b.is_unit else "enter"
	u.form = 0
	u.otarget = b.id
	u.target = 0
	u.clear_path()
	u.repath_t = 0

func order_harvest(u: Ent, tile: int) -> void:
	u.order = "idle"
	u.pref_tile = tile
	u.hs = "seek"
	u.clear_path()

func order_return(u: Ent, ref: Ent) -> void:
	u.order = "idle"
	u.ref_id = ref.id
	u.hs = "return"
	u.clear_path()

# ---------- Buyruqlar navbati ----------
## O'yinchi buyrug'i. append: navbat oxiriga (Shift), aks holda avvalgilari bekor bo'ladi
func give(u: Ent, q: Dictionary, append := false) -> void:
	if append and not u.patrol and (u.order != "idle" or not u.queue.is_empty()):
		if u.queue.size() < 20: u.queue.append(q)
		return
	u.queue.clear()
	u.patrol = false
	_execute(u, q)

## Birlik bo'shaganda chaqiriladi (Combat.update_unit)
func next_order(u: Ent) -> void:
	while not u.queue.is_empty():
		var q: Dictionary = u.queue.pop_front()
		if u.patrol: u.queue.append(q)
		if _execute(u, q): return

## false: nishon yo'qolgan, navbatdagi buyruqqa o'tiladi
func _execute(u: Ent, q: Dictionary) -> bool:
	if q.type == "move" or q.type == "amove":
		# saf yo'li faqat hisoblangan joyidan boshlansa yaroqli
		var lane: PackedVector2Array = q.get("via", PackedVector2Array())
		if not lane.is_empty() and Vector2(u.x, u.y).distance_to(q.src) > T: lane = PackedVector2Array()
		var hold := _group_alive(q.get("wait", 0))   # safning umumiy yo'li hali qidirilyapti
		order_move(u, q.x, q.y, q.type == "amove", PackedVector2Array([Vector2(q.x, q.y)]) if hold else lane)
		if hold:
			u.waiting = true
			_path_q.erase(u.id)
		u.pace = q.get("pace", 0.0)
		u.form = q.get("form", 0)
		u.gap = q.get("gap", 0.0)
		u.tight = q.get("tight", -1) if not lane.is_empty() else 9999
		return true
	if q.type == "harvest":
		u.queue.clear()   # yig'uvchi bundan keyin o'zi ishlayveradi
		order_harvest(u, q.target)
		return true
	var t := get_ent(q.target)
	if t == null or t.dead: return false
	match q.type:
		"attack": order_attack(u, t)
		"enter": order_enter(u, t)
		"return":
			u.queue.clear()
			order_return(u, t)
	return true

## Birlik navbatdagi buyruqlardan keyin turadigan joy
func _last_pos(u: Ent) -> Vector2:
	for i in range(u.queue.size() - 1, -1, -1): if u.queue[i].has("x"): return Vector2(u.queue[i].x, u.queue[i].y)
	return Vector2(u.ox, u.oy) if u.order == "move" or u.order == "amove" else Vector2(u.x, u.y)

## Guruh buyrug'i: yurish yo'nalishiga qaragan saf (texnika oldinda, piyoda ortida, uzoqqa otadigan va qurolsizlar orqada).
## march: hamma bir vaqtda yetib boradigan tezlikda yuradi. patrol: hozirgi joy bilan nuqta orasida aylanma qo'riqlash.
func order_group(units: Array[Ent], wx: float, wy: float, attack := false, append := false, patrol := false, march := true) -> void:
	for mode: int in [Pathfinder.LAND, Pathfinder.WATER, Pathfinder.AIR]:
		var list := units.filter(func(u: Ent) -> bool: return u.mode == mode)
		if not list.is_empty(): _order_formation(list, Vector2(wx, wy), attack, append, patrol, march)

static func _role(u: Ent) -> int:
	if u.weapon.is_empty(): return 3
	return 2 if u.weapon.range >= 7 else 1 if u.infantry else 0

## Qator oralig'i: eng yirik birlikka qarab, rasmlar bir-biriga tegmaydigan masofa
static func _row_gap(row: Array) -> float:
	var r := 0.0
	for u: Ent in row: r = maxf(r, u.radius)
	return r * 2 + 22

func _order_formation(units: Array[Ent], goal: Vector2, attack: bool, append: bool, patrol: bool, march: bool) -> void:
	var n := units.size()
	var from := {}
	var center := Vector2.ZERO
	for u in units:
		from[u] = _last_pos(u) if append else Vector2(u.x, u.y)
		center += from[u] / n
	var fwd := (goal - center).normalized()
	if fwd == Vector2.ZERO: fwd = Vector2.RIGHT
	var lat := fwd.orthogonal()
	var sorted := units.duplicate()
	sorted.sort_custom(func(a: Ent, b: Ent) -> bool:
		var ra := _role(a)
		var rb := _role(b)
		if ra != rb: return ra < rb
		var fa: float = from[a].dot(fwd)
		var fb: float = from[b].dot(fwd)
		return a.id < b.id if absf(fa - fb) < 4 else fa > fb)
	var cols := mini(8, ceili(sqrt(n)))
	var rows := ceili(float(n) / cols)
	# joylar saf markaziga nisbatan: x — yon, y — old tomon
	var off := {}
	var gap := {}
	var depth := 0.0
	var prev := 0.0
	for r in rows:
		var row := sorted.slice(r * cols, (r + 1) * cols)
		# qatorda yonma-yon tartib saqlanadi: yo'llar kesishmaydi
		row.sort_custom(func(a: Ent, b: Ent) -> bool: return from[a].dot(lat) < from[b].dot(lat))
		var g := _row_gap(row)
		if r > 0: depth += (prev + g) / 2
		prev = g
		for i in row.size():
			off[row[i]] = Vector2((i - (row.size() - 1) / 2.0) * g, -depth)
			gap[row[i]] = g
	for u in units: off[u].y += depth / 2
	var slot := _fit_slots(units, goal, fwd, lat, off, gap)
	var id := (hash([time, units[0].id, goal]) & 0x3fffffff) + 1 if march and n > 1 else 0
	var via := {}
	var tight := {}
	var group := {}
	if id and units[0].mode != Pathfinder.AIR:
		group = {id = id, units = units, goal = goal, from = from, off = off, slot = slot, orders = {}, homes = {}, append = append}
		_lead(group, center)
		if gen == 1 or (_job.is_empty() and _group_q.is_empty() and path.work < PATH_WORK):
			_seek_group(group)
			if path.go(_job.q, W * H * 8 if gen == 1 else PATH_WORK):
				via = _lanes(group, _job.q.path, tight)
				_job = {}
				group = {}
		else: _group_q.append(group)
	var orders := {}
	for u in units:
		var q := {type = "amove" if attack or patrol else "move", x = slot[u].x, y = slot[u].y, pace = 0.0, form = id, gap = gap[u], tight = tight.get(u, -1)}
		if via.has(u):
			q.via = via[u]
			q.src = from[u]
		orders[u] = q
		if not group.is_empty():
			q.wait = id
			group.orders[u] = q
		if not patrol: give(u, q, append)
		elif append and u.patrol: u.queue.append(q)
		else:
			var home := {type = "amove", x = u.x, y = u.y, pace = 0.0, form = id, gap = gap[u]}
			if via.has(u):
				home.merge(_way_back({from = from, slot = slot}, u, via[u], tight.has(u)))
			if not group.is_empty(): group.homes[u] = home
			u.queue.assign([q, home])
			u.patrol = true
			next_order(u)
	if id: _hold_forms()

## Saf joylari: to'siq ustiga yoki jar orqasiga tushgani yaqindagi bo'sh joyga ko'chadi, oraliq saqlanadi
func _fit_slots(units: Array[Ent], goal: Vector2, fwd: Vector2, lat: Vector2, off: Dictionary, gap: Dictionary) -> Dictionary:
	var mode := _common_way(units)
	var out := {}
	var free := func(p: Vector2) -> bool: return p.x > 4 and p.y > 4 and p.x < W * T - 4 and p.y < H * T - 4 and path.passable(tile_of(p.x, p.y), mode)
	var open: bool = free.call(goal)
	var good := func(p: Vector2) -> bool: return free.call(p) and (not open or path.clear_line(goal, p, 3, mode, true))
	var left: Array[Ent] = []
	for u in units:
		var p: Vector2 = goal + lat * off[u].x + fwd * off[u].y
		if mode == Pathfinder.AIR or good.call(p): out[u] = p
		else: left.append(u)
	var taken := PackedVector2Array(out.values())
	# nomzod joylar har oraliq uchun bir marta tuziladi; band yoki yaroqsiz bo'lgani ro'yxatdan butunlay chiqadi,
	# shuning uchun katta guruhda ham har birlik faqat qolgan joylarni ko'radi
	var spots := {}   # oraliq -> [joylar, halqasi]
	var known := {}   # joy yaroqlimi: bir marta tekshiriladi
	for u in left:
		var g: float = gap[u]
		var near := g * 0.9 * g * 0.9
		if not spots.has(g):
			var at := PackedVector2Array()
			var rings := PackedInt32Array()
			for ring in range(1, 15):
				for k in 12:
					var c: Vector2 = goal + Vector2.from_angle(k * TAU / 12 + ring * 0.26) * ring * g * 0.5
					var busy := false
					for o in taken:
						if o.distance_squared_to(c) < near:
							busy = true
							break
					if busy: continue
					at.append(c)
					rings.append(ring)
			spots[g] = [at, rings]
		var p: Vector2 = goal + lat * off[u].x + fwd * off[u].y
		var best := Vector2.INF
		var best_d := INF
		var at: PackedVector2Array = spots[g][0]
		var rings: PackedInt32Array = spots[g][1]
		var last := 0
		for k in at.size():
			if rings[k] != last:
				if best_d < INF and rings[k] > 5: break   # 5-halqagacha hammasi ko'riladi, keyin birinchi topilgani yetadi
				last = rings[k]
			var c := at[k]
			var d := c.distance_squared_to(p)
			if d >= best_d or known.get(c) == false: continue
			if not known.has(c): known[c] = good.call(c)
			if known[c]:
				best = c
				best_d = d
		if best_d == INF:   # yaqinda bo'sh joy qolmadi: o'z joyiga boradi, yo'l topish eng yaqin joyga olib boradi
			out[u] = p
			best = p
		out[u] = best
		taken.append(best)
		for q: float in spots:
			var was: Array = spots[q]
			var keep := PackedVector2Array()
			var keep_r := PackedInt32Array()
			var r2 := q * 0.9 * q * 0.9
			for k in was[0].size():
				if was[0][k].distance_squared_to(best) < r2 or known.get(was[0][k]) == false: continue
				keep.append(was[0][k])
				keep_r.append(was[1][k])
			if keep.size() < was[0].size(): spots[q] = [keep, keep_r]
	return out

## Umumiy yo'l qaysi birlikdan qidiriladi
func _lead(g: Dictionary, center: Vector2) -> void:
	g.lead = g.units[0]
	g.wide = false
	for u: Ent in g.units:
		if g.from[u].distance_squared_to(center) < g.from[g.lead].distance_squared_to(center): g.lead = u
		g.wide = g.wide or (not u.infantry and u.radius >= 11)

func _seek_group(g: Dictionary, again := 0) -> void:
	var at: Vector2 = g.from[g.lead]
	g.park = _park_map(g.from)
	_job = {u = 0, g = g, again = again, q = path.start(floori(at.x / T), floori(at.y / T), floori(g.goal.x / T), floori(g.goal.y / T), _common_way(g.units), g.wide, g.park)}

func _group_alive(id: int) -> bool:
	if id == 0: return false
	return (_job.has("g") and _job.g.id == id) or _group_q.any(func(g: Dictionary) -> bool: return g.id == id)

## Shu saf buyrug'ini hali kutayotgan yoki navbatida turgan birlik bormi
func _group_waits(g: Dictionary) -> bool:
	return g.units.any(func(u: Ent) -> bool: return not u.dead and ((u.waiting and u.form == g.id) or g.orders[u] in u.queue))

## Saf yo'li topildi: kutib turganlar yo'lga chiqadi, navbatdagi buyruqlarga yo'lak yoziladi
func _group_done(g: Dictionary, found: Variant) -> void:
	var tight := {}
	var via := _lanes(g, found, tight)
	for u: Ent in g.units:
		var q: Dictionary = g.orders[u]
		q.erase("wait")
		if via.has(u):
			q.via = via[u]
			q.src = g.from[u]
			q.tight = tight.get(u, -1)
			if g.homes.has(u): g.homes[u].merge(_way_back(g, u, via[u], tight.has(u)), true)
		if u.dead or not u.waiting or u.form != g.id or u.path.is_empty() or u.path[-1] != Vector2(q.x, q.y): continue
		u.waiting = false
		if via.has(u) and Vector2(u.x, u.y).distance_to(q.src) <= T:
			u.pi = 0
			u.stuck_t = 0
			u.path = via[u]
			u.tight = q.tight
		else:
			route(u, q.x, q.y)
			u.tight = 9999
	_hold_forms()

static func _way_back(g: Dictionary, u: Ent, lane: PackedVector2Array, narrow: bool) -> Dictionary:
	var back := lane.slice(0, -1)
	back.reverse()
	back.append(g.from[u])
	return {via = back, src = g.slot[u], tight = 9999 if narrow else -1}

## Umumiy yo'l bir marta qidiriladi, har birlik unga o'z yon oralig'ida parallel yuradi. Tor joyda oraliq yarmiga yoki nolga siqiladi (tight: shunday oxirgi nuqta).
## Yo'li to'siqqa tushgan birlik lug'atga kirmaydi: u yo'lni o'zi qidiradi
func _lanes(g: Dictionary, found: Variant, tight: Dictionary) -> Dictionary:
	var out := {}
	if found == null or found.is_empty(): return out
	var units: Array[Ent] = g.units
	var goal: Vector2 = g.goal
	var from: Dictionary = g.from
	var off: Dictionary = g.off
	var slot: Dictionary = g.slot
	var lead: Ent = g.lead
	var at: Vector2 = from[lead]
	var park: PackedByteArray = g.park
	var mode := _common_way(units)
	var pts := PackedVector2Array()
	for i: int in found: pts.append(Vector2(i % W, i / W) * T + Vector2(T, T) / 2)
	if tile_of(goal.x, goal.y) != tile_of(pts[-1].x, pts[-1].y): return out
	pts[-1] = goal
	pts = path.smooth(at, pts, lead.radius, mode, park)
	pts.insert(0, at)
	# saf yo'l boshida tuziladi: birinchi bo'lakka qo'shimcha nuqta
	var first := pts[0].distance_to(pts[1])
	if first > T * 5: pts.insert(1, pts[0].move_toward(pts[1], minf(first * 0.4, T * 4)))
	var tried := 0
	for u in units:
		# yo'lakka sig'maydigan ulkan guruh: qolganlari ham yo'lni o'zi qidiradi (navbat bilan, qadamlarga bo'lib)
		tried += 1
		if tried > 24 and out.size() * 4 < tried: break
		var lane := PackedVector2Array()
		var cur: Vector2 = from[u]
		var fine := true
		for i in range(1, pts.size()):
			var a := (pts[i] - pts[i - 1]).normalized()
			var b := (pts[i + 1] - pts[i]).normalized() if i + 1 < pts.size() else a
			var h := (a + b).normalized() if a.dot(b) > -0.9 else a
			var next := Vector2.INF
			if i == pts.size() - 1:
				if path.clear_line(cur, slot[u], u.radius * 0.6, mode): next = slot[u]
			else:
				for k: float in [1.0, 0.5, 0.0]:
					var p: Vector2 = pts[i] + h.orthogonal() * off[u].x * k
					if p.x < 0 or p.y < 0 or p.x >= W * T or p.y >= H * T or not (k == 0 and cur == pts[i - 1]) and not path.clear_line(cur, p, u.radius * 0.6, mode): continue   # umumiy yo'lning o'zi doim ochiq
					next = p
					if k < 1: tight[u] = i
					break
			if next == Vector2.INF:
				fine = false
				break
			lane.append(next)
			cur = next
		if fine: out[u] = lane
	return out

## Saf shakli: hammaning qolgan yo'li teng bo'lishi kerak. Oldinga ketgani sekinlaydi, orqada qolgani o'z tezligida yetib oladi.
## Jangdagi, tiqilib qolgan va juda uzoqdagi birliklar kutilmaydi
var _form_t := 0.0
func _hold_forms() -> void:
	var g := {}
	for u in entities:
		if u.form == 0 or not u.is_unit or u.dead or u.waiting or u.target or not u.moving() or (u.order != "move" and u.order != "amove"): continue
		if not g.has(u.form): g[u.form] = []
		g[u.form].append(u)
	for f: int in g:
		var rem := {}
		for u: Ent in g[f]:
			var d := 0.0
			var p := Vector2(u.x, u.y)
			for i in range(u.pi, u.path.size()):
				d += p.distance_to(u.path[i])
				p = u.path[i]
			rem[u] = d
		var all := rem.values()
		all.sort()
		var far: float = all[all.size() / 2] + T * 6
		var last := 0.0
		var base := INF
		for u: Ent in rem:
			# qurolsizlar safni sekinlashtirmaydi va kutilmaydi
			if u.weapon.is_empty() and g[f].any(func(v: Ent) -> bool: return not v.weapon.is_empty()): continue
			base = minf(base, u.speed)
			if rem[u] <= far and u.stuck_n == 0: last = maxf(last, rem[u])
		var mid: float = all[all.size() / 2]
		for u: Ent in rem:
			var ahead := maxf(0, last - rem[u]) / T
			var k: float = 1 + (rem[u] - mid) / T if rem[u] > mid + 2 else clampf(1 - ahead * 0.6, 0.55 if u.pi <= u.tight else 0.15, 1)
			u.pace = minf(u.speed, base * k)

func _try_shift(u: Ent, dx: float, dy: float) -> void:
	if u.dug: return   # qalqon ortida: itarib bo'lmaydi
	var nx := u.x + dx
	var ny := u.y + dy
	if nx < 0 or ny < 0 or nx >= W * T or ny >= H * T: return
	var ni := tile_of(nx, ny)
	if not path.passable(ni, u.way): return
	var ci := tile_of(u.x, u.y)
	if ci != ni and not path.step_ok(ci, ni, u.way): return
	u.x = nx; u.y = ny

func _near_goal(m: Ent) -> bool:
	return m.moving() and U.hyp(m.path[-1].x - m.x, m.path[-1].y - m.y) < T * 2.5

## Yo'liga bino qurilgan birliklar uni yetib borib emas, darhol aylanib o'tadi
var _torn: Array[Rect2] = []
func _mend_paths() -> void:
	var box := _torn[0]
	for q in _torn: box = box.merge(q)
	for u in entities:
		if not u.is_unit or u.dead or u.waiting or u.is_air() or not u.moving(): continue
		var a := Vector2(u.x, u.y)
		var hit := false
		for i in range(u.pi, u.path.size()):
			var b := u.path[i]
			if Rect2(a, Vector2.ZERO).expand(b).intersects(box, true):
				for q in _torn: hit = hit or _crosses(q, a, b)
			if hit: break
			a = b
		if hit: route(u, u.path[-1].x, u.path[-1].y)
	_torn.clear()

static func _crosses(q: Rect2, a: Vector2, b: Vector2) -> bool:
	if q.has_point(a) or q.has_point(b): return true
	var c := [q.position, q.position + Vector2(q.size.x, 0), q.end, q.position + Vector2(0, q.size.y)]
	for i in 4: if Geometry2D.segment_intersects_segment(a, b, c[i], c[(i + 1) % 4]) != null: return true
	return false

const YIELD := 0.15       # yo'lini shuncha vaqt to'sib turgan o'z birligimiz chetlanadi
var _yields := 0          # shu qadamda chetlanganlar: ulkan to'dada ham ish me'yorida

## Bo'sh turgan o'z birligimiz m ga yo'l beradi: yonidagi eng yaqin bo'sh joyga bir qadam chetlanadi.
## Joyida turish buyrug'i olgan, o'rnashgan, jang qilayotgan, yashiringan va ish bilan band birlik qimirlamaydi
func _step_aside(v: Ent, m: Ent, hd: Vector2) -> void:
	if v.owner != m.owner or v.order != "idle" or v.target or v.stance == Ent.HOLD or v.dug or v.dig > 0 or v.cloaked or v.waiting or time < v.aside_t or v.frozen_t > time or _yields >= 4: return
	if v.kind == "harvester" and v.hs != "idle" or v.def.has("ambush"): return
	_yields += 1
	v.aside_t = time + 0.6
	var here := Vector2(v.x, v.y)
	var side := hd.orthogonal()
	var off := (here - Vector2(m.x, m.y)).dot(side)
	var need := (v.radius + m.radius) * 0.85 + 3
	var best := Vector2.INF
	var cost := INF
	for i in 12:
		var dir := Vector2.from_angle(i * TAU / 12)
		for far: float in [0.8, 1.4, 2.2]:
			var p := here + dir * far * T
			if absf((p - Vector2(m.x, m.y)).dot(side)) < need: continue
			var c := far + (0.5 if signf(dir.dot(side)) != signf(off) else 0.0) + maxf(0, -dir.dot(hd)) * 0.6
			if c >= cost or p.x < T or p.y < T or p.x > (W - 1) * T or p.y > (H - 1) * T: continue
			if not path.passable(tile_of(p.x, p.y), v.way) or not path.clear_line(here, p, v.radius * 0.5, v.way): continue
			var free := true
			for cell in near(p.x, p.y, 48):
				for w: Ent in cell: if w.is_unit and not w.dead and w != v and w != m and w.mode == v.mode and p.distance_to(Vector2(w.x, w.y)) < (w.radius + v.radius) * 0.75: free = false
				if not free: break
			if free:
				best = p
				cost = c
	if best == Vector2.INF: return
	order_move(v, best.x, best.y, false, PackedVector2Array([best]))
	v.aside_t = time + 1.5

func _heading(u: Ent) -> Vector2:
	return (u.path[mini(u.pi, u.path.size() - 1)] - Vector2(u.x, u.y)).normalized()

## Qarama-qarshi kelayotganlar bir-biriga urilmay, oldindan o'ng tomonidan o'tib ketadi
func _pass_by(u: Ent, v: Ent) -> void:
	if u.waiting or v.waiting or _fights(u) or _fights(v): return
	var a := _heading(u)
	var b := _heading(v)
	if a.dot(b) > -0.35: return
	var to := Vector2(v.x - u.x, v.y - u.y)
	if to.dot(a) <= 0 or absf(to.dot(a.orthogonal())) > (u.radius + v.radius) * 0.85: return
	var k := minf(u.speed, v.speed) * U.TICK * 0.45
	_try_shift(u, -a.y * k, a.x * k)
	_try_shift(v, -b.y * k, b.x * k)

## Birliklar bir-birining ustiga chiqmaydi
func separate() -> void:
	_yields = 0
	# 48 pikselli kataklar; har juftlik bir marta ko'riladi (o'z katagi va oldindagi to'rttasi)
	var cols := W * U.TILE / 48 + 3
	var grid := {}
	for e in entities:
		if not e.is_unit or e.dead: continue
		var k := (int(e.y / 48) + 1) * cols + int(e.x / 48) + 1
		if grid.has(k): grid[k].append(e)
		else: grid[k] = [e]
	var ahead := PackedInt32Array([1, cols - 1, cols, cols + 1])
	for k: int in grid:
		var cell: Array = grid[k]
		var n := cell.size()
		var rest := cell
		for o in ahead: if grid.has(k + o): rest = rest + grid[k + o]
		if rest.size() < 2: continue
		for i in n:
			var u: Ent = cell[i]
			var ux := u.x
			var uy := u.y
			var ur := u.radius
			var form := u.form
			for j in range(i + 1, rest.size()):
				var v: Ent = rest[j]
				var lim := (ur + v.radius) * 0.8
				if form and form == v.form: lim = maxf(lim, (u.gap + v.gap) * 0.46)
				var wide := (ur + v.radius) * 1.7
				if absf(v.x - ux) < wide and absf(v.y - uy) < wide and v.mode == u.mode and v.mode != Pathfinder.AIR and gen != 1 and u.moving() and v.moving() and (form == 0 or form != v.form):
					_pass_by(u, v)
					ux = u.x
					uy = u.y
				if absf(v.x - ux) < lim and absf(v.y - uy) < lim and v.mode == u.mode:
					if u.id < v.id: _separate_pair(u, v)
					else: _separate_pair(v, u)
					ux = u.x
					uy = u.y

func _separate_pair(u: Ent, v: Ent) -> void:
	var dx := v.x - u.x
	var dy := v.y - u.y
	var d := U.hyp(dx, dy)
	var sum := u.radius + v.radius
	var min_d := sum * 0.8
	if d >= min_d:
		# bir safdagilar o'z oralig'ini saqlaydi; jangda va tor joyda oddiy qoida yetadi
		if u.form == 0 or u.form != v.form or u.target or v.target or u.pi <= u.tight or v.pi <= v.tight: return
		var want := (u.gap + v.gap) * 0.46
		if d >= want or not (u.moving() and v.moving()): return
		var far := minf(want - d, 0.5) * 0.5 / d
		_try_shift(u, -dx * far, -dy * far)
		_try_shift(v, dx * far, dy * far)
		return
	if d < 0.01:
		dx = randf() - 0.5
		dy = randf() - 0.5
		d = maxf(0.001, U.hyp(dx, dy))
	var push := min_d - d
	var nx := dx / d
	var ny := dy / d
	var mu := u.moving()
	var mv := v.moving()
	if mu != mv and not (u.owner == v.owner and _near_goal(u if mu else v)):
		# faqat harakatdagisi chetga suriladi va yon tomonga sirpanib aylanib o'tadi
		var m := u if mu else v
		var sgn := -1.0 if mu else 1.0
		var px := nx * sgn
		var py := ny * sgn
		var wp := m.path[mini(m.pi, m.path.size() - 1)]
		var hd := (wp - Vector2(m.x, m.y)).normalized()
		var sx := -hd.y
		var sy := hd.x
		if sx * px + sy * py < 0:
			sx = -sx
			sy = -sy
		if gen != 1 and -(px * hd.x + py * hd.y) > 0.3 and m.mode != Pathfinder.AIR:
			m.jam += U.TICK * 1.5
			if m.jam > YIELD: _step_aside(v if mu else u, m, hd)
		var slide := push * 0.9 if -(px * hd.x + py * hd.y) > 0.3 else 0.0
		_try_shift(m, px * push + sx * slide, py * push + sy * slide)
		return
	var k := (0.5 if mu else 0.25) * 2 / sum
	_try_shift(u, -nx * push * v.radius * k, -ny * push * v.radius * k)
	_try_shift(v, nx * push * u.radius * k, ny * push * u.radius * k)

# ---------- Umumiy yordamchilar ----------
func is_enemy(a: int, b: int) -> bool:
	return team[a] != team[b] and a != 2 and b != 2

func get_ent(id: int) -> Ent:
	return null if id == 0 else by_id.get(id) if id > 0 else _tree_ent(id)

func fx(type: String, x: float, y: float, dur: float, r := 0.0, z := 0.0, t := 0.0) -> Dictionary:
	var f := {type = type, x = x, y = y, z = z, t = t, dur = dur, r = r}
	effects.append(f)
	return f

func sound(n: String, x := INF, y := INF) -> void:
	sounds.append([n, x, y])

func alert(text: String, x := INF, y := INF) -> void:
	events.append({type = "alert", text = text, x = x, y = y})

## snd — hodisa ovozi (Snd.SOUNDS), bo'sh bo'lsa jim (ovozi joyida chalinadi)
func notify(type: String, text: String, snd := "") -> void:
	events.append({type = type, text = text, snd = snd})

# ---------- Joy: balandlik va o'rmon ----------
const HIGH_RANGE := 1.0     # tepadan pastga: +katak masofa
const HIGH_DMG := 1.15
const HIGH_SIGHT := 1       # tepalikda ko'rish +katak
const NEAR_SIGHT := 2.5     # shu masofada balandlik ko'rishga xalaqit bermaydi
const COVER_MULT := 0.75

# ---------- Daraxtlar: har biri alohida yiqitiladi ----------
# O'rmon katagida 1-3 ta daraxt bor, hammasi yiqilsa katak ochiq yerga aylanadi (yurish va qurish mumkin).
# Daraxt obyektlar ro'yxatida turmaydi: nishon sifatida manfiy raqam bilan beriladi (tree_id), Ent faqat so'ralganda yasaladi.
const TREE_HP := 100.0
const TREE_FIRE := 2.0      # olov daraxtga ikki baravar kuchli
const TREE_DEF := {name = "Daraxt", w = 1, h = 1, power = 0, cost = 0}
var felled := {}            # katak -> yiqilgan daraxtlar (bitlar)
var wood_hp := {}           # shikastlangan daraxt raqami -> qolgan HP
var wood_ver := 0           # har yiqilganda oshadi (chizish uchun)
var cleared: Array[int] = []    # shu o'yinda ochilgan kataklar (radar rasmi uchun, saqlanmaydi)
var _trees := {}

func trees_at(i: int) -> int:
	return 1 + int(U.hash2(i % W, i / W, 70) * 2.2) if terrain[i] == U.Ter.TREE or felled.has(i) else 0

func tree_up(i: int, k: int) -> bool:
	if k == ROCK_K: return loose.has(i) and not fallen.has(i)
	return k < trees_at(i) and not (int(felled.get(i, 0)) >> k) & 1

func trees_left(i: int) -> int:
	var n := 0
	for k in trees_at(i): if tree_up(i, k): n += 1
	return n

func tree_pos(i: int, k: int) -> Vector2:
	var x := i % W
	var y := i / W
	return Vector2(x + 0.2 + U.hash2(x, y, 71 + k) * 0.6, y + 0.2 + U.hash2(x, y, 75 + k) * 0.6) * T

func tree_id(i: int, k: int) -> int:
	return -(i * 4 + k + 1)

func _tree_ent(id: int) -> Ent:
	var i := (-id - 1) / 4
	var k := (-id - 1) % 4
	if i >= terrain.size() or not tree_up(i, k): return null
	var e: Ent = _trees.get(id)
	if e == null:
		e = Ent.new()
		e.id = id
		e.kind = "tree"
		e.owner = 2
		e.def = TREE_DEF if k != ROCK_K else ROCK_DEF
		e.armor = "wood"
		var p := tree_pos(i, k) if k != ROCK_K else Vector2(i % W + 0.5, i / W + 0.5) * T
		e.x = p.x; e.y = p.y
		e.tx = i % W; e.ty = i / W
		e.w = 1; e.h = 1
		e.max_hp = TREE_HP if k != ROCK_K else ROCK_HP
		_trees[id] = e
	e.hp = wood_hp.get(id, e.max_hp)
	e.seen = explored[i] == 1
	return e

func hurt_tree(id: int, amt: float, from := Vector2.INF, owner := -1) -> void:
	var i := (-id - 1) / 4
	var k := (-id - 1) % 4
	if amt <= 0 or not tree_up(i, k): return
	var left: float = wood_hp.get(id, TREE_HP if k != ROCK_K else ROCK_HP) - amt
	if left > 0:
		wood_hp[id] = left
		return
	wood_hp.erase(id)
	if k == ROCK_K: fallen[i] = true
	else: felled[i] = int(felled.get(i, 0)) | 1 << k
	wood_ver += 1
	var e: Ent = _trees.get(id)
	if e: e.dead = true
	_trees.erase(id)
	if k == ROCK_K:
		_rockfall(i, owner)
		return
	var p := tree_pos(i, k)
	# o'q kelgan tomondan qarama-qarshi yoqqa qulaydi
	var side := 1.0 if from == Vector2.INF or U.to_screen(p.x, p.y).x >= U.to_screen(from.x, from.y).x else -1.0
	sound("timber", p.x, p.y)
	fx("timber", p.x, p.y, 1.6).merge({tile = i, tree = k, side = side})
	if trees_left(i) == 0:
		_clear_wood(i)
		cleared.append(i)

# Omonat qoya: jar labidagi qoya buzilsa, pastga ag'dariladi. Raqami daraxtniki kabi manfiy (tree_id, 3-o'rin)
const ROCK_K := 3
const ROCK_HP := 150.0
const ROCK_DMG := 110.0
const ROCK_R := 1.7         # tushgan joyidagi zarar radiusi, katak
const ROCK_FALL := 0.7      # tushish vaqti
const ROCK_DEF := {name = "Omonat qoya", w = 1, h = 1, power = 0, cost = 0}
var loose := {}             # labdagi qoya katagi -> pastda tushadigan joyi (xaritadan hisoblanadi, saqlanmaydi)
var fallen := {}            # qulagan qoya kataklari

func _find_loose() -> void:
	if gen == 1 or not relief: return
	for i in W * H:
		if terrain[i] != U.Ter.ROCK: continue
		var x := i % W
		var y := i / W
		var at := Vector2.ZERO
		var n := 0
		for yy in range(maxi(0, y - 2), mini(H, y + 3)):
			for xx in range(maxi(0, x - 2), mini(W, x + 3)):
				var j := yy * W + xx
				if height[j] >= height[i] or terrain[j] >= 2 or ramp[j]: continue
				at += Vector2(xx + 0.5, yy + 0.5)
				n += 1
		if n: loose[i] = at / n * T

func _rockfall(i: int, owner: int) -> void:
	var at: Vector2 = loose[i]
	var p := Vector2(i % W + 0.5, i / W + 0.5) * T
	sound("rockfall", p.x, p.y)
	fx("rocks", p.x, p.y, 7.0).merge({tile = i, x2 = at.x, y2 = at.y})
	strikes.append({kind = "rocks", x = at.x, y = at.y, t = 0.0, delay = ROCK_FALL, dmg = ROCK_DMG, radius = ROCK_R, owner = owner, done = false, low = height[i]})
	_clear_wood(i)
	cleared.append(i)

## Qoyalar yerga urildi: o'sha balandlikdan pastdagi hamma (o'ziniki ham) zarar oladi
func rocks_land(k: Dictionary) -> void:
	var r: float = k.radius * T
	for e: Ent in entities.duplicate():
		if e.dead or e.is_air() or level(e) >= k.low: continue
		var d := Combat._blast_dist(k.x, k.y, e)
		if d < r: Combat.damage(self, e, k.dmg * (1 - d / r * 0.5), "super", null, k.owner, Vector2(k.x, k.y))
	for q in 3: fx("dust", k.x + (q - 1) * 14, k.y - (q - 1) * 10, 1.1, 0, 0, -0.1 * q)
	shake = maxf(shake, 4)

func hurt_rocks(x: float, y: float, r: float, dmg: float, fall := 0.6, owner := -1) -> void:
	if loose.is_empty(): return
	for ty in range(maxi(0, floori((y - r) / T)), mini(H, floori((y + r) / T) + 1)):
		for tx in range(maxi(0, floori((x - r) / T)), mini(W, floori((x + r) / T) + 1)):
			var i := ty * W + tx
			if not tree_up(i, ROCK_K): continue
			var d := U.hyp((tx + 0.5) * T - x, (ty + 0.5) * T - y)
			if d < r: hurt_tree(tree_id(i, ROCK_K), dmg * (1 - d / r * fall), Vector2(x, y), owner)

## Portlash atrofidagi daraxtlar va omonat qoyalar
func hurt_wood(x: float, y: float, r: float, dmg: float, fall := 0.6, owner := -1) -> void:
	hurt_rocks(x, y, r, dmg, fall, owner)
	for ty in range(maxi(0, floori((y - r) / T)), mini(H, floori((y + r) / T) + 1)):
		for tx in range(maxi(0, floori((x - r) / T)), mini(W, floori((x + r) / T) + 1)):
			var i := ty * W + tx
			if terrain[i] != U.Ter.TREE: continue
			for k in trees_at(i):
				var d := tree_pos(i, k).distance_to(Vector2(x, y))
				if d < r: hurt_tree(tree_id(i, k), dmg * (1 - d / r * fall), Vector2(x, y))

func _clear_wood(i: int) -> void:
	terrain[i] = U.Ter.GRASS
	var x := i % W
	var y := i / W
	var at := Rect2i(x - 1, y - 1, 3, 3).intersection(Rect2i(0, 0, W, H))
	for yy in range(at.position.y, at.end.y):
		for xx in range(at.position.x, at.end.x): cover[yy * W + xx] = 1 if terrain[yy * W + xx] < 2 and _near_tree(xx, yy) else 0
	bld_ver += 1
	if path: path.changed(Rect2i(x, y, 1, 1))

func water_near(x: int, y: int, r: int) -> bool:
	for yy in range(maxi(0, y - r), mini(H, y + r + 1)):
		for xx in range(maxi(0, x - r), mini(W, x + r + 1)): if terrain[yy * W + xx] == U.Ter.WATER: return true
	return false

func _near_tree(x: int, y: int) -> bool:
	for yy in range(maxi(0, y - 1), mini(H, y + 2)):
		for xx in range(maxi(0, x - 1), mini(W, x + 2)):
			if terrain[yy * W + xx] == U.Ter.TREE: return true
	return false

func _make_cover() -> void:
	cover.resize(W * H)
	for i in W * H:
		if terrain[i] != U.Ter.TREE: continue
		var x := i % W
		var y := i / W
		for yy in range(maxi(0, y - 1), mini(H, y + 2)):
			for xx in range(maxi(0, x - 1), mini(W, x + 2)):
				if terrain[yy * W + xx] < 2: cover[yy * W + xx] = 1

## Obyekt turgan balandlik. Kemalar suvda past tursa ham qirg'oqni ko'radi
func level(e: Ent) -> int:
	var i := tile_of(e.x, e.y)
	return maxi(0, height[i]) if e.naval or e.afloat or e.flag("naval") else height[i]

## a tepada, b pastda (havodagilarga tegishli emas)
func above(a: Ent, b: Ent) -> bool:
	return relief and not a.is_air() and not b.is_air() and level(a) > level(b)

func in_cover(e: Ent) -> bool:
	return e.infantry and not e.is_air() and cover[tile_of(e.x, e.y)] == 1

const CRATER_LIFE := 120.0
const CRATER_SLOW := 0.75   # yer texnikasi krater ichida
const CRATER_MAX := 24

## Superqurol va to'p zarbasi qoldirgan chuqur: piyodaga pana, texnikaga to'siq. Kampaniya va gen 1 da faqat ko'rinish
func add_crater(x: float, y: float, r: float) -> void:
	if gen == 1 or not mission.is_empty():
		fx("scorch", x, y, 60, r * 1.1)
		return
	var i := tile_of(x, y)
	if terrain[i] >= 2 and terrain[i] != U.Ter.TREE or ramp[i] or bld[i]: return
	for c: Dictionary in craters:   # ustma-ust tushgani bitta chuqur bo'lib qoladi
		if U.hyp(c.x - x, c.y - y) < maxf(c.r, r) * 0.6:
			craters.erase(c)
			if c.r > r: x = c.x; y = c.y; r = c.r
			break
	craters.append({x = x, y = y, r = r, t = time + CRATER_LIFE})
	if craters.size() > CRATER_MAX: craters.pop_front()

func in_crater(x: float, y: float) -> bool:
	for c: Dictionary in craters: if U.hyp(c.x - x, c.y - y) < c.r: return true
	return false

## Bino qurilsa, ostidagi va yoniga tegib turgan chuqur tekislanadi
func _fill_craters(q: Rect2) -> void:
	craters = craters.filter(func(c: Dictionary) -> bool: return Vector2(c.x, c.y).distance_to(Vector2(c.x, c.y).clamp(q.position, q.end)) > c.r * 0.7)

## Zarardan pana joy: o'rmon yoni yoki krater
func sheltered(e: Ent) -> bool:
	return in_cover(e) or e.infantry and not e.is_air() and in_crater(e.x, e.y)

## Nishonga olish mumkinmi: ko'rinib turgan (yoki tepadan otib o'zini fosh qilgan) dushman
func spots(viewer: int, e: Ent) -> bool:
	if viewer == 0 or viewer == 2 or team[e.owner] == team[viewer]: return seen_by(viewer, e)
	if e.cloaked and not e.rev[viewer]: return false
	if not e.is_unit: return e.owner == 2 or bot_of(viewer).seen.has(e.id)
	return vis[viewer][tile_of(e.x, e.y)] == 1 or e.spot[viewer] > time

func visible_to_player(e: Ent) -> bool:
	if team[e.owner] == team[0]: return true
	if not e.is_unit: return e.seen
	if e.cloaked and not e.rev[0]: return false
	return vis[0][tile_of(e.x, e.y)] == 1 or e.spot[0] > time

func seen_by(viewer: int, e: Ent) -> bool:
	if viewer == 0: return visible_to_player(e)
	return not (e.cloaked and team[e.owner] != team[viewer] and not e.rev[viewer])

# ---------- Ko'rinish (tuman) ----------
var show_all := false       # menyu fonidagi jang: hammasi ko'rinadi (saqlanmaydi)
func map_revealed(owner := 0) -> bool:
	if show_all and owner == 0: return true
	if players[owner].low_power: return false
	if players[owner].upgrades.has("scan") and Economy.has(players[owner], "airfield"): return true
	for e in entities:
		if not e.is_unit and e.owner == owner and not e.dead and e.built >= 1 and e.def.get("revealMap", false): return true
	return false

## Obyekt ko'radigan kataklar. Pastdan tepalik ustini faqat yonida turib ko'rish mumkin; havodan hammasi ko'rinadi.
## Ro'yxat obyekt boshqa katakka o'tgandagina qayta hisoblanadi.
func _view_tiles(e: Ent) -> PackedInt32Array:
	var cx := floori(e.x / T)
	var cy := floori(e.y / T)
	var key := (cy * W + cx) * 2 + (1 if e.landed else 0)
	if e.vis_key == key: return e.vis_list
	e.vis_key = key
	var out := PackedInt32Array()
	var flat := not relief or (e.is_unit and e.mode == Pathfinder.AIR)
	var lv := 99 if flat else level(e) + (1 if ramp[cy * W + cx] else 0)
	var r := int(e.sight) + (HIGH_SIGHT if not flat and lv > 0 else 0)
	for y in range(maxi(0, cy - r), mini(H - 1, cy + r) + 1):
		var hw := int(sqrt(r * r - (y - cy) * (y - cy)))
		for x in range(maxi(0, cx - hw), mini(W - 1, cx + hw) + 1):
			var i := y * W + x
			if height[i] <= lv or U.hyp(x - cx, y - cy) <= NEAR_SIGHT + e.w / 2.0: out.append(i)
	e.vis_list = out
	if team[e.owner] == team[0]: for i in out: explored[i] = 1
	return out

## O'yinchi 0.2 soniyada, kompyuterlar ko'p bo'lsa navbat bilan (har biri 0.6 soniyada) yangilanadi
func compute_visibility(all_sides := true) -> void:
	vis_ver += 1
	_vis_n += 1
	var fresh: Array[int] = []
	for i in sides.size(): if all_sides or i == 0 or sides.size() <= 3 or i % 3 == _vis_n % 3: fresh.append(sides[i])
	for o in fresh: _see(o, vis[o])
	var all := map_revealed()
	if all: explored.fill(1)
	for e in entities:
		if e.is_unit or e.dead: continue
		if not e.seen: e.seen = all or _any_visible(e, vis[0])
		if e.owner == 2: continue
		for o in fresh:
			if o == 0 or team[o] == team[e.owner]: continue
			var bot := bot_of(o)
			if not bot.seen.has(e.id) and _any_visible(e, vis[o]): bot.seen[e.id] = true

func _see(owner: int, v: PackedByteArray) -> void:
	if map_revealed(owner):
		v.fill(1)
		return
	v.fill(0)
	for e in entities:
		if team[e.owner] == team[owner] and not e.dead: for i in _view_tiles(e): v[i] = 1

# ---------- Yaqindagi obyektlar ----------
const CELL := 256.0
var _cells: Array[Array] = []
var _cw := 0
var _cells_t := -1.0       # ro'yxat qaysi vaqt uchun tuzilgan

## Nuqtadan reach pikselgacha bo'lgan kataklardagi obyektlar ro'yxatlari (har qadamda bir marta taqsimlanadi)
func near(x: float, y: float, reach: float) -> Array[Array]:
	if _cells_t != time:
		_cells_t = time
		_cw = ceili(W * T / CELL) + 1
		_cells.resize(_cw * _cw)
		for c in _cells.size(): _cells[c] = []
		for e in entities: if not e.dead: _cells[clampi(int(e.y / CELL), 0, _cw - 1) * _cw + clampi(int(e.x / CELL), 0, _cw - 1)].append(e)
	var out: Array[Array] = []
	for cy in range(maxi(0, int((y - reach) / CELL)), mini(_cw - 1, int((y + reach) / CELL)) + 1):
		for cx in range(maxi(0, int((x - reach) / CELL)), mini(_cw - 1, int((x + reach) / CELL)) + 1):
			var c := _cells[cy * _cw + cx]
			if not c.is_empty(): out.append(c)
	return out

func _any_visible(e: Ent, vis: PackedByteArray) -> bool:
	for y in range(e.ty, e.ty + e.h):
		for x in range(e.tx, e.tx + e.w): if vis[y * W + x]: return true
	return false

func _alive(owner: int) -> bool:
	for e in entities:
		if e.dead or e.owner != owner: continue
		if e.kind == "mcv" or (not e.is_unit and e.kind != "house" and e.kind != "wall" and not e.def.has("point")): return true
	return false

# ---------- Simulyatsiya qadami ----------
# Qadam bosqichlarga bo'lingan: `step` hammasini birdan bajaradi, `advance` esa vaqt me'yorigacha (kadrlar tekis bo'lsin). Natija bir xil.
var _stage := -1           # bajarilayotgan bosqich (-1: qadam yo'q, DONE: hisoblangan, vaqtini kutyapti)
var _at := 0               # bosqich ichidagi navbat
var _dt := 0.0
var _think := false
var _mind: AI = null       # hozir o'ylayotgan kompyuter
const DONE := 6
const SLICE := 3           # bir bo'lakdagi obyektlar

func step(dt: float) -> void:
	begin(dt)
	finish()

func busy() -> bool:
	return _stage >= 0

## Boshlangan qadamda hali hisoblanadigan ish bormi
func pending() -> bool:
	return _stage >= 0 and _stage < DONE

func begin(dt: float) -> void:
	finish()
	_dt = dt
	_at = 0
	_stage = 0
	for e in entities: if e.is_unit: e.nx = e.x; e.ny = e.y

## Qadamni oxiriga yetkazadi va natijasini ko'rsatishga chiqaradi
func finish() -> void:
	if _stage < 0: return
	while _stage < DONE: _slice()
	_stage = -1
	for e in entities: if e.is_unit: e.lx = e.nx; e.ly = e.ny

## Boshlangan qadamni shu vaqtgacha (mks) davom ettiradi; hammasi hisoblansa ham `finish` gacha ekranda oldingi holat turadi
func advance(until: int) -> void:
	while _stage < DONE and Time.get_ticks_usec() < until: _slice()

var _routed := 0     # 0 — boshlanmagan, 1 — davom etyapti, 2 — tugadi
func _slice() -> void:
	var dt := _dt
	match _stage:
		0:
			# yo'l qidirish alohida bo'laklar: uzun yo'l boshqa ishlar bilan bitta kadrga tushmasin
			if _routed == 0:
				time += dt
				path.work = 0
			if _routed < 2:
				_routed = 1 if _route_next() else 2
				return
			_routed = 0
			if not _torn.is_empty(): _mend_paths()
			_form_t -= dt
			if _form_t <= 0:
				_form_t = 0.2
				_hold_forms()
			Economy.count_and_power(self)
			for p in sides:
				Economy.reserve(self, players[p], dt)
				Economy.production(self, p, dt)
			for p in sides:
				Economy.research(self, p, dt)
				Economy.miner_aid(self, players[p], dt)
			_next_stage()
		1:
			if _mind:   # boshlangan o'ylash davom etadi: har chaqiruvda bitta bo'lak
				if _mind.more(): return
				if _mind == ai and rival:
					rival.begin(dt)
					_mind = rival
					return
				_mind = null
				if _at > bots.size(): _next_stage()
				return
			# bir qadamda ko'pi bilan bitta kompyuter "o'ylaydi": navbati kelgan boshqasi keyingi qadamga suriladi
			if _at == 0:
				_think = ai._t <= dt
				ai.begin(dt)
				_mind = ai
			elif _at <= bots.size():
				var b := bots[_at - 1]
				if not players[b.me].lost and not (_think and b._t <= dt):
					_think = _think or b._t <= dt
					b.begin(dt)
					_mind = b
			_at += 1
			if _mind == null and _at > bots.size(): _next_stage()
		2:
			var stop := _at + SLICE
			while _at < stop and _at < entities.size():
				var e := entities[_at]
				_at += 1
				if e.dead: continue
				if e.is_unit: Combat.update_unit(self, e, dt)
				elif e.built < 1 or e.repairing or e.plus_p >= 0 or not _calm(e) or not e.garrison.is_empty(): Combat.update_building(self, e, dt)
			if _at >= entities.size(): _next_stage()
		3:
			separate()
			_rep_t -= dt
			if _rep_t <= 0:
				_rep_t = 1
				Economy.field_repair(self)
				Support.update(self)
			_next_stage()
		4:
			Combat.update_projectiles(self, dt)
			Combat.update_strikes(self, dt)
			if not ruins.is_empty(): Combat.update_ruins(self, dt)
			_building_fx(dt)
			_cleanup(dt)
			_next_stage()
		_:
			_vis_t -= dt
			if _vis_t <= 0:
				_vis_t = 0.2
				compute_visibility(false)
			_well_t -= dt
			if _well_t <= 0:
				_well_t = 3
				Economy.regrow(self)
			_win_t -= dt
			if _win_t <= 0 and over == "":
				_win_t = 1
				if not mission.is_empty(): over = Campaign.check(self)
				else: _check_over()
			_stage = DONE

## Har qadamda qiladigan ishi yo'q bino turi (devor, elektr stansiyasi, zavod...): `Combat.update_building` ga kirmaydi.
## U yerga yangi xossa qo'shsangiz, shu ro'yxatga ham yozing
const BUSY: Array[String] = ["hold", "point", "income", "repairArm", "superweapon", "pulse", "weapon"]
static var _calm_kinds := {}
static func _calm(e: Ent) -> bool:
	if not _calm_kinds.has(e.kind): _calm_kinds[e.kind] = e.weapon.is_empty() and not BUSY.any(func(k: String) -> bool: return e.def.has(k))
	return _calm_kinds[e.kind]

func _next_stage() -> void:
	_stage += 1
	_at = 0

## Oxirgi dushman yiqilsa — g'alaba, o'yinchi yiqilsa (ittifoqchisi tirik bo'lsa ham) — mag'lubiyat
func _check_over() -> void:
	var foes := 0
	for o in sides:
		if o == 0 or players[o].lost: continue
		if not _alive(o): _defeat(o)
		elif is_enemy(o, 0): foes += 1
	if foes == 0: over = "win"
	elif not _alive(0): over = "loss"

## Kompyuter mag'lub: qolgan birliklari va devorlari yo'qoladi, minoralari neytral bo'ladi
func _defeat(o: int) -> void:
	players[o].lost = true
	if sides.size() < 3: return
	alert("%s mağlub böldi" % player_name(o))
	for e in entities.duplicate():
		if e.owner != o or e.dead: continue
		if e.def.has("point"): Combat.take(e, 2)
		else: Combat.kill(self, e, -1, null)

func player_name(o: int) -> String:
	return "Siz" if o == 0 else "%s %d" % ["Ittifoqçi" if friends(o, 0) else "Raqib", sides.find(o)]

func _building_fx(dt: float) -> void:
	for e in entities:
		if e.is_unit or e.dead: continue
		var f := e.hp / e.max_hp
		if f < 0.5 and randf() < (0.6 - f) * dt * 8:
			fx("smoke", (e.tx + randf() * e.w) * T, (e.ty + randf() * e.h) * T, 1.6, 6, 14)
		if f < 0.3 and e.built >= 1 and randf() < dt * 4:
			fx("fire", (e.tx + 0.2 + randf() * (e.w - 0.4)) * T, (e.ty + 0.2 + randf() * (e.h - 0.4)) * T, 0.9, 7, 8)
		if e.kind == "power" and e.built >= 1 and randf() < dt * 2:
			var left := randf() < 0.5
			fx("smoke", e.tx * T + 18.0 if left else (e.tx + e.w) * T - 18.0, e.ty * T + (18.0 if left else 20.0), 2, 5, 36).light = true

func _cleanup(dt: float) -> void:
	var fx_dead := false
	while not craters.is_empty() and craters[0].t <= time: craters.pop_front()
	for f in effects:
		f.t += dt
		fx_dead = fx_dead or f.t >= f.dur
	if fx_dead: effects = effects.filter(func(f: Dictionary) -> bool: return f.t < f.dur)
	var any := false
	for e in entities:
		if e.dead:
			by_id.erase(e.id)
			any = true
	if any: entities = entities.filter(func(e: Ent) -> bool: return not e.dead)

func score() -> int:
	var s := players[0].stats
	var v: float = s.units_killed * 10 + s.buildings_destroyed * 50 + s.harvested / 20 + s.buildings_built * 5 - s.units_lost * 3
	if over == "win": v += 1000 + maxf(0, 1800 - time)
	return maxi(0, roundi(v * {easy = 1.0, normal = 1.5, hard = 2.2}[difficulty]))

## Sim <-> Pathfinder/AI halqasini uzadi (RefCounted o'zi tozalanmaydi)
func close() -> void:
	_job = {}
	_group_q.clear()
	path.S = null
	_mind = null
	ai.S = null
	if rival: rival.S = null
	for b in bots: b.S = null
