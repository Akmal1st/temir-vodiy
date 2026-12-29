class_name WorldView
extends Node2D
## Dunyoni chizish. Qatlamlar (pastdan yuqoriga): yer, ko'priklar, soyalar (bitta niqob), ruda va
## tanlash belgilari, chuqurlik bo'yicha saralangan obyektlar, havo birliklari, snaryad va effektlar,
## tuman, HP va belgilar.
## O'yin holatini o'zgartirmaydi.

const T := U.TILE
const PATROL := Color("7db8ff")
const SEL := Color("9cff9c")
const SEL_ALLY := Color("7fd6ff")
const SEL_ENEMY := Color("ec6a50")

class Item:
	var d: float
	var pos: Vector2
	var tile := -1          # daraxt/qoya katagi
	var tree := -1          # katakdagi daraxt raqami (qoyada -1)
	var key := ""           # daraxt/qoya sprite'i
	var fx := {}            # obyektlar orasida turadigan effekt (LOOSE): korpus, qulayotgan bino, daraxt, qoya
	var e: Ent
	var mark := -1          # tinch bino holati (_calm_mark)
	var parts: Array = []   # [[Spr, soya, pos, alpha], ...]

var S: Sim
var selected := {}          # id -> true
var marker := Vector2.INF
var marker_t := 1.0
var marker_col := SEL
var view := Rect2()         # ko'rinadigan ekran sohasi (proyeksiya koordinatalarida)
var tool := ""           # yoniq rejim (main.gd): "boost" da narxlar ko'rinadi
var hover := 0
var marks: Array[Vector2] = []    # vazifa joylari
var ghost := ""             # joylashtirilayotgan bino
var ghost_tile := Vector2i.ZERO
var wall_from := Vector2i(-1, -1)
var all_hp := false         # settings.hp: HP chizig'i hamma obyektda (butun devor va ko'prikdan tashqari)
var wall_box := false       # Shift: to'rtburchak devor
var fog_tex: ImageTexture
var _fog_ver := -1
var _near: Array[Item] = []           # ekran atrofidagi ochilgan statik obyektlar (_pick_near)
var _near_water := PackedInt32Array()
var _near_r := Rect2()
var _near_ver := -1
var _near_exp := PackedByteArray()     # tanlangan paytdagi ochilgan kataklar
var _near_wood := 0
# Ro'yxat ekran atrofidan zaxira bilan (NEAR) tanlanadi va chetiga NEAR_EDGE qolganda kadrlarga bo'lib yangilanadi
const NEAR := 170.0
const NEAR_EDGE := 90.0
var room := 1000          # shu kadrda fon ishlariga beriladigan vaqt, mks (main har kadrda belgilaydi)
var _job := 0             # 0 — ish yo'q, 1 — daraxtlar, 2 — suv, 3 — bo'laklarni almashtirish
var _job_r := Rect2()
var _job_i := 0
var _job_n := 0
var _job_still: Array[Item] = []
var _job_stumps := PackedVector2Array()
var _job_water := PackedInt32Array()
var _band_new: Array[Array] = []
var _stumps := PackedVector2Array()   # yiqilgan daraxtlar o'rni
var aim_tree := 0                     # hujum rejimida sichqoncha ostidagi daraxt (Sim.tree_id)
var _fog_vp: Array[SubViewport] = []   # silliqlangan tuman: hozirgisi va oldingisi
var _fog_i := 0
var _fog_t := 0
var _fog_mat := ShaderMaterial.new()
var _ore_keys := PackedInt64Array()   # S.ore_seen kataklari: (x + y) * kataklar soni + katak, saralangan
var _ore: Array[Array] = []   # ko'rinadigan ruda: [sprite juftligi, joy]
var _tracks: Array[Array] = []   # texnika izlari: [vaqt, nuqtalar]; faqat ko'rinish, saqlanmaydi
var _track_at := {}              # birlik id -> [joyi, chap nuqta, o'ng nuqta]
var _track_lines: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
var _track_t := 0
var _gaits := {}                 # yuradigan birlik id -> [ko'rsatilgan joyi, bosgan masofasi, tezligi, yo'nalishi, vaqti]
var _still := false              # pauza: ko'rinish vaqti siljimadi
var _now := Vector2.ZERO
var alpha := 1.0            # qadamlar orasidagi silliqlash
var _statics: Array[Item] = []       # daraxt va qoyalar, ekranda yuqoridan pastga saralangan
var _static_y := PackedFloat32Array() # ularning ekrandagi y i: ko'rinadigan bo'lagi ikkilik qidiruv bilan topiladi
var _water_y := PackedInt32Array()   # suv kataklarining x + y i (xuddi shu maqsadda)
var _fog_rim := PackedInt32Array()    # xarita tashqarisidagi kataklar: [_fog_d dagi joyi, eng yaqin haqiqiy katakniki, ...]
var _fog_d := PackedByteArray()       # tuman rasmi va u chizilgan holat: faqat o'zgargan bo'laklar yangilanadi
var _fog_vis := PackedByteArray()
var _fog_exp := PackedByteArray()
var _water := PackedInt32Array()
var _ground: Array[Item] = []
var _air: Array[Item] = []
var terrain := TerrainView.new()
var _bridges := Node2D.new()
var _sh_group := CanvasGroup.new()
var _shadows := Node2D.new()
var _marks := Node2D.new()           # yer yuzidagi izlar: iz, krater, kuygan joy, to'lqin. Soyalar ustidan tushadi
var _decals := Node2D.new()          # yerda yotadigan narsalar: ruda, vayrona, jasad, tanlov doirasi
var _still_shadows := Node2D.new()   # daraxt va qoyalarniki: faqat ro'yxati o'zgarganda chiziladi
var _objects := Node2D.new()
var _upper := Node2D.new()           # havodagilar
var _glow := Node2D.new()
var look := Look.of("")        # kun vaqti ranglari (Look)
static var _glow_tex: GradientTexture2D
var _fx := Node2D.new()
var _fog := Sprite2D.new()
var _over := Node2D.new()

## Qatlamlar pastdan yuqoriga. Balandligi bor va yerda turgan har narsa `_objects` da, chuqurlik (x + y) tartibida bo'lsin:
## aks holda orqadagisi oldindagining ustiga chiqib qoladi
func _init() -> void:
	for n: Node2D in [terrain, _bridges, _marks, _sh_group, _decals, _objects, _upper, _glow, _fx, _fog, _over]: add_child(n)
	_sh_group.add_child(_still_shadows)
	_sh_group.add_child(_shadows)
	_marks.material = DB.team_mat
	_decals.material = DB.team_mat
	_objects.material = DB.team_mat
	_upper.material = DB.team_mat
	var sh := ShaderMaterial.new()
	sh.shader = preload("res://shaders/shadow.gdshader")
	_shadows.material = sh
	_still_shadows.material = sh
	_still_shadows.draw.connect(_draw_still_shadows)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow.draw.connect(_draw_glow)
	_over.material = DB.team_mat
	_shadows.draw.connect(_draw_shadows)
	_marks.draw.connect(_draw_marks)
	_decals.draw.connect(_draw_decals)
	_upper.draw.connect(_draw_upper)
	_over.draw.connect(_draw_over)
	_fx.draw.connect(_draw_fx)
	_fog.centered = false
	_fog_mat.shader = preload("res://shaders/fog_show.gdshader")
	_fog.material = _fog_mat

func start(sim: Sim) -> void:
	_ore_got.clear()
	_ore_anim.clear()
	_soil.clear()
	_dock_at.clear()
	_ore_ov = Rect2()
	_built.clear()
	_ruins.clear()
	_hurts.clear()
	_breaks.clear()
	_calm_it.clear()
	S = sim
	selected.clear()
	visible = true
	look = Look.of(S.theme)
	_sh_group.self_modulate = look.shadow
	Sprites.set_theme(S.theme)
	(_shadows.material as ShaderMaterial).set_shader_parameter("pages", Sprites.shades)
	DB.team_mat.set_shader_parameter("night", look.night)
	DB.team_mat.set_shader_parameter("dim", look.dim)
	terrain.build(S)
	set_quality(quality)
	_fog_ver = -1
	_fog_d.clear()
	_near_ver = -1
	_near_r = Rect2()
	_job = 0
	_job_r = Rect2()
	for i in _band_still.size():
		_band_still[i] = []
		_bands[i].queue_redraw()
	_glints.clear()
	_yard_was = [-1]
	_clear_yard()
	_pens.clear()
	_pen_q = S.entities.filter(func(e: Ent) -> bool: return e.kind == "bridge") if S else []
	_lay_gardens()
	_ore_keys.clear()
	for i in S.ore.size(): if S.ore[i] > 0: S.ore_seen[i] = true
	fog_tex = null
	_tracks.clear()
	_track_at.clear()
	_gaits.clear()
	_shown.clear()
	_wakes.clear()
	_anims.clear()
	for l in _track_lines: l.clear()
	var got: Dictionary = ready_ if ready_.get("of") == S else prepare(S)
	ready_ = {}
	_statics.assign(got.statics)
	for it in _statics:   # soyasi mavzuga bog'liq, shuning uchun shu yerda (set_theme dan keyin)
		var p := Sprites.pair(it.key)
		it.parts = [[p[0], p[1], it.pos, 1.0]]
	_static_y = got.static_y
	_water = got.water
	_water_y = got.water_y
	_fog_got = got.fog

var _fog_got := []   # ochilmagan tuman va chet kataklar
var ready_ := {}   # oldindan (boshqa oqimda) hisoblangan `prepare` natijasi

## Daraxt, qoya va suv kataklari ro'yxati, chuqurlik bo'yicha saralangan. Sahnaga tegmaydi: boshqa oqimda ham ishlaydi (main._make)
static func prepare(q: Sim) -> Dictionary:
	var lk := Look.of(q.theme)
	var list: Array[Item] = []
	var wet := PackedInt64Array()
	for y in q.H:
		for x in q.W:
			var i := y * q.W + x
			if q.fallen.has(i): continue
			for k in q.trees_at(i):   # yiqilganlari ham: to'nkasi chiziladi
				var p := q.tree_pos(i, k)
				list.append(_static(p.x, p.y, _tree_key(q, lk.pre, i, k), i, k))
			if q.terrain[i] == U.Ter.TREE and U.hash2(x, y, 90) < LITTER:   # g'o'la, to'nka, shox, buta: daraxtlar orasida, faqat ko'rinish
				var at := Vector2(x + 0.25 + U.hash2(x, y, 92) * 0.5, y + 0.25 + U.hash2(x, y, 93) * 0.5) * T
				var dry := _tree_key(q, lk.pre, i, 0).begins_with("d")
				list.append(_static(at.x, at.y, ("d" if dry else lk.pre) + "log|%d" % ([0, 3, 5, 9][int(U.hash2(x, y, 91) * 4)] if dry else [0, 0, 1, 2, 2, 3, 3, 4, 5, 6, 7, 7, 7, 8, 9][int(U.hash2(x, y, 91) * 15)]), i, PROP))
			match q.terrain[i]:
				U.Ter.ROCK:
					for k in 2: list.append(_static(_rock_pos(x, y, k).x, _rock_pos(x, y, k).y, _rock_key(lk, x, y, k), i, Sim.ROCK_K if q.loose.has(i) else -1))
				U.Ter.WATER: wet.append((x + y) * q.ore.size() + i)
	list.sort_custom(func(a: Item, b: Item) -> bool: return a.d < b.d)
	var sy := PackedFloat32Array()
	for it in list: sy.append(it.d / 2)
	wet.sort()
	var water := PackedInt32Array()
	var wy := PackedInt32Array()
	for k in wet:
		var i := k % q.ore.size()
		water.append(i)
		wy.append(i % q.W + i / q.W)
	return {of = q, fog = _dark(q), statics = list, static_y = sy, water = water, water_y = wy}

const LITTER := 0.3   # detalli daraxt kataklari ulushi
const PROP := -2      # Item.tree: daraxt emas, uning yonidagi detal (katak tozalansa yo'qoladi)

static func _rock_pos(x: int, y: int, k: int) -> Vector2:
	return Vector2(x + 0.3 + U.hash2(x, y, 30 + k) * 0.5, y + 0.3 + U.hash2(x, y, 40 + k) * 0.5) * T

static func _rock_key(lk: Dictionary, x: int, y: int, k: int) -> String:
	return lk.rocks + "rock|%d|%d" % [int(U.hash2(x, y, 50 + k) * 10), U.jround((0.9 + U.hash2(x, y, 60 + k) * 0.5) * 4)]

static func _tree_key(q: Sim, pre: String, i: int, k: int) -> String:
	var x := i % q.W
	var y := i / q.W
	var v := int(U.hash2(x, y, 80 + k) * 6)
	if q.coral():   # marjon orollar: asosan palma, orol ichida oz-moz keng bargli daraxt
		if U.hash2(x, y, 88 + k) < 0.85 or q.water_near(x, y, 3):
			pre = "d"
			v = (v % 2) * 3
		else: v = [0, 3, 5][v % 3]
	elif pre == "d": v = (v % 2) * 3 if q.water_near(x, y, 4) else [1, 2, 4, 5][v % 4]   # cho'l: palma faqat suv yonida
	return pre + "tree|%d|%d" % [v, U.jround((0.75 + U.hash2(x, y, 85 + k) * 0.45) * 8)]

static func _static(x: float, y: float, key: String, tile: int, tree := -1) -> Item:
	var it := Item.new()
	it.d = x + y
	it.pos = U.to_screen(x, y).round()
	it.tile = tile
	it.tree = tree
	it.key = key
	return it

var clk := 0.0        # ko'rinish soati: S.time kabi, lekin qadamlar orasida ham silliq yuradi
var _shown := {}      # birlik id -> [oraliq nuqta, ekrandagi joyi (dunyo), oxirgi vaqti, turibdimi]
const EASE := 0.035   # soniya: birlik ko'rinishda tezligini shu vaqt atrofida oladi va yo'qotadi (qoidalarga ta'sir qilmaydi)

## Ekrandagi joy haqiqiysiga ikki bosqichda silliq ergashadi: yurish, to'xtash, burchak va turtilishlar keskin ko'rinmaydi
func _glide(e: Ent) -> void:
	var to := U.to_world(_raw_pos(e))
	if e.kind == "harvester": to += _dock_shift(e, to)
	if _digs(e): to += Vector2.from_angle(e.dir) * sin(clk * 1.8 + e.id) * 6   # barabanni rudaga botirib, orqaga tortadi
	var h: Array = _shown.get(e.id, [])
	var dt: float = clk - h[2] if h else 0.0
	if h.is_empty() or dt < 0 or dt > 0.3 or to.distance_squared_to(h[1]) > 4096:
		_shown[e.id] = [to, to, clk, true]
		return
	if dt == 0: return
	h[2] = clk
	var k := dt / EASE
	var q := exp(-k)
	var a: Vector2 = h[0] - to
	var b: Vector2 = h[1] - to
	h[0] = to + a * q
	h[1] = to + (b + a * k) * q
	h[3] = to.distance_squared_to(h[1]) < 0.06 and to.distance_squared_to(h[0]) < 0.06
	if h[3]:
		h[0] = to
		h[1] = to

func ent_pos(e: Ent) -> Vector2:
	var h: Array = _shown.get(e.id, [])
	return U.to_screen(h[1].x, h[1].y) if h else _raw_pos(e)

## Birlikning qadamlar orasidagi aniq joyi
var _calm_it := {}   # bino id -> Item
var _calm_ok := {}   # ko'rinish -> minorasi, aylanuvchi qismi va quvvat bosqichi yo'qmi
func _calm_kind(e: Ent) -> bool:
	if e.kind == "wall": return true
	var k := Sprites.look(e)
	if not _calm_ok.has(k): _calm_ok[k] = Sprites.models.has(k) and Sprites.models[k].turret == null and Sprites.models[k].part == null and not e.def.has("superweapon")
	return _calm_ok[k]

## Chiroqlari yoniqmi: og'ir shikastlangan binoniki tartibsiz o'chib-yonadi
func _blink(e: Ent) -> int:
	return int(clk * 1.6 + e.id * 0.37) % 2 if e.hp >= e.max_hp * 0.25 or e.built < 1 else int(U.hash2(int(clk * 7), e.id, 5) > 0.62)

## Tinch binoning ko'rinishini belgilaydigan hamma narsa: shikasti, egasi, chirog'i, devor ulanishi
func _calm_mark(e: Ent) -> int:
	var f := e.hp / e.max_hp
	return (((0 if f >= 0.5 else 1 if f >= 0.25 else 2) * 2 + _blink(e)) * 16 + e.owner) * 65536 + (S.bld_ver & 65535 if e.kind == "wall" else 0)

func _raw_pos(e: Ent) -> Vector2:
	if not e.is_unit: return U.to_screen(e.x, e.y)
	if S.busy(): return U.to_screen(lerpf(e.lx, e.nx, alpha), lerpf(e.ly, e.ny, alpha))
	return U.to_screen(lerpf(e.lx, e.x, alpha), lerpf(e.ly, e.y, alpha))

## Har kadrda: ko'rinadigan obyektlar ro'yxati va qatlamlarni qayta chizish
func stop() -> void:
	S = null
	visible = false

func refresh(p_view: Rect2, p_alpha: float) -> void:
	if S == null: return
	if not _pen_q.is_empty(): _bake_bridge()
	view = p_view
	alpha = p_alpha
	clk = S.time + _time_lag()
	var big := view.grow_individual(150, 180, 150, 140)   # yonlari keng: ekrandan tashqaridagi obyektning uzun soyasi ham kiradi
	_air.clear()
	_yard.clear()
	_yard_e.clear()
	var dyn: Array[Item] = []
	_still = _now == Vector2(S.time, alpha)
	_now = Vector2(S.time, alpha)
	if _gaits.size() > 500: _gaits.clear()
	if _anims.size() > 500: _anims.clear()
	if _built.size() > 700: _built.clear()
	if _hurts.size() > 700: _hurts.clear()
	if _calm_it.size() > 900: _calm_it.clear()
	if _shown.size() > 900: _shown.clear()
	var wide := big.grow(120)
	for r in S.ruins:
		if big.grow(r.tiles.size() * 8.0).has_point(U.to_screen(r.x, r.y)) and S.explored[S.tile_of(r.x, r.y)]: _yard_add(_wreck(r), 0)
	for e in S.entities:
		# avval joyi (qadamlar orasidagi siljishsiz, `wide` dan zaxira bor): ko'pchilik obyekt ekrandan tashqarida
		var p := U.to_screen(e.x, e.y)
		if not wide.has_point(p):
			if e.is_unit: _shown.erase(e.id)   # ekrandan chiqdi: eski joyi qolib ketmasin
			continue
		if e.kind == "bridge":
			if e.seen: _yard_add(e, 1 if e.hp / e.def.hp < 0.5 else 0)
			continue
		if e.is_unit:
			if not big.has_point(p):
				_shown.erase(e.id)
				continue
			if not S.visible_to_player(e): continue
			_glide(e)
			p = ent_pos(e)
			if not big.has_point(p): continue
		elif not big.has_point(p) or not S.visible_to_player(e): continue
		var it: Item = null
		if not e.is_unit:   # tinch bino (minorasi va aylanuvchi qismi yo'q): holati o'zgarmaguncha tayyori olinadi
			it = _calm_it.get(e.id)
			if it and it.e == e and it.mark == _calm_mark(e):
				if e.kind != "wall" or e.afloat: _yard_add(e, 0)
				dyn.append(it)
				continue
		it = Item.new()
		it.e = e
		it.d = _depth(U.to_world(p)) if e.is_unit else e.x + e.y   # ko'rsatilgan joyidan: qabul joyiga kirgan samosval zavoddan oldinda
		it.pos = p.round() if not e.is_unit or _shown[e.id][3] else p
		if e.is_unit:
			_unit_parts(it)
			if not e.infantry and not e.naval and not e.is_air() and e.kind != "arty": _track(e)   # arty oyoqda yuradi
		else:
			_building_parts(it)
			if e.built >= 1 and _calm_kind(e):
				it.mark = _calm_mark(e)
				_calm_it[e.id] = it
			if e.kind != "wall" or e.afloat: _yard_add(e, 0)
		if e.is_air() and (not e.landed or _gaits.has(e.id) and _gaits[e.id][7] > LOW): _air.append(it)
		else:
			# qo'ngan samolyot aerodrom ustida turadi: orqa maydonchadagisi ham binodan keyin chiziladi
			var base := S.get_ent(e.home) if e.is_air() and e.home else null
			if base and absf(base.x - e.x) < 60 and absf(base.y - e.y) < 45: it.d = base.x + base.y + 1 + (it.d - base.x - base.y) * 0.01
			dyn.append(it)
	_add_loose(dyn)
	_join_tracks()
	var by_d := func(a: Item, b: Item) -> bool: return a.d < b.d
	dyn.sort_custom(by_d)
	_air.sort_custom(by_d)
	_ground = dyn
	_pick_near(big)
	_spread()
	_ore.clear()
	var ov := view.grow(40)
	_add_ore()
	var n2 := S.ore.size()
	for j in range(_ore_keys.bsearch((int(ov.position.y * 2 / T) - 2) * n2), _ore_keys.bsearch((int(ov.end.y * 2 / T) + 2) * n2)):
		var i := _ore_keys[j] % n2
		var left := S.ore[i]
		if (left <= 0 and not _ore_got.has(i)) or not S.explored[i]: continue
		var p := U.to_screen((i % S.W) * T + T / 2.0, (i / S.W) * T + T / 2.0)
		if not ov.has_point(p): continue
		var o: Array = _ore_got.get(i, [])
		if o.is_empty() or o[3] != left:
			o = _ore_change(i, o, p)
			_ore_got[i] = o
		if not _ore_anim.is_empty() and _ore_anim.has(i): _ore_blend(i, o)
		elif left > 0: _ore.append(o)
	_ore_ov = ov
	_update_fog()
	if _yard != _yard_was:
		_yard_was = _yard.duplicate()
		_lay_yard()
	for n: Node2D in [_shadows, _upper, _fx, _over]: n.queue_redraw()
	# og'ir jangda yerdagi va nurli qatlam navbat bilan, kadr oralab yangilanadi (tanlov doirasi birlikdan qolmasin)
	_turn = not _turn
	if ease_ == 0 or _turn or not selected.is_empty(): for n: Node2D in [_marks, _decals]: n.queue_redraw()
	if ease_ == 0 or not _turn: _glow.queue_redraw()

## Birlikning chizish tartibi. Kvadrat bo'lmagan bino yonida (Aerodrom 3x2) x + y yetmaydi: qaysi yonida turgani hal qiladi
func _depth(w: Vector2) -> float:
	var d := w.x + w.y
	for o: Vector2 in [Vector2(-22, 0), Vector2(22, 0), Vector2(0, -22), Vector2(0, 22)]:
		var x := floori((w.x + o.x) / T)
		var y := floori((w.y + o.y) / T)
		if x < 0 or y < 0 or x >= S.W or y >= S.H: continue
		var id := S.bld[y * S.W + x]
		if not id: continue
		var b := S.get_ent(id)
		if b == null or b.w == b.h: continue
		var c := b.x + b.y
		if w.x >= (b.tx + b.w) * T or w.y >= (b.ty + b.h) * T: d = maxf(d, c + 0.5)
		elif w.x <= b.tx * T or w.y <= b.ty * T: d = minf(d, c - 0.5)
	return d

const LOOSE: Array[String] = ["hulk", "ruin", "timber", "rocks", "sink"]
## Obyekt emas, lekin yerda turadi: burg'i, yonayotgan korpus, qulayotgan bino, daraxt va qoya ham boshqalar bilan bir tartibda chiziladi
func _add_loose(to: Array[Item]) -> void:
	for w in S.wells:
		var p := _visible_tile_pos(w)
		if not S.explored[w] or not view.grow(80).has_point(p): continue
		var it := Item.new()
		it.d = (w % S.W + w / S.W + 1) * T
		it.pos = p
		_part(it, _well_key(w), p)
		to.append(it)
	var big := view.grow(200)
	for f in S.effects:
		if not f.type in LOOSE or f.t < 0 and f.type != "ruin" or f.type == "ruin" and f.t + _time_lag() >= RUIN: continue
		if (f.type == "timber" or f.type == "rocks") and not S.explored[f.tile]: continue
		var it := Item.new()
		it.fx = f
		it.d = f.x2 + f.y2 if f.type == "rocks" else f.x + f.y
		it.pos = U.to_screen(f.x, f.y).round()
		if big.has_point(it.pos): to.append(it)

func _draw_loose(n: Node2D, it: Item) -> void:
	var f := it.fx
	if f.is_empty():
		for q: Array in it.parts: _blit(n, q[0], q[2])
		return
	match f.type:
		"ruin": _draw_ruin(n, f, maxf(0, f.t + _time_lag()))
		"hulk":
			var key := "u|%s|%d|%d|0|0|1" % [Sprites.skin(DB.units[f.kind].get("hull", f.kind), f.team), DB.team_id(f.team), Sprites.qdir(f.dir)]
			if Sprites.has(key): _burnt(n, Sprites.pair(key)[0], it.pos, clampf((f.dur - f.t) / 3, 0, 1), f.team)
		"sink": _draw_sink(n, f, it.pos)
		"timber":   # qulayotgan daraxt: tezlashib yotadi, keyin yo'qoladi
			var k := minf(1, f.t / 0.7)
			n.draw_set_transform(it.pos, k * k * 1.35 * f.side)
			_blit(n, Sprites.pair(_tree_key(S, look.pre, f.tile, f.tree))[0], Vector2.ZERO, clampf((f.dur - f.t) / 0.6, 0, 1))
		"rocks":   # ikki qoya labdan dumalab, pastda sakrab to'xtaydi va asta yo'qoladi
			for q in 2:
				var w := clampf((f.t - q * 0.12) / Sim.ROCK_FALL, 0, 1)
				var b := clampf((f.t - q * 0.12 - Sim.ROCK_FALL) / 0.3, 0, 1)
				var at := _rock_pos(f.tile % S.W, f.tile / S.W, q).lerp(Vector2(f.x2 + q * 22 - 11, f.y2 - q * 14 + 7), w * (0.4 + 0.6 * w))
				n.draw_set_transform((U.to_screen(at.x, at.y) - Vector2(0, sin(w * PI) * 10 + sin(b * PI) * 5)).round())
				_blit(n, Sprites.pair(_rock_key(look, f.tile % S.W, f.tile / S.W, q))[0], Vector2.ZERO, clampf((f.dur - f.t) / 1.5, 0, 1))
	n.draw_set_transform(Vector2.ZERO)

## Obyektlar qatlami ekran bo'ylab yupqa bo'laklarga (BAND) bo'lingan: har biri alohida tugun, chuqurlik tartibida.
## Faqat jonli obyekt turgan (yoki hozirgina ketgan) bo'laklar qayta chiziladi, qolgan daraxt va qoyalar videokartada tayyor turadi.
const BAND := 24.0   # x + y bo'yicha qalinligi
var _bands: Array[Node2D] = []
var _band_still: Array[Array] = []   # bo'lakdagi daraxt va qoyalar
var _band_live: Array[Array] = []    # shu kadrdagi jonli obyektlar
var _band_used := PackedInt32Array()
var _band0 := 0
var _yard := PackedInt64Array()      # ko'prik va bino yonidagi yer: shu ro'yxat o'zgarsagina qayta chiziladi
var _yard_was := PackedInt64Array()
var _yard_e: Array[Ent] = []

func _band_of(d: float) -> int:
	return clampi(floori(d / BAND) - _band0, 0, _bands.size() - 1)

func _spread() -> void:
	var was := _band_used
	_band_used = PackedInt32Array()
	for k in was: _band_live[k].clear()
	for it in _ground:
		var k := _band_of(it.d)
		if _band_live[k].is_empty(): _band_used.append(k)
		_band_live[k].append(it)
	for k in was: _bands[k].queue_redraw()
	for k in _band_used: _bands[k].queue_redraw()

func _fill_bands() -> void:
	var from := floori(_near_r.position.y * 2 / BAND) - 1
	var need := ceili(_near_r.size.y * 2 / BAND) + 3
	while _bands.size() < need:
		var n := Node2D.new()
		n.use_parent_material = true
		n.draw.connect(func() -> void: _draw_band(_bands.find(n)))
		_objects.add_child(n)
		_bands.append(n)
		_band_still.append([])
		_band_live.append([])
	# kamera yuqori-pastga siljidi: ekrandan chiqqan bo'laklar narigi chetga o'tadi, qolganlari chizilganicha joyida qoladi
	var by := from - _band0
	if absi(by) < _bands.size():
		for i in absi(by):
			if by > 0:
				_objects.move_child(_bands[0], _objects.get_child_count() - 1)
				_bands.push_back(_bands.pop_front())
				_band_still.push_back(_band_still.pop_front())
				_band_live.push_back(_band_live.pop_front())
			else:
				_objects.move_child(_bands[-1], 0)
				_bands.push_front(_bands.pop_back())
				_band_still.push_front(_band_still.pop_back())
				_band_live.push_front(_band_live.pop_back())
		var used := PackedInt32Array()
		for k in _band_used: used.append(posmod(k - by, _bands.size()))
		_band_used = used
	_band0 = from
	_band_new.clear()
	for i in _bands.size(): _band_new.append([])
	for s in _near: _band_new[_band_of(s.d)].append(s)

func _draw_band(k: int) -> void:
	if S == null: return
	var live := _band_live[k]
	var i := 0
	for s: Item in _band_still[k]:
		while i < live.size() and live[i].d <= s.d:
			_draw_item(_bands[k], live[i])
			i += 1
		_blit(_bands[k], s.parts[0][0], s.pos)
	while i < live.size():
		_draw_item(_bands[k], live[i])
		i += 1

func _draw_still_shadows() -> void:
	if S == null: return
	for s in _near: if s.parts[0][1]: _blit(_still_shadows, s.parts[0][1], s.pos)

## Yangi paydo bo'lgan ruda kataklari ro'yxatga o'z joyiga qo'shiladi (ro'yxat ekranda yuqoridan pastga saralangan)
func _add_ore() -> void:
	var n := S.ore_seen.size()
	if n == _ore_keys.size(): return
	var fresh: Array = S.ore_seen.keys().slice(_ore_keys.size())
	for i: int in fresh:
		var k := (i % S.W + i / S.W) * S.ore.size() + i
		if fresh.size() <= 50: _ore_got[i] = [[null, null], _visible_tile_pos(i), 0, 0]   # o'yin davomida unib chiqqani: bo'sh joydan o'sadi
		if fresh.size() > 50: _ore_keys.append(k)
		else: _ore_keys.insert(_ore_keys.bsearch(k), k)
	if fresh.size() > 50: _ore_keys.sort()

## Ekran atrofidagi daraxt, qoya va suv kataklari: faqat kamera siljiganda yoki ko'rinish yangilanganda qayta tanlanadi
var _picked := false   # shu kadrda daraxtlar qayta tanlandi: tuman keyingi kadrga qoladi
func _pick_near(big: Rect2) -> void:
	_picked = false
	var out := not _near_r.encloses(big)   # tayyor sohadan chiqib ketdi (sakrash, birinchi kadr): kutib bo'lmaydi
	if _job == 0 or out and not _job_r.encloses(big):
		var fresh := _near_wood != S.wood_ver or _near_ver != S.vis_ver and _near_exp != S.explored
		_near_ver = S.vis_ver
		if not fresh and _near_r.encloses(big.grow(NEAR_EDGE)): return
		_job_r = _near_r if _near_r.encloses(big.grow(NEAR_EDGE)) else big.grow(NEAR)
		_near_exp = S.explored.duplicate()   # yangi joy ochilmagan bo'lsa ro'yxat ham o'zgarmaydi
		_near_wood = S.wood_ver
		_job = 1
		_job_i = _static_y.bsearch(_job_r.position.y - 2)
		_job_n = _static_y.bsearch(_job_r.end.y + 2)
		_job_still = []
		_job_stumps.clear()
		_job_water.clear()
	_picked = out   # og'ir (birdaniga) tanlov bo'lsa tuman keyingi kadrga qoladi
	var until := Time.get_ticks_usec() + room
	while _job and (out or Time.get_ticks_usec() < until):
		_near_step(out)
		if _job == 3 and not out: break   # bo'laklarni chizishning o'zi ham vaqt oladi: kadrda bittadan ulush

## Yaqin atrof ro'yxatini yangilashning bitta bo'lagi: daraxt va qoyalar, suv, so'ng chizish bo'laklari
func _near_step(all: bool) -> void:
	if _job == 1:
		var stop := mini(_job_i + 60, _job_n)
		while _job_i < stop:
			var s := _statics[_job_i]
			_job_i += 1
			if not _job_r.has_point(s.pos) or not _near_exp[s.tile]: continue
			if s.tree == PROP:
				if S.terrain[s.tile] == U.Ter.TREE: _job_still.append(s)
			elif s.tree < 0 or S.tree_up(s.tile, s.tree): _job_still.append(s)
			elif s.tree != Sim.ROCK_K and not S.bld[s.tile]: _job_stumps.append(s.pos)
		if _job_i >= _job_n:
			_job = 2
			_job_i = _water_y.bsearch(int(_job_r.position.y * 2 / T) - 1)
			_job_n = _water_y.bsearch(int(_job_r.end.y * 2 / T) + 2)
	elif _job == 2:
		var stop := mini(_job_i + 120, _job_n)
		while _job_i < stop:
			var i := _water[_job_i]
			_job_i += 1
			if _near_exp[i] and _job_r.has_point(U.to_screen(i % S.W * T, i / S.W * T)): _job_water.append(i)
		if _job_i >= _job_n:
			_job = 3
			_job_i = 0
			_near = _job_still
			_near_r = _job_r
			_stumps = _job_stumps.duplicate()
			_near_water = _job_water.duplicate()
			_fill_bands()
	else:
		# ekrandagi qismi eskisida ham, yangisida ham bir xil: bo'laklar navbat bilan yangilansa ham ko'zga ko'rinmaydi
		var left := 5
		while _job_i < _bands.size() and (all or left > 0):
			if _band_still[_job_i] != _band_new[_job_i]:
				_band_still[_job_i] = _band_new[_job_i]
				_bands[_job_i].queue_redraw()
				left -= 1
			_job_i += 1
		if _job_i >= _bands.size() and (all or left == 5):   # soyalar o'z kadrida
			_still_shadows.queue_redraw()
			_job = 0

const TRACK_LIFE := 14.0
const TRACK_MAX := 900

## Texnika har 7 pikselda ikki g'ildirak izini qoldiradi
func _track(e: Ent) -> void:
	if quality == 0: return
	var p := Vector2(e.x, e.y)
	var side := Vector2.from_angle(e.dir + PI / 2) * e.radius * 0.55
	var l := U.to_screen(p.x + side.x, p.y + side.y)
	var r := U.to_screen(p.x - side.x, p.y - side.y)
	var old: Array = _track_at.get(e.id, [])
	if not old.is_empty() and old[0].distance_squared_to(p) < 49: return
	_track_at[e.id] = [p, l, r]
	# ko'rinmay qolgan bo'lsa yoki ko'prikda iz uzilib qoladi
	if old.is_empty() or old[0].distance_squared_to(p) > 1200: return
	var i := S.tile_of(p.x, p.y)
	if i < 0 or i >= S.terrain.size() or S.terrain[i] == U.Ter.WATER: return
	_tracks.append([S.time, old[1], l, old[2], r])
	if _tracks.size() > TRACK_MAX: _tracks = _tracks.slice(TRACK_MAX / 5)

## Izlar yoshi bo'yicha uch guruhga (yangi, o'rta, xira) yig'iladi: har guruh bitta chizish buyrug'i
func _join_tracks() -> void:
	if Time.get_ticks_msec() - _track_t < 200: return
	_track_t = Time.get_ticks_msec()
	while not _tracks.is_empty() and S.time - _tracks[0][0] > TRACK_LIFE: _tracks.pop_front()
	for l in _track_lines: l.clear()
	for q in _tracks: _track_lines[clampi(int((S.time - q[0]) / TRACK_LIFE * 3), 0, 2)].append_array(PackedVector2Array([q[1], q[2], q[3], q[4]]))
	if _track_at.size() > 600: _track_at.clear()

func _update_fog() -> void:
	var k := clampf((Time.get_ticks_msec() - _fog_t) / 200.0, 0, 1)
	_fog_mat.set_shader_parameter("k", k)
	# oldingi o'tish tugamaguncha yangisi boshlanmaydi: chet sakrab ketmasin (tez o'yinda ham)
	if _fog_ver == S.vis_ver or (_fog_ver >= 0 and (k < 1 or _picked)): return
	_fog_ver = S.vis_ver
	var fw := S.W + 4
	var vis := S.vis[0]
	var expl := S.explored
	var first := _fog_d.is_empty()
	if first:
		if _fog_got.is_empty(): _fog_got = _dark(S)
		_fog_d = _fog_got[0].duplicate()
		_fog_rim = _fog_got[1]
	# avval butun qator, keyin 16 katakli bo'laklar oldingi holat bilan solishtiriladi (slice va == tez)
	for y in S.H:
		var a := y * S.W
		if not first and vis.slice(a, a + S.W) == _fog_vis.slice(a, a + S.W) and expl.slice(a, a + S.W) == _fog_exp.slice(a, a + S.W): continue
		for x0 in range(0, S.W, 16):
			var p := a + x0
			var q := a + mini(x0 + 16, S.W)
			if not first and vis.slice(p, q) == _fog_vis.slice(p, q) and expl.slice(p, q) == _fog_exp.slice(p, q): continue
			var o := ((y + 2) * fw + 2 + x0) * 2 + 1
			for i in range(p, q):
				_fog_d[o] = 0 if vis[i] or S.terrain[i] == 5 else 120 if expl[i] else 255
				o += 2
	if not first and vis == _fog_vis and expl == _fog_exp: return
	_fog_vis = vis.duplicate()
	_fog_exp = expl.duplicate()
	for i in range(0, _fog_rim.size(), 2): _fog_d[_fog_rim[i]] = _fog_d[_fog_rim[i + 1]]
	var im := Image.create_from_data(fw, S.H + 4, false, Image.FORMAT_LA8, _fog_d)
	if fog_tex: fog_tex.update(im)
	else:
		fog_tex = ImageTexture.create_from_image(im)
		_fog_buffers(im.get_size())
	# navbat bilan ikki tekstura: yangi holat bo'sh turganiga chiziladi, ekrandagisi eskisi bo'lib qoladi
	_fog_i = 1 - _fog_i
	_fog_vp[_fog_i].render_target_update_mode = SubViewport.UPDATE_ONCE
	_fog_mat.set_shader_parameter("cur", _fog_vp[_fog_i].get_texture())
	_fog_mat.set_shader_parameter("prev", _fog_vp[_fog_i if first else 1 - _fog_i].get_texture())
	if not first:
		_fog_t = Time.get_ticks_msec()
		_fog_mat.set_shader_parameter("k", 0.0)

const FOG_K := 4   # silliq tumanda katakka to'g'ri keladigan nuqtalar

func _fog_buffers(sz: Vector2i) -> void:
	for v in _fog_vp: v.queue_free()
	_fog_vp.clear()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/fog.gdshader")
	mat.set_shader_parameter("cur", fog_tex)
	for n in 2:
		var v := SubViewport.new()
		v.size = sz * FOG_K
		v.disable_3d = true
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var r := ColorRect.new()
		r.size = v.size
		r.material = mat
		v.add_child(r)
		add_child(v)
		_fog_vp.append(v)
	# fog_tex ning o'zi qo'yilmasin: sprite teksturasi sifatida silliqlanmay o'qiladi va chet miltillaydi
	_fog.texture = ImageTexture.create_from_image(Image.create_empty(sz.x, sz.y, false, Image.FORMAT_L8))   # faqat o'lchami kerak
	_fog.transform = Transform2D(Vector2(T, T / 2.0), Vector2(-T, T / 2.0), Vector2(0, -2 * T))

## Xarita chetidan tashqaridagi 3 qator katak eng yaqin haqiqiy katak tumanini oladi.
## Aks holda silliqlash tashqaridagi qiymatni ichkariga yoyadi: ochilmagan chet ko'rinib qoladi yoki ochilgani qorayadi.
## Hech narsa ochilmagan tuman rasmi va xarita chetidagi kataklar
static func _dark(q: Sim) -> Array:
	var d := PackedByteArray()
	d.resize((q.W + 4) * (q.H + 4) * 2)
	for i in range(1, d.size(), 2): d[i] = 255
	return [d, _rim(q, q.W + 4, q.H + 4)]

static func _rim(S: Sim, fw: int, fh: int) -> PackedInt32Array:
	var src := PackedInt32Array()
	src.resize(fw * fh)
	src.fill(-1)
	var edge: Array[int] = []
	for y in S.H:
		for x in S.W:
			if S.terrain[y * S.W + x] == 5: continue
			var c := (y + 2) * fw + x + 2
			src[c] = c
			edge.append(c)
	var out := PackedInt32Array()
	for step in 3:
		var next: Array[int] = []
		for c in edge:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var x := c % fw + d.x
				var y := c / fw + d.y
				if x < 0 or y < 0 or x >= fw or y >= fh or src[y * fw + x] >= 0: continue
				src[y * fw + x] = src[c]
				next.append(y * fw + x)
				out.append_array([(y * fw + x) * 2 + 1, src[c] * 2 + 1])
		edge = next
	return out

func _part(it: Item, key: String, pos: Vector2, a := 1.0) -> void:
	_put(it, Sprites.pair(key), pos, a)

func _put(it: Item, p: Array, pos: Vector2, a := 1.0) -> void:
	it.parts.append([p[0], p[1], pos, a])

var clock := -1.0   # sinov soatni o'zi suradi: haqiqiy vaqtni kutib o'tirmaydi

## Birlikning ekranda ko'rsatilgan harakati (kadrlar vaqtdan emas, shundan olinadi):
## [joyi, bosgan masofasi, tezligi, yo'nalishi, vaqti, burilish tezligi, og'ish kadri, balandligi, minora yo'nalishi, og'ishi, og'ish nishoni, kuzov ko'tarilishi,
## tik turibdimi, chizilayotgan yo'nalishi, orqaga surilgani]
func _gait(e: Ent) -> Array:
	var at := U.to_world(ent_pos(e))
	var t := clock if clock >= 0 else Time.get_ticks_usec() / 1e6
	var g: Array = _gaits.get(e.id, [])
	if g.is_empty() or t - g[4] > 0.5 or at.distance_squared_to(g[0]) > 900:
		g = [at, float(e.id * 7 % 40), 0.0, e.dir, t, 0.0, 0, e.alt(), e.tdir, Vector2.ZERO, 0, 0.0, true, e.dir, 0.0]
		_gaits[e.id] = g
	var dt: float = t - g[4]
	if not _still and dt > 0:
		var d: Vector2 = at - g[0]
		var was: float = g[3]
		g[3] = U.turn(was, e.dir, 14 * dt) if e.infantry else lerp_angle(was, e.dir + sin(clk * 0.8 + e.id) * 0.5, 1 - exp(-dt * 5)) if _digs(e) else lerp_angle(was, e.dir, 1 - exp(-dt * 20))
		if e.kind == "harvester":
			var dock: Array = _dock_at.get(e.id, [])
			if dock:
				# oldinga yurganda yurgan tomoniga qaraydi, orqaga kirganda va to'kkanda — tashqariga
				if dock[2] >= TURN and dock[2] <= DUMP: g[3] = U.turn(was, dock[3], 5 * dt)
				elif d.length() > 12 * dt: g[3] = U.turn(was, d.angle(), 5 * dt)
				else: g[3] = was
			g[11] = _tip(g[11], e, U.ang_diff(g[3], dock[3]) if dock and dock[2] == DUMP else PI, dt)
		g[8] = lerp_angle(g[8], e.tdir, 1 - exp(-dt * 24))
		var turn := U.ang_diff(was, g[3])
		var go := d.dot(Vector2.from_angle(g[3]))   # orqaga surilsa, oyoq ham orqaga yuradi
		if not e.infantry and go >= 0: go = maxf(go, absf(turn) * e.radius * 0.6)   # joyida burilganda ham zanjir aylanadi
		# tiqilinchda bir-ikki piksel orqaga turtilgan birlikning oyog'i orqaga yurmaydi, chinakam surilganda yuradi
		if go < 0:
			g[14] = minf(g[14] - go, 9)
			if g[14] < 5: go = 0
		else: g[14] = maxf(0, g[14] - go)
		g[1] += go
		g[2] = lerpf(g[2], d.length() / dt, 1 - exp(-dt * 14))
		# tezligi chegarada tebransa, kadr miltillamasin; yo'nalish ham qo'shni kadrga faqat aniq o'tganda almashadi
		g[12] = g[2] < (9.0 if g[12] else 3.0)
		var sector := TAU / (16 if e.infantry else 32)
		if absf(U.ang_diff(g[13], g[3])) > sector * 0.68: g[13] = roundf(g[3] / sector) * sector
		g[0] = at
		g[5] = lerpf(g[5], turn / dt, 1 - exp(-dt * 10))
		g[7] = move_toward(g[7], e.alt(), 90 * dt)
		if not e.infantry and Sprites.models[Sprites.look(e)].has("tilts"):
			# og'ish silliq o'zgaradi, eng yaqin kadri chiziladi
			var tilts: Array = Sprites.models[Sprites.look(e)].tilts
			g[10] = _tilt(e, g)
			g[9] = (g[9] as Vector2).lerp(Vector2(tilts[g[10]][0], tilts[g[10]][1]), 1 - exp(-dt * 11))
			var near := INF
			for i in tilts.size():
				var far: float = g[9].distance_squared_to(Vector2(tilts[i][0], tilts[i][1])) * (0.8 if i == g[6] else 1.0)
				if far < near:
					near = far
					g[6] = i
	g[4] = t
	return g

## Og'ish kadri: 1 — o'ngga, 2 — chapga burilish; havoda 3 — oldinga uchish; kemada 3 va 4 — to'lqinda tumshug'i past va baland
func _tilt(e: Ent, g: Array) -> int:
	if g[2] > (10.0 if e.naval else 20.0) and absf(g[5]) > (0.35 if g[10] == 1 or g[10] == 2 else 0.8): return 1 if g[5] > 0 else 2
	if e.naval:
		var w := sin(g[1] / 9.0) if g[2] > 10 else 0.0
		return 3 if w < -0.5 else 4 if w > 0.5 else 0
	return 3 if g[2] > 40 and Sprites.models[Sprites.look(e)].tilts[3][1] == 0 else 0

## [yurish siklining qismi yoki -1 (oyoqli birlik turibdi), yo'nalish]; to'silib qolgan birlik joyida yugurmaydi
func _walk(e: Ent) -> Array:
	var g := _gait(e)
	var m: Dictionary = Sprites.models[Sprites.look(e)]
	# zanjir va g'ildirak to'xtagan holatida qoladi, oyoqli birlik esa tik turadi
	var stand: bool = g[12] and (e.infantry or m.legs > 0)
	return [fposmod(g[1] / m.stride, 1.0) if m.stride > 0 and not stand else -1.0, g[13]]

## Suvdagi robot: gavdasi DIP pikselga cho'kadi, suv ostidagi qismi kesiladi, soyasi yo'q
const DIP := 8
var _dips := {}
func _dipped(p: Array) -> Array:
	var s: Sprites.Spr = p[0]
	if not _dips.has(s):
		var o := Sprites.Spr.new()
		o.page = s.page
		o.off = s.off
		o.src = Rect2(s.src.position, Vector2(s.src.size.x, minf(s.src.size.y, 1 - s.off.y)))   # oyog'i turgan nuqtadan DIP piksel yuqorida kesiladi
		o.src.size.y = maxf(4, minf(o.src.size.y, s.src.size.y - DIP))
		_dips[s] = [o, null]
	return _dips[s]

const LOW := 6.0   # shundan pastda samolyot yerda turgan sprite bilan chiziladi

func _unit_parts(it: Item) -> void:
	var e := it.e
	if e.naval: it.pos.y += sin(clk * 2 + e.id) * 0.8
	var al := 0.2 if S.under_bridge(e) else 0.4 if e.cloaked else 1.0   # ko'prik ostidagisi ustidan bilinar-bilinmas ko'rinadi
	if e.infantry:
		if e.is_air(): it.pos.y += sin(clk * 3 + e.id) * 1.2
		var w := _walk(e)
		var pic: Array = Sprites.unit_pair(e, clk, w[0], w[1])
		if S.wading(e): _put(it, _dipped(pic), it.pos + Vector2(0, DIP), al)
		else: _put(it, pic, it.pos, al)
		return
	var m: Dictionary = Sprites.models[Sprites.look(e)]
	var pos := it.pos
	var lean := Vector2.ZERO
	if m.has("tilts"):
		var g := _gait(e)
		var low: bool = e.is_air() and g[7] <= LOW
		if e.is_air(): pos.y += (3.0 if low else e.def.get("hover", 40.0)) - g[7]   # uchish va qo'nishda silliq ko'tariladi, tushadi
		_put(it, Sprites.unit_pair(e, clk, -1.0, g[13], g[6], low), pos, al)
		if pos != it.pos: it.parts[0].append(it.pos + Sprites.fall(it.pos.y - pos.y))   # soyasi ham birlikka yaqinlashadi (yorug'lik yo'nalishi bo'yicha)
		if not low: lean = Vector2(m.tilts[g[6]][0], m.tilts[g[6]][1])
		if m.has("wake"): _wake(e, g, m.wake)
	else:
		var w := _walk(e)
		_put(it, Sprites.unit_pair(e, clk, w[0], w[1], ceili(_gaits[e.id][11] * 4)), pos, al)
	var pv: Variant = m.turret
	var seen: Array = _gaits[e.id]
	var turn := Sprites.qdir(seen[13]) / 32.0 * TAU
	if pv != null:
		var o := Vector2(pv[0], pv[1]).rotated(turn) + _recoil(e, seen[8])
		_put(it, Sprites.turret_pair(Sprites.look(e), DB.team_id(e.owner), Sprites.qdir(seen[8])), pos + U.to_screen(o.x, o.y, lean.dot(Vector2(pv[0], pv[1])) - _sink(e, m)).round(), al)
	var k := 0
	for r: Array in m.get("rotors", []):
		var o := Vector2(r[0], r[1]).rotated(turn)
		_put(it, Sprites.rotor_pair(posmod(int(clk * 30) + e.id + k, 4), r.size() > 3), pos + U.to_screen(o.x, o.y, lean.dot(Vector2(r[0], r[1]))).round(), 0.7)
		k += 1

const WAKE_LIFE := 2.6
var _wakes := {}   # kema id -> [[vaqt, joyi, yon yo'nalishi, eni, kuchi], ...]

## Kema ortidagi iz: faqat ko'rinish, har 6 pikselda bitta nuqta
func _wake(e: Ent, g: Array, size: Array) -> void:
	var l: Array = _wakes.get_or_add(e.id, [])
	if g[2] < 8: return
	var f := Vector2.from_angle(e.dir)
	var at: Vector2 = g[0] - f * size[0] * 0.8
	if l.is_empty() or l[-1][1].distance_squared_to(at) >= 36: l.append([S.time, at, f.orthogonal(), size[1], clampf(g[2] / e.def.speed, 0, 1) * (0.35 if e.cloaked else 1.0)])

func _on_water(p: Vector2) -> bool:
	var x := floori(p.x / T)
	var y := floori(p.y / T)
	return x >= 0 and y >= 0 and x < S.W and y < S.H and S.terrain[y * S.W + x] == U.Ter.WATER

func _draw_wakes(n: Node2D) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var mid := PackedVector2Array()
	var mid_cols := PackedColorArray()
	var foam := Color(look.foam)
	for id: int in _wakes.keys():
		var l: Array = _wakes[id]
		while not l.is_empty() and (S.time - l[0][0] > WAKE_LIFE or l[0][0] > S.time): l.pop_front()
		if l.is_empty():
			_wakes.erase(id)
			continue
		for i in range(1, l.size()):
			var a: Array = l[i - 1]
			var b: Array = l[i]
			if a[1].distance_squared_to(b[1]) > 900: continue
			var age := maxf(0, clk - a[0])
			var young := maxf(0, clk - b[0])
			var c := Color(foam, 0.6 * (1 - age / WAKE_LIFE) * b[4])
			for s: float in [-1, 1]:   # ikki yonga yoyiladigan to'lqin
				var p: Vector2 = a[1] + a[2] * s * (a[3] * 0.6 + age * 6)
				var q: Vector2 = b[1] + b[2] * s * (b[3] * 0.6 + young * 6)
				if not _on_water(p) or not _on_water(q): continue
				pts.append_array([U.to_screen(p.x, p.y), U.to_screen(q.x, q.y)])
				cols.append(c)
			if age < 1.1:   # vint ortidagi ko'pik
				mid.append_array([U.to_screen(a[1].x, a[1].y), U.to_screen(b[1].x, b[1].y)])
				mid_cols.append(Color(foam, 0.5 * (1 - age / 1.1) * b[4]))
	# suv kechayotgan robot atrofidagi halqa
	for it in _ground:
		if it.e == null or not it.e.infantry or not S.wading(it.e): continue
		var p := it.pos + Vector2(0, 2)
		var w := 8.0 + sin(clk * 4 + it.e.id) * 1.0
		pts.append_array([p + Vector2(-w, 0), p + Vector2(-2, 2), p + Vector2(w, 0), p + Vector2(2, 2)])
		cols.append_array([Color(foam, 0.8), Color(foam, 0.8)])
	# tumshuqdagi to'lqin
	for it in _ground:
		if it.e == null or not it.e.naval or not it.e.is_unit: continue
		var g: Array = _gaits.get(it.e.id, [])
		if g.is_empty() or g[2] < 8: continue
		var size: Array = Sprites.models[Sprites.look(it.e)].wake
		var f := Vector2.from_angle(it.e.dir)
		var tip: Vector2 = g[0] + f * (size[0] + 1.5)
		var k: float = clampf(g[2] / it.e.def.speed, 0, 1) * (0.35 if it.e.cloaked else 1.0)
		for s: float in [-1, 1]:
			var q: Vector2 = g[0] + f * size[0] * (0.25 + 0.12 * sin(g[1] / 5.0)) + f.orthogonal() * s * (size[1] + 2.5)
			if not _on_water(tip) or not _on_water(q): continue
			pts.append_array([U.to_screen(tip.x, tip.y), U.to_screen(q.x, q.y)])
			cols.append(Color(foam, 0.75 * k))
	if not mid.is_empty(): n.draw_multiline_colors(mid, mid_cols, 4)
	if not pts.is_empty(): n.draw_multiline_colors(pts, cols, 1.5)

## Dvigatel alangasi: uzunligi tezlikka qarab, sal titraydi
func _draw_flames() -> void:
	for it in _air:
		var m: Dictionary = Sprites.models[Sprites.look(it.e)]
		if not m.has("jets"): continue
		var g: Array = _gaits.get(it.e.id, [])
		if g.is_empty() or g[7] <= LOW: continue
		var turn := Sprites.qdir(g[3]) / 32.0 * TAU
		var back := Vector2.from_angle(turn + PI)
		var k: float = clampf(g[2] / it.e.def.speed, 0, 1)
		for j: Array in m.jets:
			var o := Vector2(j[0], j[1]).rotated(turn)
			var p := it.pos + U.to_screen(o.x, o.y, g[7] + j[2] + m.tilts[g[6]][0] * j[0] + m.tilts[g[6]][1] * j[1])
			var l := (2 + 9 * k) * (0.8 + 0.2 * sin(clk * 50 + j[1]))
			var tail := back * l
			_glow.draw_line(p, p + U.to_screen(tail.x, tail.y), Color(1, 0.5, 0.18, 0.55), 3)
			_glow.draw_line(p, p + U.to_screen(tail.x, tail.y) * 0.5, Color(1, 0.85, 0.6, 0.8), 1.5)

static var _tops := {}
## HP chizig'i balandligi tur bo'yicha o'zgarmas: qadam kadrlari bilan sakramasin
func _unit_top(e: Ent) -> float:
	var key := Sprites.look(e) + ("|" if e.landed else "")
	if not _tops.has(key): _tops[key] = Sprites.pair(Sprites.unit_key(e, 0.0, -1.0, 0.0))[0].off.y
	return _tops[key]

## Otganda minora keskin orqaga tepiladi, so'ng silliq joyiga qaytadi; og'ir qurolniki kuchliroq
func _recoil(e: Ent, dir := e.tdir) -> Vector2:
	if e.weapon.is_empty(): return Vector2.ZERO
	var k := maxf(clk - e.fired_t, 0) / clampf(e.weapon.rate * 0.6, 0.12, 0.45) if e.fired_t <= S.time else 1.0
	if k >= 1: return Vector2.ZERO
	return Vector2(-clampf(0.8 + e.weapon.rate * 0.9, 1.0, 3.5) * (1 - k) * (1 - k), 0).rotated(dir)

var _anims := {}   # bino id -> [minoraning ko'rsatilgan yo'nalishi, aylanuvchi qism kadri, vaqti]
const SPIN := {radar = 11.0, airfield = 11.0, superradar = 8.0, barracks = 20.0, derrick = 14.0, watchtower = 7.0}   # soniyasiga kadr (32 tasi bir aylanish)

## O'zimizniki energiyasiz qolsa to'xtaydi; raqibniki bu bilan oshkor qilinmaydi (chiroqlar kabi)
func _idle(e: Ent) -> bool:
	if e.def.power < 0 and e.def.get("defense", false) and e.owner != 2: return not Combat.powered(S, e)   # o'chgan minora hammada bilinadi
	return e.owner == 0 and e.def.power < 0 and S.players[0].low_power

func _anim(e: Ent) -> Array:
	var t := Time.get_ticks_usec() / 1e6
	var a: Array = _anims.get(e.id, [])
	if a.is_empty():
		a = [e.tdir, float(e.id * 5 % 32), t]
		_anims[e.id] = a
	var dt := minf(t - a[2], 0.1)
	a[2] = t
	if _still or dt <= 0: return a
	var want := e.tdir
	# nishon yo'q: minora atrofni kuzatib, sekin u yoq-bu yoqqa buriladi
	if not e.weapon.is_empty() and e.target == 0 and S.time - e.fired_t > 3 and not _idle(e): want += sin(clk * 0.45 + e.id * 1.7) * 0.75
	a[0] = U.turn(a[0], want, (7.0 if e.target else 1.2 if not e.weapon.is_empty() else 3.0) * dt)
	if (e.kind == "barracks" or not _idle(e)) and not (e.kind == "derrick" and e.owner == 2): a[1] = fposmod(a[1] + SPIN.get(e.kind, 10.0) * dt, 32)   # egasiz neft minorasi ishlamaydi
	return a

## O'tirgan artilleriyaning minorasi gavda bilan birga pastga tushadi
static func _sink(e: Ent, m: Dictionary) -> float:
	return float(m.sit[1 if e.dig >= 1 else 0]) if e.dig > 0 and m.has("sit") else 0.0

## Stvol uchi: [dunyodagi joyi, balandligi, yo'nalishi]; bo'sh — modelda minora yo'q
func _muzzle(id: int) -> Array:
	var e: Ent = S.by_id.get(id)
	if e == null or not Sprites.models.has(e.kind): return []
	var m: Dictionary = Sprites.models[Sprites.look(e)]
	if not m.has("muzzle"): return []
	var dir: float = _gaits[id][8] if e.is_unit and _gaits.has(id) else e.tdir if e.is_unit else _anims[id][0] if _anims.has(id) else e.tdir
	var o := Vector2(m.turret[0], m.turret[1])
	if e.is_unit: o = o.rotated(_gaits[id][3] if _gaits.has(id) else e.dir)
	return [U.to_world(ent_pos(e)) + o + Vector2.from_angle(dir) * m.muzzle[0], m.turret[2] + m.muzzle[1] - _sink(e, m), dir]

# Mo'rilar (tutun yoki bug'): [x, y, balandligi, kengligi]; nurlanadigan qismlar: [x, y, balandligi, radiusi, rangi]
const VENTS := {refinery = [-30, -30, 47, 1.0], geotherm = [-13, -12, 36, 1.8], factory = [0, -18, 46, 1.2],
	refinery_l = [33, -34, 60, 1.1], factory_l = [33, -36, 54, 1.3], power_l = [-17, -19, 51, 0.9]}
const ORBS := {tech_l = [0, 0, 40, 20, Color(1, 0.65, 0.25)], tech = [-2, -2, 26, 24, Color(0.35, 0.85, 1)], forcegen = [0, 0, 21, 16, Color(0.4, 0.9, 1)], vortex = [0, 0, 23, 13, Color(1, 0.5, 0.2)], orbital = [0, 0, 50, 12, Color(0.6, 0.6, 1)]}

## Qurilayotgan binoda chang va payvand uchqunlari, ishlayotganida mo'ri tutuni. Holatsiz: hammasi vaqtdan hisoblanadi
func _draw_works() -> void:
	for it in _ground:
		var e := it.e
		if e == null or e.kind == "wall": continue
		if e.is_unit:
			if e.kind == "harvester" and e.hs == "unload": _draw_dump(e)
			continue
		if e.built < 1:
			for i in 5:
				var h := U.hash2(e.id, i, 31)
				var k := fmod(clk * 1.3 + h, 1)
				var at := Vector2(h * 2 - 1, 1 if i % 2 else -1) if i < 3 else Vector2(1 if i % 2 else -1, h * 2 - 1)
				_spr("puff", e.id + i, it.pos + U.to_screen(at.x * e.w * 15, at.y * e.h * 15, 3 + k * 9), 18 + k * 24, 0.75 * (1 - k), h * 6)
			var n := int(clk * 14) + e.id
			if n % 3 != 0:
				var p := it.pos + U.to_screen((U.hash2(n / 4, e.id, 32) - 0.5) * e.w * 24, (U.hash2(n / 4, e.id, 33) - 0.5) * e.h * 24, 6 + e.built * 24)
				_spr("flash", n, p, 13, 1, n)
				_fx.draw_rect(Rect2((p + Vector2(n % 5 - 2, n % 4)).round(), Vector2.ONE), Color(1, 0.9, 0.6))
			continue
		_hurt(e, it.pos)
		var look_ := Sprites.look(e)
		if not VENTS.has(look_) or _idle(e) or e.hp < e.max_hp * 0.25: continue
		# zavod faqat texnika yasalayotganda tutaydi (raqibniki ko'rsatilmaydi)
		if e.kind == "factory" and (not S.friends(e.owner, 0) or S.players[e.owner].queues.vehicle.list.is_empty()): continue
		var v: Array = VENTS[look_]
		for i in 4:
			var k := fmod(clk * 0.32 + i / 4.0 + e.id * 0.37, 1)
			_spr("puff", e.id + i, it.pos + U.to_screen(v[0], v[1], v[2] + k * 24) + Vector2(k * k * 12, 0), (11 + k * 26) * v[3], 0.8 * (1 - k) * minf(1, k * 6), e.id + i + k)

## Bino shikasti (faqat ko'rinish): 0 — butun, 1 — tutayapti, 2 — teshilgan va yonyapti, 3 — burchagi qulagan, kuchli yong'in
static func hurt_of(e: Ent) -> int:
	var f := e.hp / e.max_hp
	return 0 if e.is_unit or e.built < 1 or e.kind == "wall" or e.kind == "bridge" or f >= 0.75 else 1 if f >= 0.5 else 2 if f >= 0.25 else 3

var _hurts := {}      # bino id -> oldingi shikast darajasi
var _breaks := {}     # bino id -> [boshlangan vaqti, darajasi]: yangi teshik ochilgan yoki burchagi qulagan payt
const BREAK := 1.3

## Olov va tutun chiqadigan joylar: modeldagi teshiklar (generator o'lchaydi), oxirgisi — qulagan burchak
func _wounds(e: Ent, lvl: int) -> Array:
	var look_ := Sprites.look(e)
	if e.kind == "house" and e.floors > 1: look_ = "house" + str(e.floors)
	var all: Array = Sprites.models.get(look_, {}).get("hurt", [])
	if all.is_empty(): return []
	return all.slice(0, lvl) if lvl < 3 else [all[-1]] + all.slice(0, mini(3, all.size() - 1))

func _hurt(e: Ent, pos: Vector2) -> void:
	var lvl := hurt_of(e)
	var was: int = _hurts.get(e.id, lvl)
	_hurts[e.id] = lvl
	if lvl > was and lvl > 1: _breaks[e.id] = [clk, lvl]
	if lvl == 0 or not S.visible_to_player(e): return
	var list := _wounds(e, lvl)
	var side: float = maxf(e.w, e.h)
	for i in list.size():
		var w: Array = list[i]
		var p := pos + U.to_screen(w[0], w[1], w[2])
		var v := e.id * 5 + i
		var hot := lvl == 3 or lvl == 2 and i == 0
		if _behind(p, e.x + e.y): continue
		# tutun ustuni: shikast og'irlashgani sari quyuq va baland
		var n := 4 if lvl == 1 else 7
		for j in n:
			var k := fmod(clk * (0.3 if lvl == 1 else 0.38) + j / float(n) + v * 0.31, 1)
			var up := k * (30 if lvl == 1 else 40 + 10 * lvl)
			_spr("puff" if lvl == 1 else "smoke", v + j * 2, p + Vector2(sin(k * 5 + v) * 3 + k * k * 14, -4 - up), (12 + k * 26) * (0.8 + side * 0.1) * (0.75 if lvl == 1 else 1.0 if hot else 0.7), (0.6 if lvl == 1 else 0.95) * (1 - k * k) * minf(1, k * 7), k)
		if not hot: continue
		var big := (12 + side * 1.6) * (1.0 if lvl == 3 else 0.8) * (1.25 if lvl == 3 and i == 0 else 1.0)
		for j in 3:
			var k := fmod(clk * 1.5 + j / 3.0 + v * 0.17, 1)
			_spr("fire", (v + j) * 2 + int(clk * 9 + j) % 4 * 2, p + Vector2((U.hash2(v, j, 51) - 0.5) * big * 0.9, 1 - k * big * 0.55), big * (1 - k * 0.55), 0.95 - k * 0.45)
		if lvl == 3 and quality > 0:   # uchqunlar
			var k := fmod(clk * 0.9 + v * 0.23, 1)
			_sparks(p - Vector2(0, 6), 16, k, v + int(clk * 0.9 + v * 0.23), 4, Color(1, 0.75, 0.35))
	var b: Array = _breaks.get(e.id, [])
	if b.is_empty(): return
	var t: float = clk - b[0]
	if t < 0 or t > BREAK:
		_breaks.erase(e.id)
		return
	for i in mini(list.size(), 1 if b[1] == 2 else 3):   # yorilish: chaqnash, parchalar, chang
		var w: Array = list[i]
		var q := t - i * 0.14
		if q < 0: continue
		var p := pos + U.to_screen(w[0], w[1], w[2])
		if q < 0.3: _spr("flash" if q < 0.08 else "fire", e.id + i, p, 26 + side * 4, 1 - q / 0.34)
		if q < 0.7: _debris(e.x + w[0], e.y + w[1], w[2], 9 + side * 2, q / 0.7, e.id * 3 + i, 10)
		var k := q / BREAK
		for j in 5:
			var a := j * 1.26 + e.id
			_spr("puff", (e.id + j) * 2, pos + U.to_screen(w[0] + cos(a) * k * 26, w[1] + sin(a) * k * 26, 3 + k * 10), (14 + side * 3) * (0.6 + k), 0.75 * (1 - k) * minf(1, k * 9))

func _draw_fans(n: Node2D, it: Item) -> void:
	var e := it.e
	if e.built < 1 or not Sprites.models.has(e.kind): return
	var turn := e.id * 0.7 if _idle(e) else clk * 9 + e.id
	for f: Array in Sprites.models[Sprites.look(e)].get("fans", []):
		var c := it.pos + U.to_screen(f[0], f[1], f[2])
		for i in 2:
			var d: Vector2 = Vector2.from_angle(turn + i * PI / 2) * f[3]
			var s := U.to_screen(d.x, d.y)
			n.draw_set_transform(c, s.angle())   # chiziq emas, sprite: chaqiruvlar bo'linmasin
			n.draw_texture_rect(Sprites.sheet, Rect2(-s.length(), -0.5, s.length() * 2, 1), false, Color(0.72, 0.73, 0.74))
	n.draw_set_transform(Vector2.ZERO)

func _draw_orbs() -> void:
	for it in _ground:
		if it.e and it.e.lock > 0 and not it.e.is_unit:   # relsli to'p zaryadlanmoqda: stvol uchi yorishadi
			var tip := _muzzle(it.e.id)
			if tip:
				var up := minf(1, it.e.lock / Combat.CHARGE)
				var far := 4 + 12 * up
				_glow.draw_texture_rect(_glow_tex, Rect2(U.to_screen(tip[0].x, tip[0].y, tip[1]) - Vector2(far, far), Vector2(far, far) * 2), false, Color(0.5, 0.85, 1, 0.9 * up))
		if it.e == null or it.e.is_unit or it.e.built < 1 or not ORBS.has(Sprites.look(it.e)) or _idle(it.e): continue
		var o: Array = ORBS[Sprites.look(it.e)]
		var k := 0.26 + 0.14 * sin(clk * 2.4 + it.e.id)
		if it.e.def.has("superweapon"): k *= 0.3 + 1.2 * it.e.charge / it.e.def.superweapon.charge
		var r: float = o[3]
		_glow.draw_texture_rect(_glow_tex, Rect2(it.pos + U.to_screen(o[0], o[1], o[2]) - Vector2(r, r), Vector2(r, r) * 2), false, Color(o[4], k))

## Devor bo'lagining ko'rinishi: qo'shni devor va o'z minoralariga ulanadi. plan — hali qurilmagan (chizilayotgan) kataklar.
## To'g'ri bo'lak yaxlit, har to'rtinchisida ustun; burchagi, uchi va tutashgan joyi minoracha (tools/godot-buildings.js `wall`)
func _wall_kind(tx: int, ty: int, side: int, plan := {}) -> String:
	var m := 0
	var k := 0
	for d: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		var x := tx + d.x
		var y := ty + d.y
		if x >= 0 and y >= 0 and x < S.W and y < S.H:
			var o := S.get_ent(S.bld[y * S.W + x])
			if plan.has(Vector2i(x, y)) or o and (o.kind == "wall" or o.owner == side and o.def.get("defense", false) and int(o.def.w) == 1): m |= 1 << k
		k += 1
	return "wall%d%s" % [m, "p" if (m == 5 or m == 10) and posmod(ty if m == 5 else tx, 4) == 0 else ""]

var _built := {}   # bino id -> [holat izi, joyi, qismlari]: o'zgarmagan binoning qismlari qayta tuzilmaydi
func _building_parts(it: Item) -> void:
	var e := it.e
	var kind := e.kind
	var stage := 5 if e.built >= 1 else mini(4, int(e.built * 5))
	var f := e.hp / e.max_hp
	var dmg := 0 if stage < 5 or f >= 0.5 else 1 if f >= 0.25 else 2
	var ck := 0
	if stage == 5 and e.def.has("superweapon"):
		var c: float = e.charge / e.def.superweapon.charge
		ck = 2 if c > 0.99 else 1 if c > 0.5 else 0
	var a := _anim(e)
	var kick := _recoil(e, a[0])
	var fresh := stage == 5 and kick == Vector2.ZERO
	var mark := 0
	if fresh:
		var spun: bool = Sprites.models.has(kind) and Sprites.models[kind].part != null   # devorning modeli shaklidan tanlanadi
		mark = ((((((int(a[1]) if spun else 0) * 64 + Sprites.qdir(a[0])) * 4 + dmg) * 4 + ck) * 2 + _blink(e)) * 16 + e.owner) * 65536 + (S.bld_ver & 65535 if kind == "wall" else 0)
		var was: Array = _built.get(e.id, [])
		if was and was[0] == mark and was[1] == it.pos:
			it.parts = was[2]
			return
	if kind == "house" and e.floors > 1: kind += str(e.floors)
	elif kind == "wall": kind = _wall_kind(e.tx, e.ty, e.owner)
	kind = Sprites.skin(kind, e.owner, e.side)
	_model_parts(it, kind, DB.team_id(e.owner), stage, dmg, _blink(e), ck, a[0], kick, int(a[1]))
	if fresh: _built[e.id] = [mark, it.pos, it.parts]
	# qurilish bosqichlari bir-biriga silliq o'tadi
	if stage < 5: _part(it, "b|%s|%d|%d|0|0|0" % [kind, DB.team_id(e.owner), stage + 1], it.pos, fmod(e.built * 5, 1))

func _model_parts(it: Item, kind: String, team: int, stage: int, dmg: int, on: int, ck: int, tdir: float, recoil: Vector2, frame: int, a := 1.0) -> void:
	_part(it, "b|%s|%d|%d|%d|%d|%d" % [kind, team, stage, dmg, on, ck], it.pos, a)
	if stage < 5: return
	var m: Dictionary = Sprites.models[kind]
	if m.turret != null:
		_part(it, "bt|%s|%d|%d" % [kind, team, Sprites.qdir(tdir)], (it.pos + U.to_screen(m.turret[0] + recoil.x, m.turret[1] + recoil.y)).round(), a)
	if m.part != null:
		_part(it, "bp|%s|%d|%d" % [kind, team, frame % 32], (it.pos + U.to_screen(m.part[0], m.part[1])).round(), a)

static func _blit(n: Node2D, s: Sprites.Spr, p: Vector2, a := 1.0, tint := 1) -> void:
	var q := p.round()
	if q.distance_squared_to(p) < 0.003: n.draw_texture_rect_region(Sprites.sheet, Rect2(q + s.off, s.src.size), s.src, Color(1 + 4 * tint, 1 + 4 * s.page, 1, a))
	# pikselning ulushiga siljigan sprite: chetidan 1 piksel keng va shaderda silliqlanadi (modulate.b + 4)
	else: n.draw_texture_rect_region(Sprites.sheet, Rect2(p + s.off - Vector2.ONE, s.src.size + Vector2(2, 2)), s.src.grow(1), Color(1 + 4 * tint, 1 + 4 * s.page, 5, a))

## Cho'kayotgan kema: yonboshlab, bir uchi oldin suvga kiradi. Suv chizig'idan pasti kesiladi, ostida xira ko'rinib turadi
func _draw_sink(n: Node2D, f: Dictionary, pos: Vector2) -> void:
	var t: float = f.t + _time_lag()
	var k := clampf(t / f.dur, 0, 1)
	var look_ := Sprites.skin(f.kind, f.team)
	var q := Sprites.qdir(f.dir)
	var hull: Sprites.Spr = Sprites.pair("u|%s|%d|%d|0|0|1" % [look_, DB.team_id(f.team), q])[0]
	var list := [[hull, Vector2.ZERO]]
	var pv: Variant = Sprites.models[look_].turret
	if pv != null:
		var o := Vector2(pv[0], pv[1]).rotated(q / 32.0 * TAU)
		list.append([Sprites.pair("ut|%s|%d|%d|1" % [look_, DB.team_id(f.team), Sprites.qdir(f.tdir)])[0], U.to_screen(o.x, o.y).round()])
	var line := hull.off.y + hull.src.size.y * 0.86   # suv chizig'i
	var turn: float = f.side * 0.5 * smoothstep(0.05, 0.75, k)
	var down := Vector2(0, (hull.src.size.y * 1.25 + absf(turn) * hull.src.size.x * 0.5) * pow(smoothstep(0.08, 1.0, k), 1.3))
	var at := Transform2D(turn, down)
	var tex: Vector2 = Sprites.sheet.get_size()
	for l: Array in list:
		var s: Sprites.Spr = l[0]
		var r := Rect2(l[1] + s.off, s.src.size)
		var quad := PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)])
		for i in 4: quad[i] = at * quad[i]
		var big := 4000.0
		var above := PackedVector2Array([Vector2(-big, -big), Vector2(big, -big), Vector2(big, line), Vector2(-big, line)])
		var under := PackedVector2Array([Vector2(-big, line), Vector2(big, line), Vector2(big, line + 14), Vector2(-big, line + 14)])
		for part: Array in [[under, 0.32 * (1 - k), 0.35], [above, 1.0, lerpf(0.8, 0.45, k)]]:
			for poly: PackedVector2Array in Geometry2D.intersect_polygons(quad, part[0]):
				var uv := PackedVector2Array()
				var ids := PackedInt32Array()
				var pts := PackedVector2Array()
				for i in poly.size():
					var p := at.affine_inverse() * poly[i] - r.position
					uv.append((s.src.position + p) / tex)
					pts.append(pos + poly[i])
					if i > 1: ids.append_array([0, i - 1, i])
				var c := PackedColorArray()
				c.resize(pts.size())
				c.fill(Color(part[2] + 4 * DB.tint(f.team), part[2] + 4 * s.page, part[2] * 1.05, part[1]))
				if ids.size() >= 3: RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), ids, pts, c, uv, PackedInt32Array(), PackedFloat32Array(), Sprites.sheet.get_rid())

## Cho'kayotgan kema atrofi: ko'pik halqasi, qaynayotgan pufaklar, tutun va oxirida yopilgan suv to'lqini
func _sink_fx(f: Dictionary, k: float, v: int) -> void:
	var c := U.to_screen(f.x, f.y) + Vector2(0, 6)
	var t: float = k * f.dur
	var wide: float = f.r * 1.5 * (1 - 0.45 * smoothstep(0.5, 1.0, k))
	for i in 26:
		var a := i / 26.0 * TAU + U.hash2(i, v, 411) * 0.3
		var live := fmod(t * (0.8 + U.hash2(i, v, 412)) + U.hash2(i, v, 413), 1.0)
		var p := (c + Vector2(cos(a), sin(a) * 0.5) * wide * (0.8 + live * 0.35)).round()
		_bit(p, p + Vector2(2 + int(U.hash2(i, v, 414) * 3), 0), Color(0.86, 0.95, 1, 0.75 * (1 - live) * minf(1, k * 6)))
	for i in 12:   # chiqib yorilayotgan havo pufaklari
		var live := fmod(t * 1.6 + U.hash2(i, v, 421), 1.0)
		var p := (c + Vector2((U.hash2(i, v + int(t * 1.6), 422) - 0.5) * wide * 1.3, (U.hash2(i, v, 423) - 0.5) * wide * 0.5 - live * 3)).round()
		_bit(p, p + Vector2(2, 0), Color(0.9, 0.98, 1, 0.8 * sin(live * PI) * smoothstep(0.1, 0.4, k)))
	for i in 2:   # kengayayotgan to'lqin
		var w := clampf((k - 0.55 - i * 0.15) / 0.3, 0, 1)
		if w <= 0 or w >= 1: continue
		for j in 28:
			var a := j / 28.0 * TAU
			var p: Vector2 = (c + Vector2(cos(a), sin(a) * 0.5) * f.r * (0.6 + w * 1.8)).round()
			_bit(p, p + Vector2(3, 0), Color(0.8, 0.92, 1, 0.5 * (1 - w)))
	if k < 0.6:
		for i in 3: _spr("fire" if i == 0 and k < 0.35 else "smoke", v + i, c - Vector2(0, 10 + i * 9 + fmod(t * 14, 9)), f.r * (0.4 + i * 0.14), (0.7 - i * 0.18) * (1 - k / 0.6), v + i + k * 3)

## Kuygan (qoraygan) sprite
static func _burnt(n: Node2D, s: Sprites.Spr, p: Vector2, a: float, owner: int) -> void:
	n.draw_texture_rect_region(Sprites.sheet, Rect2(p.round() + s.off, s.src.size), s.src, Color(0.3 + 4 * DB.tint(owner), 0.27 + 4 * s.page, 0.26, a))

func _visible_tile_pos(i: int) -> Vector2:
	return U.to_screen((i % S.W) * T + T / 2.0, (i / S.W) * T + T / 2.0).round()

func _ore_key(i: int) -> String:
	return ("rich" if S.is_rich(i) else "ore") + "|%d|%d" % [mini(5, 1 + S.ore[i] / 90), int(U.hash2(i % S.W, i / S.W, 64) * 6)]

func _draw_shadows() -> void:
	if S == null: return
	for o in _ore:
		if o[0][1]: _blit(_shadows, o[0][1], o[1], o[4] if o.size() > 4 else 1.0)
	for list: Array[Item] in [_ground, _air]:
		for it in list:
			for q: Array in it.parts:
				if q[1]: _blit(_shadows, q[1], q[4] if q.size() > 4 else q[2])
	for f in S.effects:   # qulayotgan samolyot soyasi: yerga yaqinlashgan sari unga qo'shiladi
		if f.type != "crash": continue
		var k := clampf((f.t + _time_lag()) / f.dur, 0, 1)
		var s: Sprites.Spr = Sprites.pair(_crash_key(f, k))[1]
		var hover: float = DB.units[f.kind].get("hover", 40.0)
		if s: _blit(_shadows, s, (U.to_screen(lerpf(f.x, f.x2, k), lerpf(f.y, f.y2, k)) + Sprites.fall(f.z * (1 - k * k) - hover)))

func _crash_key(f: Dictionary, k: float) -> String:
	return "u|%s|%d|%d|%d|0|1" % [Sprites.skin(f.kind, f.team), DB.team_id(f.team), Sprites.qdir(f.dir + k * k * 5), (int(k * 9) % 3) * int(Sprites.models[Sprites.skin(f.kind, f.team)].spin)]

# ---------- Ruda qazish (faqat ko'rinish) ----------
const ORE_SOIL := 0.6     # avval katakning o'zida tuproq yoriladi, ruda uyumi shundan keyin joyida o'sadi
const ORE_FADE := 0.45
var _ore_anim := {}       # katak -> [eski rasm, yangi rasm, boshlanishi, o'syaptimi]
var _ore_ov := Rect2()    # oldingi kadrda ko'ringan soha: yangi ochilgan joyda o'zgarish jonlantirilmaydi
var _soil := {}           # katak -> tuproq yorila boshlagan vaqt (hech narsa uchmaydi)

static func _digs(e: Ent) -> bool:
	return e.kind == "harvester" and e.hs == "mine" and e.order == "idle"

## Katakdagi ruda miqdori o'zgardi: o'sayotgan joyda tuproq yoriladi, uyum keskin almashmay o'sadi yoki kamayadi
func _ore_change(i: int, was: Array, p: Vector2) -> Array:
	var left := S.ore[i]
	var lv := mini(5, 1 + left / 90) if left > 0 else 0
	var o := [was[0] if was and was[2] == lv else Sprites.pair(_ore_key(i)) if lv else [null, null], (p + _ore_shift(i)).round(), lv, left]
	if was.is_empty() or not S.vis[0][i] or not _ore_ov.has_point(p): return o
	var grow: bool = left > was[3]
	if grow and lv != was[2]: _soil[i] = clk
	if lv != was[2]: _ore_anim[i] = [was[0], o[0], clk + (ORE_SOIL if grow else 0.0), grow]
	return o

## Ikki ko'rinish orasidagi silliq o'tish: kattasi asta ko'rinadi yoki yo'qoladi
func _ore_blend(i: int, o: Array) -> void:
	var a: Array = _ore_anim[i]
	var k := clampf((clk - a[2]) / (ORE_FADE * (3 if a[3] else 1)), 0, 1)
	if k >= 1 or clk < a[2] - 2:
		_ore_anim.erase(i)
		if o[2]: _ore.append(o)
		return
	var low: Array = a[0] if a[3] else a[1]
	var high: Array = a[1] if a[3] else a[0]
	if low[0]: _ore.append([low, o[1], o[2], o[3]])
	if high[0] and (k > 0 or not a[3]): _ore.append([high, o[1], o[2], o[3], k if a[3] else 1 - k])

const SOIL: Array[Color] = [Color("7a5c3a"), Color("5c452c"), Color("2e2318")]

## Katak ichida siljish: kristallar to'r bo'ylab tizilib turmasin, chetdagisi konning ichiga tortiladi
func _ore_shift(i: int) -> Vector2:
	var x := i % S.W
	var y := i / S.W
	var pull := Vector2.ZERO
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if x + d.x >= 0 and y + d.y >= 0 and x + d.x < S.W and y + d.y < S.H and S.ore_seen.has((y + d.y) * S.W + x + d.x): pull += U.to_screen(d.x, d.y)
	return Vector2(U.hash2(x, y, 65) * 20 - 10, U.hash2(x, y, 66) * 10 - 5) + pull * 3

## Yirik kristallar ahyon-ahyonda yaltiraydi (kichik xochcha), ko'rinib turgan joyda
func _draw_glints(n: Node2D) -> void:
	if quality == 0 or ease_ > 0: return
	for o in _ore:
		if o[2] < 3 or o.size() > 4: continue
		var h := U.hash2(int(o[1].x), int(o[1].y), 61)
		var t := clk * 0.16 + h * 7
		var k := fmod(t, 1) / 0.07
		if k >= 1: continue
		var p: Vector2 = o[1] + Vector2(U.hash2(int(t), int(o[1].x), 62) * 26 - 13, U.hash2(int(t), int(o[1].y), 63) * 10 - 9).round()
		var far := 1 + int(sin(k * PI) * 2.4)
		var c := Color(1, 1, 0.94, sin(k * PI))
		n.draw_rect(Rect2(p - Vector2(far, 0), Vector2(far * 2 + 1, 1)), Color(c, c.a * 0.7))
		n.draw_rect(Rect2(p - Vector2(0, far), Vector2(1, far * 2 + 1)), c)

## O'sayotgan ruda ostidagi yorilgan tuproq: joyida qorayib chiqadi, ruda o'sib bo'lgach yo'qoladi (yerda, ruda ostida)
func _draw_soil(n: Node2D) -> void:
	for i: int in _soil.keys():
		var t: float = clk - _soil[i]
		var a := minf(clampf(t / ORE_SOIL, 0, 1), clampf(3.5 - t, 0, 1))
		if a <= 0 and t > 0 or t < 0:
			_soil.erase(i)
			continue
		var p := _visible_tile_pos(i)
		for q in 9:
			var h := U.hash2(i, q, 71)
			var at := (p + Vector2.from_angle(q * TAU / 9 + h) * Vector2(1, 0.5) * (6 + 15 * U.hash2(i, q, 72))).round()
			var w := 3 + int(h * 4)
			n.draw_rect(Rect2(at + Vector2(-w, 0), Vector2(w * 2, 2)), Color(SOIL[2], 0.55 * a))
			n.draw_rect(Rect2(at + Vector2(1 - w, -1), Vector2(w * 2 - 2, 1)), Color(SOIL[q % 2], 0.8 * a))

# Yig'uvchi barabani: [markazi (oldinga), balandligi, radiusi, yarim eni]
const DRUM := {harvester = [17.0, 2.8, 2.9, 8.0], harvester_l = [20.0, 4.2, 4.2, 7.0]}

# Qabul joyi: tökayotgan yig'uvchi markazi zavod markaziga nisbatan (oldi +x ga qaraydi). Shimolda ruda bunkeri yoni, Legionda kran osti
const DOCK := {refinery = Vector2(62, -18), refinery_l = Vector2(42, 21)}
const LINE_UP := 26.0   # maydoncha oldida shuncha masofada to'g'rilanadi
enum {COME, TURN, BACK, DUMP, LEAVE}   # to'kish bosqichlari: har biri oldingisi tugagach boshlanadi
var _dock_at := {}   # yig'uvchi id -> [ko'rinishdagi siljishi, vaqti, bosqichi, to'kayotganda qaraydigan tomoni]

## Zavodning qabul joyi yonida turibdimi (to'silgan yoki uzoq kutgani turgan joyidan to'kadi)
static func _docks(e: Ent, r: Ent) -> bool:
	return r.kind == "refinery" and e.x > r.x + r.w * T / 2.0 and U.hyp(e.x - r.x - DOCK.refinery.x, e.y - r.y) < T * 1.6

## To'kish paytida qabul joyiga orqasi bilan kiradi, keyin chiqadi: faqat ko'rinish, simulyatsiyadagi joyi o'zgarmaydi
func _dock_shift(e: Ent, at: Vector2) -> Vector2:
	var r: Ent = S.get_ent(e.ref_id) if (e.hs == "unload" or e.hs == "undock") and e.order == "idle" else null
	if r == null and not _dock_at.has(e.id): return Vector2.ZERO
	var s: Array = _dock_at.get(e.id, [])
	var g: Array = _gaits.get(e.id, [])
	if s.is_empty():
		s = [Vector2.ZERO, clk, COME, 0.0 if _docks(e, r) else _away(e, r)]
		_dock_at[e.id] = s
		# ekranga to'kish paytida kirib qoldi: maydonchada turibdi
		if not _shown.has(e.id) or clk - _shown[e.id][2] > 0.3:
			s[0] = _dock_goal(e, r, at, s[3], 0)
			s[2] = DUMP
	var dt := clampf(clk - s[1], 0, 0.1)
	s[1] = clk
	var off := absf(U.ang_diff(g[3], s[3])) if g else 0.0
	if r == null:   # yo'lga chiqdi: siljish yurib ketayotganda asta yo'qoladi
		s[0] = (s[0] as Vector2).move_toward(Vector2.ZERO, 24 * dt)
		s[2] = LEAVE
		if s[0] == Vector2.ZERO: _dock_at.erase(e.id)
		return s[0]
	if e.hs == "undock" and s[2] != LEAVE and (g.is_empty() or g[11] < 0.1): s[2] = LEAVE
	var goal := _dock_goal(e, r, at, s[3], LINE_UP if s[2] == COME or s[2] == TURN or s[2] == LEAVE else 0.0)
	match s[2]:
		COME:
			var way: Vector2 = goal - s[0]
			var bend := absf(U.ang_diff(g[3], way.angle())) if g else 0.0
			s[0] = (s[0] as Vector2).move_toward(goal, 66 * dt * maxf(0.2, cos(bend)))
			if way.length() < 1: s[2] = TURN
		TURN: if off < 0.05: s[2] = BACK
		BACK:
			s[0] = (s[0] as Vector2).move_toward(goal, 56 * dt)
			# silliqlangan rasm ham yetib kelsin
			if s[0] == goal and (not _shown.has(e.id) or (_shown[e.id][1] as Vector2).distance_to(at + goal) < 1.5): s[2] = DUMP
		LEAVE: s[0] = (s[0] as Vector2).move_toward(goal, 56 * dt)
	return s[0]

## Maydonchadan `out` piksel tashqaridagi nuqta (birlikning haqiqiy joyidan siljish)
static func _dock_goal(e: Ent, r: Ent, at: Vector2, face: float, out: float) -> Vector2:
	var way := Vector2.from_angle(face)
	if _docks(e, r): return Vector2(r.x, r.y) + (DOCK[Sprites.look(r)] as Vector2) + way * out - at
	return way * (out - 12) if out > 0 else way * -12

## Zavodga orqasi bilan turadi: bino qaysi tomonda bo'lsa, teskarisiga qaraydi (faqat ko'rinish; to'rt tomondan biri)
static func _away(e: Ent, r: Ent) -> float:
	var d := Vector2(e.x - r.x, e.y - r.y)
	if absf(d.x) / r.w > absf(d.y) / r.h: return 0.0 if d.x > 0 else PI
	return PI / 2 if d.y > 0 else -PI / 2

## Kuzov ko'tarilishi (0..1): orqasi bilan to'g'ri turgach ko'tariladi, yuk tugagach tushadi
static func _tip(was: float, e: Ent, off: float, dt: float) -> float:
	var up := e.hs == "unload" and e.order == "idle" and e.cargo > 0 and absf(off) < 0.02
	return move_toward(was, 1.0 if up else 0.0, dt * (2.2 if up else 1.8))

## To'kish: ruda qiya kuzovdan sirpanadi (sprite'ning o'zida), yerda ozgina chang
func _draw_dump(e: Ent) -> void:
	if not _gaits.has(e.id) or not _shown.has(e.id) or _gaits[e.id][11] < 1 or e.cargo <= 0: return
	var at: Vector2 = _shown[e.id][1]
	var f := Vector2.from_angle(_gaits[e.id][3])
	for i in 3:
		var k := fmod(clk * 0.9 + i / 3.0, 1)
		var g := at - f * 23 + f.orthogonal() * (i - 1) * 7
		_spr("puff", i * 2, U.to_screen(g.x, g.y, 1), 8 + k * 8, 0.25 * (1 - k), i + k)   # chang yerda qoladi, yuqoriga otilmaydi

## Qazish: tishli baraban aylanib rudani maydalaydi. Mashina bilan bir tartibda chiziladi: oldidagi bino uni to'sadi
func _draw_drum(n: Node2D, e: Ent) -> void:
	var f := Vector2.from_angle(_gaits[e.id][3])
	if f.x + f.y <= -0.35: return   # tepaga qaragan mashinada barabanni gavdasi to'sadi
	var d: Array = DRUM[Sprites.look(e)]
	var c: Vector2 = (_shown[e.id][1] as Vector2) + f * d[0]
	var side: Vector2 = f.orthogonal() * d[3]
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in 7:
		var a := fposmod(clk * 5.0 + i * TAU / 7, TAU)   # tepasi oldinga, oldi pastga aylanadi
		var up := cos(a)
		var out := sin(a)
		if up + out * 0.6 < 0.05: continue   # orqa va ost tomoni ko'rinmaydi
		var m: Vector2 = c + f * out * d[2]
		var z: float = d[1] + up * d[2]
		pts.append_array([U.to_screen(m.x - side.x, m.y - side.y, z), U.to_screen(m.x + side.x, m.y + side.y, z)])
		cols.append((Color("e2b24a") if i % 2 else Color("c3cad3")).darkened(0.45 * (1 - maxf(0, up))))
	if pts: n.draw_multiline_colors(pts, cols, 1.5)

## Ruda maydalari yerda barabanga tomon sirpanib, ostiga kiradi: hech narsa otilmaydi
func _draw_crumbs(n: Node2D, e: Ent) -> void:
	var f := Vector2.from_angle(_gaits[e.id][3])
	var d: Array = DRUM[Sprites.look(e)]
	var c: Vector2 = (_shown[e.id][1] as Vector2) + f * d[0]
	var side: Vector2 = f.orthogonal() * d[3]
	var gold := e.ore_tile >= 0 and S.is_rich(e.ore_tile)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in 7:
		var k := fmod(clk * 0.7 + U.hash2(e.id, i, 5), 1)
		var g := c + f * lerpf(15, 2, k) + side * ((U.hash2(e.id, i, 6) - 0.5) * 2.2 * (1 - k * 0.4))
		var q := U.to_screen(g.x, g.y).round()
		var a := minf(1, k * 5)
		pts.append_array([q + Vector2(-1.5, 0.5), q + Vector2(1.5, 0.5), q + Vector2(-1, -0.5), q + Vector2(1, -0.5)])
		cols.append_array([Color(Color("4a3010") if gold else Color("1d2a4a"), a), Color(Color("f0c050") if gold else Color("8fb0f0"), a)])
	n.draw_multiline_colors(pts, cols, 1.5)

func _well_key(w: int) -> String:
	return "well|%d" % ((int(clk * 8) + w) % 16)

## Yer yuzidagi izlar: bino va daraxt soyasi ularning ustiga tushadi
func _draw_marks() -> void:
	if S == null: return
	var n := _marks
	var v := view.grow(40)
	for i in 3: if not _track_lines[i].is_empty(): n.draw_multiline(_track_lines[i], Color(look.track, [0.24, 0.16, 0.08][i]), 2)
	_draw_wakes(n)
	for k in S.strikes:
		if k.kind == "tremor": _draw_cracks(n, k.x, k.y, k.radius * T, minf(1, k.t / k.delay), 1.0)
		elif k.kind == "frost":
			var at := U.to_screen(k.x, k.y)
			var ice := minf(1, k.t / k.delay)
			for i in 3: _pix_disc(n, at, k.radius * T * 1.414 * ice * (1 - i * 0.14), Color(0.72, 0.9, 1, 0.16))
	for f in S.effects: if f.type == "crack": _draw_cracks(n, f.x, f.y, f.r, 1.0, minf(1, (f.dur - f.t) / 3.0))
	for k in S.strikes: if k.kind == "tunnel" and k.t < k.delay: _pit(n, U.to_screen(k.x, k.y), 6 + 20 * minf(1, k.t / k.delay), int(k.x) & 3, 1.0, true)
	for c: Dictionary in S.craters:
		var at := U.to_screen(c.x, c.y)
		if v.grow(c.r * 2).has_point(at): _pit(n, at, c.r * 1.45, int(c.x + c.y) & 3, clampf((c.t - S.time) / 10, 0, 1))
	for f in S.effects: if f.type == "scorch" and f.t >= 0 and not _over_void(f.x, f.y): _crater(n, f)
	_draw_soil(n)
	# suv yuzasidagi yaltirashlar
	for i: int in (_near_water if ease_ < 2 else PackedInt32Array()):
		if S.brg[i]: continue   # ko'prik taxtalari ustida yaltiramasin
		var h: PackedFloat32Array = _glints.get(i, PackedFloat32Array())
		var x := i % S.W
		var y := i / S.W
		if h.is_empty():
			h = PackedFloat32Array([U.hash2(x, y, 200), U.hash2(x, y, 210), U.hash2(x, y, 201), U.hash2(x, y, 211)])
			_glints[i] = h
		for k: int in [0, 2]:
			var ph := h[k]
			var life := fmod(clk * (0.6 + ph * 0.8) + ph * 5, 3)
			if life > 1.2: continue
			var p := U.to_screen(x * T + fmod(ph * 97 + clk * 6, T), y * T + h[k + 1] * T).round()
			if not v.has_point(p): continue
			var c := Color(look.water[1]) if life < 0.4 or life > 0.8 else Color(look.foam)
			n.draw_rect(Rect2(p, Vector2(3, 1)), c)
			n.draw_rect(Rect2(p + Vector2(1, -1), Vector2.ONE), c)

func _draw_decals() -> void:
	if S == null: return
	var n := _decals
	for o in _ore: _blit(n, Sprites.pair("bed|%d" % (int(o[1].x * 0.37 + o[1].y * 1.7) % 6))[0], o[1], o[4] if o.size() > 4 else 1.0)   # tuproq qo'shni katakdagi kristallarni yopmasin: hammasidan oldin
	for o in _ore: _blit(n, o[0][0], o[1], o[4] if o.size() > 4 else 1.0)
	_draw_glints(n)
	for p in _stumps: _blit(n, Sprites.pair("%slog|%d" % [look.pre, [4, 8, 5][absi(int(p.x) * 7 + int(p.y)) % 3]])[0], p)
	for f in S.effects: if f.type == "ruin" and f.t + _time_lag() >= RUIN: _draw_ruin(n, f, f.t)
	for f in S.effects:
		if f.type != "corpse" or f.t < 0: continue
		var q := Sprites.qdir(f.dir, 16)
		_blit(n, Sprites.pair("i|%s|%d|%d|5" % [Sprites.skin(f.kind, f.team), DB.team_id(f.team), q])[0], U.to_screen(f.x, f.y).round(), clampf((f.dur - f.t) / 1.5, 0, 1), DB.tint(f.team))
	for id: int in selected:
		var e: Ent = S.by_id.get(id)
		if e == null or not S.visible_to_player(e): continue
		var col := SEL if e.owner == 0 else SEL_ALLY if S.friends(e.owner, 0) else SEL_ENEMY
		if e.is_unit: _ellipse(n, ent_pos(e).round(), (e.radius + 4) * 1.45, col)
		else:
			var a := U.to_screen(e.tx * T, e.ty * T)
			var b := U.to_screen((e.tx + e.w) * T, e.ty * T)
			var c := U.to_screen((e.tx + e.w) * T, (e.ty + e.h) * T)
			var d := U.to_screen(e.tx * T, (e.ty + e.h) * T)
			for s: Array in [[a, b], [b, c], [c, d], [d, a]]: n.draw_dashed_line(s[0], s[1], col, 1.0, 4.0)

var _glints := {}   # suv katagi -> yaltirashning tasodifiy sonlari
var _round := PackedVector2Array()
func _ellipse(n: Node2D, c: Vector2, rx: float, col: Color) -> void:
	if _round.is_empty(): for k in 73: _round.append(Vector2(cos(k / 72.0 * TAU), sin(k / 72.0 * TAU) / 2))
	n.draw_polyline(Transform2D(0, Vector2(rx, rx), 0, c) * _round, col, 1.0)

func _draw_item(n: Node2D, it: Item) -> void:
	var e := it.e
	if e == null:
		_draw_loose(n, it)
		return
	var mines := e.kind == "harvester" and e.hs == "mine" and _gaits.has(e.id) and _shown.has(e.id)
	if mines: _draw_crumbs(n, e)
	var m := Color.WHITE if not e.is_unit or e.hp > e.max_hp * 0.35 else Color(0.72, 0.68, 0.66)
	if e.frozen_t > S.time: m = Color(0.7, 0.9, 1.3)
	m.r += 4 * DB.tint(e.owner)
	var lit: bool = not e.is_unit and e.plus and _seen_plus(e)
	if lit: _draw_rim(n, e, false)
	for q: Array in it.parts:
		n.draw_texture_rect_region(Sprites.sheet, Rect2(q[2] + q[0].off, q[0].src.size), q[0].src, Color(m.r, m.g + 4 * q[0].page, m.b, q[3]))
	if lit: _draw_rim(n, e, true)
	if not e.is_unit:
		_draw_fans(n, it)
		if (e.plus or e.plus_p >= 0) and _seen_plus(e): _draw_posts(n, e)
	if mines: _draw_drum(n, e)

const POST: Array[String] = ["..aaaa..", ".abbbba.", ".abccba.", ".abbbba.", "..addb..", ".aeddfa.", ".aeddfa.", ".aeyyfa.", ".aeddfa.", ".aeyyfa.", ".aeddfa.", "aeeddffa", "aeeeffff", ".aaaaaa."]
const POST_COL := {a = "14131a", b = "ffb52e", c = "fff3b0", d = "6d7888", e = "98a5b5", f = "444c5a", y = "ffc04a"}
var _post: Array[ImageTexture] = []

## Kuchaytirilganini faqat hozir ko'rinib turgan binoda bildiradi
func _seen_plus(e: Ent) -> bool:
	return e.owner == 0 or S.visible_to_player(e)

## Kuchaytirilgan bino poydevorini aylanib yuradigan chiroqli chiziq. front — old ikki cheti (rasm ustidan), aks holda orqadagilari
func _draw_rim(n: Node2D, e: Ent, front: bool) -> void:
	var c := [Vector2(e.tx, e.ty), Vector2(e.tx + e.w, e.ty), Vector2(e.tx + e.w, e.ty + e.h), Vector2(e.tx, e.ty + e.h)]
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var lap := 2.0 * (e.w + e.h)
	var run := fposmod(clk * 1.6 + e.id * 0.7, lap)   # yugurayotgan yorug'lik: poydevor bo'ylab katak hisobida
	var gone := 0.0
	for i in 4:
		var a: Vector2 = c[i]
		var b: Vector2 = c[(i + 1) % 4]
		var long: float = a.distance_to(b)
		if front == (i == 1 or i == 2):
			var bits := int(long * 6)
			for j in bits:
				var at := gone + (j + 0.5) / 6.0
				var near := INF
				for k in 2:   # qarama-qarshi yugurayotgan ikki yorug'lik
					near = minf(near, fposmod(run + lap * k / 2 - at, lap))
				var glow := clampf(1 - near / 1.6, 0, 1)
				var p := U.to_screen(lerpf(a.x, b.x, j / float(bits)) * T, lerpf(a.y, b.y, j / float(bits)) * T)
				var q := U.to_screen(lerpf(a.x, b.x, (j + 1) / float(bits)) * T, lerpf(a.y, b.y, (j + 1) / float(bits)) * T)
				pts.append_array([p + Vector2(0, 1), q + Vector2(0, 1), p - Vector2(0, 1), q - Vector2(0, 1)])
				cols.append(Color("5a3208"))
				cols.append(Color("e08a1c").lerp(Color("fff2b8"), glow))
		gone += long
	n.draw_multiline_colors(pts, cols, 2)

## Kuchaytirilgan bino burchaklarida zirhli ustunlar: chirog'i qahrabo, kuchaytirish tugamaguncha o'chiq
func _draw_posts(n: Node2D, e: Ent) -> void:
	if _post.is_empty():
		for lit in 2:
			var im := Image.create(8, POST.size(), false, Image.FORMAT_RGBA8)
			for y in POST.size(): for x in 8:
				var ch := POST[y][x]
				if ch != ".": im.set_pixel(x, y, Color(POST_COL["f" if lit == 0 and ch in "bc" else ch]))
			_post.append(ImageTexture.create_from_image(im))
	var tex := _post[1 if e.plus or fmod(clk * 2, 1) < 0.3 else 0]
	for c: Vector2 in [Vector2(e.tx, e.ty + e.h), Vector2(e.tx + e.w, e.ty), Vector2(e.tx + e.w, e.ty + e.h)]:
		n.draw_texture(tex, (U.to_screen(c.x * T, c.y * T) + Vector2(4 if c.x == e.tx else -12 if c.y == e.ty else -4, -POST.size() - (4 if c.x == e.tx + e.w and c.y == e.ty + e.h else 0))).round())

func _draw_upper() -> void:
	if S == null: return
	for it in _air: _draw_item(_upper, it)
	_draw_falling()

## Bino oynalari va texnika faralarining yerga tushgan iliq yorug'ligi: kunduzi xira, tunda kuchli
## Chiroqdan yerga tushgan nur
func _spill(p: Vector2, r: float, a: float) -> void:
	_glow.draw_texture_rect(_glow_tex, Rect2(p.x - r, p.y - r / 2, r * 2, r), false, Color(1, 0.62, 0.24, a))

func _draw_glow() -> void:
	if S == null: return
	if _glow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.42))
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = g
		_glow_tex.width = 64; _glow_tex.height = 64
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1, 0.5)
	_draw_flames()
	_draw_orbs()
	_draw_flares()
	if look.glow > 0.05: for e in _yard_e: if e.kind == "bridge" and e.hp >= e.def.hp * 0.5: for q in _lamp_spots(e): _spill(q, 34, look.glow * 0.7)
	for it in _ground:
		var e := it.e
		if e == null: continue
		if not e.is_unit:
			# o'zimizda energiya yetmasa chiroqlar o'chadi (raqibniki bu bilan oshkor qilinmaydi)
			if e.kind == "wall" or e.built < 1 or _idle(e): continue
			var k := (e.w + e.h) * 9.0
			for sx: float in [-1, 1]: _spill(it.pos + Vector2(sx * k * 0.75, k * 0.42), k * 1.25, look.glow * 0.8)
		elif look.night > 0.5 and not e.infantry and not e.naval and not e.cloaked:
			_spill(it.pos + U.to_screen(cos(e.dir) * 26, sin(e.dir) * 26), 24, 0.5)

func _crater(n: Node2D, f: Dictionary) -> void:
	if _on_water(Vector2(f.x, f.y)): return
	_pit(n, U.to_screen(f.x, f.y), maxf(5, f.r * 1.3), int(f.x * 3 + f.y * 5) & 3, minf(1, 2 * (1 - f.t / f.dur)))

func _pit(n: Node2D, p: Vector2, r: float, v: int, a := 1.0, deep := false) -> void:
	var q := Sprites.pit_rect(r, v, deep)
	n.draw_texture_rect_region(Sprites.pit_tex, Rect2((p - q.size / 2).round(), q.size), q, Color(1, 1, 1, a))

# ---------- Snaryad va effektlar ----------
## Piksel-art bulut: aylantirilmaydi va cho'zilmaydi, xiralashganda avval parchalanadi (level)
func _spr(group: String, v: int, p: Vector2, size: float, a: float, _rot := 0.0) -> void:
	if a <= 0.03 or size <= 2 or ((quality < 2 or ease_ > 1) and v % 2 and group != "flash"): return   # yarim sifatda har ikkinchi bulut
	var q := Sprites.fx_rect(group, v, size * 0.78, 0 if a > 0.42 else 1 if a > 0.2 else 2)
	_fx.draw_texture_rect_region(Sprites.fx_tex, Rect2((p - q.size / 2).round(), q.size), q, Color(1, 1, 1, minf(1, 0.3 + a * 1.1)))

func _ring(p: Vector2, r: float, c: Color, w: float, ky := 0.5) -> void:
	_fx.draw_set_transform(p, 0, Vector2(1, ky))
	_fx.draw_arc(Vector2.ZERO, r, 0, TAU, 40, c, w)
	_fx.draw_set_transform(Vector2.ZERO)

## Grafika sifati (settings.gfx): 0 — past (soya, nur, iz va suv harakati yo'q, tutun kam), 1 — o'rta (suv harakatsiz, tutun kam), 2 — yuqori
var quality := 2
var ease_ := 0        # kadrlar kechiksa main o'zi oshiradi (0..2): tutun va yaltirash kamayadi, sozlama o'zgarmaydi
var _turn := false
func set_quality(q: int) -> void:
	quality = q
	_sh_group.visible = q > 0
	_glow.visible = q > 0
	terrain.set_calm(q < 2)

var _lag := 0.0                        # effekt va o'qlar vaqtiga tuzatma: ular ham qadamlar orasida silliq yuradi
var _bits := PackedVector2Array()      # uchqun va parchalar: hammasi bitta chaqiruvda chiziladi
var _bit_cols := PackedColorArray()

## Hisoblangan, lekin hali ko'rsatilmagan qadam bo'lsa (Sim.advance), effektlar bir qadam oldinda bo'ladi
func _time_lag() -> float:
	return (alpha - 1 - (1 if S.busy() and S._stage > 4 else 0)) * U.TICK

func _bit(a: Vector2, b: Vector2, c: Color) -> void:
	_bits.append(a)
	_bits.append(b)
	_bit_cols.append(c)

func _draw_fx() -> void:
	if S == null: return
	_bits.clear()
	_bit_cols.clear()
	_lag = _time_lag()
	for p in S.projectiles:
		if p.t + _lag < 0 or not S.vis[0][clampi(S.tile_of(p.x, p.y), 0, S.vis[0].size() - 1)]: continue
		_draw_shot(p)
	_draw_works()
	var big := view.grow(120)
	for f in S.effects:
		var t: float = f.t + _lag
		if t < 0 or t >= f.dur or not big.has_point(U.to_screen(f.x, f.y)): continue
		_draw_effect(f, t / f.dur)
	if not _bits.is_empty(): _fx.draw_multiline_colors(_bits, _bit_cols, 1.5)

## O'qning yo'ldagi joyi: [ekrandagi nuqta, yerdagi soyasi]; back — shuncha oldingi ulushi
func _shot_at(p: Dictionary, k: float) -> Array:
	k = clampf(k, 0, 1)
	var x := lerpf(p.sx, p.tx, k)
	var y := lerpf(p.sy, p.ty, k)
	var z := lerpf(p.z0, p.z1, k)
	if p.kind == "arty": z += sin(k * PI) * 90
	elif p.kind == "grenade": z += sin(k * PI) * 35
	return [U.to_screen(x, y, z), U.to_screen(x, y) + Sprites.fall(z)]

func _draw_shot(p: Dictionary) -> void:
	var k: float = (p.t + _lag) / p.dur
	if k < 0: return   # zalpdagi navbati kelmagan raketa
	var at := _shot_at(p, k)
	var a: Vector2 = at[0]
	var back: Vector2 = a - _shot_at(p, k - 0.02)[0]
	var d := back.normalized() if back.length_squared() > 0.0001 else Vector2.DOWN
	match p.kind:
		"torpedo":
			a = U.to_screen(lerpf(p.sx, p.tx, k), lerpf(p.sy, p.ty, k), 1)
			d = (U.to_screen(p.tx, p.ty) - U.to_screen(p.sx, p.sy)).normalized()
			for i in 7: _spr("puff", i, a - d * (4 + i * 6) + d.orthogonal() * sin(i * 2.1 + S.time * 9) * i * 0.4, 5 + i * 1.3, 0.5 - i * 0.065, i)
			_fx.draw_line(a - d * 5, a + d * 2, Color("1a1916"), 3)
		"arty", "grenade":
			_fx.draw_rect(Rect2(at[1].round() - Vector2(2, 1), Vector2(4, 2)), Color(0, 0, 0, 0.35))
			var l := 9.0 if p.kind == "arty" else 4.0
			_fx.draw_line(a - d * l * 2, a - d * 3, Color(1, 0.72, 0.4, 0.28), 2)
			_fx.draw_line(a - d * l * 0.5, a + d * 2, Color("2a2622"), 3)
			_fx.draw_line(a - d * l * 0.5, a - d * l * 0.2, Color("ffb050"), 2)
		"rocket":
			var j := 0.75 + 0.25 * sin(clk * 70 + p.sx)
			_fx.draw_rect(Rect2(at[1].round() - Vector2(2, 0), Vector2(4, 1)), Color(0, 0, 0, 0.25))
			_fx.draw_line(a - d * (5 + 11 * j), a - d * 4, Color(1, 0.5, 0.14, 0.75), 3)
			_fx.draw_line(a - d * (5 + 5 * j), a - d * 4, Color(1, 0.93, 0.7), 2)
			_fx.draw_line(a - d * 5, a + d * 3, Color("dcdcd8"), 2.5)
			_fx.draw_line(a + d * 2, a + d * 5, Color("c8402c"), 2)
			_fx.draw_line(a - d * 5 - d.orthogonal() * 2.5, a - d * 5 + d.orthogonal() * 2.5, Color("77777a"), 1.5)
		"bomb":
			_fx.draw_rect(Rect2(at[1].round() - Vector2(3, 1), Vector2(6, 2)), Color(0, 0, 0, 0.15 + 0.25 * k))
			_fx.draw_line(a - Vector2(0, 4), a + Vector2(0, 3), Color("2a2a26"), 4)
			_fx.draw_line(a - Vector2(2.5, 5), a + Vector2(2.5, -5), Color("6d6d66"), 1.5)
		_:
			_fx.draw_line(a - d * 12, a, Color(1, 0.75, 0.35, 0.35), 3)
			_fx.draw_line(a - d * 6, a + d, Color("fff3c0"), 2)

## Otilib chiqqan parchalar: yoy bo'ylab uchib, yerga tushadi. Tartibi v dan, shuning uchun har kadrda bir xil yo'l
func _debris(x: float, y: float, z: float, r: float, k: float, v: int, n: int, wet := false) -> void:
	for i in n:
		if k < 0.08 and i % 2 == 0 and not wet: continue   # chaqnash ichida qora nuqta bo'lib ko'rinmasin
		var h := U.hash2(v, i, 41)
		var dir := Vector2.from_angle(U.hash2(v, i, 42) * TAU) * r * (0.8 + h * 2.4)
		var top := r * (0.9 + U.hash2(v, i, 43) * 1.9)
		var q := []
		for s: float in [maxf(0, k - 0.07), k]:
			var o := dir * (1 - (1 - s) * (1 - s))
			q.append(U.to_screen(x + o.x, y + o.y, z * (1 - s * s) + top * 4 * s * (1 - s)))
		q[0] = q[1] - (q[1] - q[0]).limit_length(6.0 if i % 2 or wet else 2.0)   # qora parchalar — bo'lak, nina emas
		var c := Color(0.85, 0.94, 1, 0.9 * (1 - k)) if wet else Color(1, 0.86 - k * 0.55, 0.45 - k * 0.4, 1 - k * k) if i % 2 else Color(0.13, 0.12, 0.12, 1 - k * k * k)
		_bit(q[0], q[1] + Vector2(1, 0), c)

func _sparks(p: Vector2, r: float, k: float, v: int, n: int, c: Color) -> void:
	for i in n:
		var d := Vector2.from_angle(U.hash2(v, i, 44) * TAU) * r * (0.5 + U.hash2(v, i, 45))
		d.y = d.y * 0.7 - r * 0.25
		_bit(p + d * maxf(0, k - 0.3) + Vector2(0, k * k * r * 0.6), p + d * k + Vector2(1, k * k * r * 0.6), Color(c, 1 - k))

func _explosion(f: Dictionary, k: float, v: int) -> void:
	var r: float = f.r
	var low: bool = f.z < 6
	var wet: bool = low and _on_water(Vector2(f.x, f.y))
	var p := U.to_screen(f.x, f.y, f.z)
	var big := r >= 14
	if wet:   # suvga tushdi: ko'pikli halqa va sachragan suv
		for i in 2: _ring(U.to_screen(f.x, f.y), r * (0.4 + k * (1.6 + i * 0.7)) * 1.2, Color(0.92, 0.98, 1, (1 - k) * (0.7 - i * 0.3)), 2)
		for i in 5:
			var h := sin(minf(1, k * 1.15) * PI) * r * (2.4 - absf(i - 2) * 0.55)
			_spr("puff", v + i, U.to_screen(f.x, f.y) + Vector2((i - 2) * r * 0.32, -h * 0.75), r * (0.9 + k * 0.5), (1 - k) * 0.85, v + i)
		_debris(f.x, f.y, 0, r, k, v, 10, true)
	elif low and big:   # yer bo'ylab yoyiladigan chang
		for i in 7:
			var a := (i + U.hash2(v, i, 46)) / 7.0 * TAU
			var d := r * (0.4 + 1.9 * sqrt(k))
			_spr("puff", v + i, U.to_screen(f.x + cos(a) * d, f.y + sin(a) * d, 2 + k * 5), r * (0.7 + k * 0.9), 0.34 * (1 - k), a)
	if k > 0.15:
		for i in 3 if big else 2:
			var a := v + i * 2.4
			_spr("smoke", v + i, U.to_screen(f.x + cos(a) * r * 0.35, f.y + sin(a) * r * 0.35, f.z + 6 + k * (26 + i * 9)), r * (1.1 + k * 1.9), minf(1, (k - 0.15) * 3) * (1 - k) * 0.85, a + k * 0.6)
	var fire := k * (1.9 if wet else 1.25)   # olov tutundan oldin so'nadi
	if fire < 1:
		for i in 5 if big else 3:
			var a := v + i * 2.1
			var d := r * 0.42 * (0.3 + sqrt(k)) * (0.0 if i == 0 else 1.0)
			_spr("fire", v + i, U.to_screen(f.x + cos(a) * d, f.y + sin(a) * d, f.z + 5 + k * (12 + i * 3)), r * (1.15 if i == 0 else 0.75) * (0.7 + minf(1, k * 5) * 0.6 + k), 1.0 if fire < 0.45 else (1 - fire) / 0.55, a + k)
	if k < 0.22: _spr("flash", v, p - Vector2(0, 6), r * 3 * (0.5 + k * 2.4), 1 - k / 0.22, v)
	if not wet: _debris(f.x, f.y, f.z + 3, r, k, v, 12 if big else 6)

func _draw_effect(f: Dictionary, k: float) -> void:
	var v := int(f.x * 7 + f.y * 13) & 1023
	var r: float = f.r
	var p := U.to_screen(f.x, f.y, f.z)
	var way := Vector2.ZERO   # stvol yo'nalishi, ekranda
	if f.get("src", 0):
		var tip := _muzzle(f.src)
		if not tip.is_empty():
			p = U.to_screen(tip[0].x, tip[0].y, tip[1])
			way = U.to_screen(cos(tip[2]), sin(tip[2]))
	match f.type:
		"exp": _explosion(f, k, v)
		"plume":   # portlash o'rnidan ko'tariladigan quyuq tutun ustuni
			for i in 9:
				var q := (k - i * 0.065) / 0.48
				if q <= 0 or q >= 1: continue
				var a := v + i * 1.9
				_spr("smoke", v + i, U.to_screen(f.x + cos(a) * r * 0.25, f.y + sin(a) * r * 0.25, 8 + q * (34 + r)) + Vector2(q * q * 14, 0), r * (0.8 + q * 1.5), 0.6 * (1 - q) * minf(1, q * 6), a + q)
				if i < 5 and q < 0.5: _spr("fire", v + i, U.to_screen(f.x + cos(a) * r * 0.4, f.y + sin(a) * r * 0.4, 3 + q * 14), r * (0.7 - q * 0.6), 0.8 * (1 - q * 2), a)
		"fire":
			_spr("fire", v, p - Vector2(0, k * 14), r * (1.6 + k), (k / 0.3 if k < 0.3 else (1 - k) / 0.7) * 0.95, v)
			_sparks(p - Vector2(0, k * 20), 7, k, v, 2, Color(1, 0.7, 0.3))
		"rocks":
			var t := k * f.dur as float
			if t < 0.5: for i in 3: _spr("puff", v + i, p + Vector2((i - 1) * 9, -4 - t * 10), 12 + t * 14, 0.7 - t * 1.3)
			var u := (t - Sim.ROCK_FALL) / 0.9
			if u > 0 and u < 1:
				for i in 6: _spr("puff", v + i, U.to_screen(f.x2 + cos(i * 1.05) * (8 + u * 30), f.y2 + sin(i * 1.05) * (8 + u * 30), 2 + u * 8), 16 + u * 16, 0.8 * (1 - u))
				_debris(f.x2, f.y2, 3, 16, u, v, 10)
		"smoke": _spr("puff" if f.get("light", false) else "smoke", v, p - Vector2(0, k * 26), r * (1 + k * 2) * 2.6, (0.45 if f.get("light", false) else 0.7) * (1 - k) * minf(1, k * 6), v + k)
		"dust": _spr("puff", v, p - Vector2(0, 2 + k * 6), (3 + k * 7) * 2.6, 0.5 * (1 - k), v)
		"flash":
			if r < 6: _spr("flash", v, p + way * 2, r * 3.2, 1 - k, v)
			else:   # og'ir qurol: oldinga otilgan alanga, keyin tutun
				var q := k / 0.32
				if q < 1:
					for i in 3: _spr("fire" if i else "flash", v + i, p + way * (3 + i * 5) * (0.6 + q * 0.6), r * (2.6 - i * 0.6) * (1 - q * 0.4), 1 - q, v + i)
					_bit(p, p + way * 16 * (1 - q * 0.5), Color(1, 0.9, 0.6, 1 - q))
				for i in 3: _spr("puff", v + i, p + way * (4 + i * 4 + k * 12) - Vector2(0, k * 9), r * (0.9 + k * 1.7), 0.42 * (1 - k) * minf(1, k * 7), v + i + k)
		"tracer":
			var q := U.to_screen(f.x2, f.y2, f.z2)
			var a := p.lerp(q, clampf(k * 1.5 - 0.4, 0, 1))
			var b := p.lerp(q, clampf(k * 1.5, 0, 1))
			_bit(a, b, Color(1, 0.88, 0.5, 1.0 - k * 0.5))
		"beam":
			var q := U.to_screen(f.x2, f.y2, f.z2)
			var c: Color = f.col if f.has("col") else Color(DB.teams[f.team].light)
			var w := (1.8 if f.has("wide") else 1.0) * (0.85 + 0.15 * sin(clk * 90))
			_fx.draw_line(p, q, Color(c, (1 - k) * 0.22), 10 * w)
			_fx.draw_line(p, q, Color(c, (1 - k) * 0.55), 5 * w * (1 - k * 0.5))
			_fx.draw_line(p, q, Color(1, 1, 1, 1 - k), 2 * w * (1 - k * 0.4))
			_sparks(q, 12 * w, k, v, 6, c.lightened(0.4))
			if f.has("wide"):   # relsli to'p: nur atrofida spiral iz
				var side := (q - p).orthogonal().normalized()
				var n := mini(40, int(p.distance_to(q) / 7))
				for i in n:
					var at := p.lerp(q, float(i) / n)
					_bit(at + side * sin(i * 0.9) * (3 + k * 7), p.lerp(q, float(i + 1) / n) + side * sin((i + 1) * 0.9) * (3 + k * 7), Color(c, 0.8 * (1 - k)))
		"flame":
			var q := U.to_screen(f.x2, f.y2, 5)
			for i in 9:
				var s := fmod(i / 9.0 + k * 0.7, 1)
				_spr("fire", v + i, p.lerp(q, s) + Vector2(sin(i * 2.7 + k * 9) * s * 4, -s * s * 5), 5 + s * 15, (1 - k) * (1 - s * 0.35), i + k * 4)
			_spr("smoke", v, q - Vector2(0, 8 + k * 14), 12 + k * 12, 0.3 * (1 - k), k)
			_sparks(q, 14, k, v, 4, Color(1, 0.72, 0.3))
		"shock":
			_ring(p, maxf(1, r * k * 1.414), Color(1, 0.9, 0.7, (1 - k) * 0.8), 4 * (1 - k) + 1)
			for i in 12:
				var a := i / 12.0 * TAU + v
				_spr("puff", v + i, U.to_screen(f.x + cos(a) * r * k, f.y + sin(a) * r * k, 3), minf(r * 0.3, 26) * (0.6 + k), 0.4 * (1 - k), a)
		"pulse":
			_ring(p, r * (0.2 + k * 0.8) * 1.414, Color(0.89, 0.75, 0.43, (1 - k) * 0.85), 5 * (1 - k) + 1)
			_ring(p, r * (0.1 + k * 0.6) * 1.414, Color(0.89, 0.75, 0.43, (1 - k) * 0.4), 2)
		"bubble": _ring(p - Vector2(0, 8), r * 1.3, Color(0.55, 0.86, 1, (1 - k) * 0.9), 1.5, 0.7)
		"spark": _sparks(p, 9, k, v, 5, Color(1, 0.82, 0.45))
		"corpse":   # yiqilgan robot dastlab uchqun sochib, tutab turadi
			var t := k * f.dur as float
			if t < 0.35: _sparks(p - Vector2(0, 6), 13, t / 0.35, v, 7, Color(0.6, 0.9, 1))
			if t < 0.3: _spr("flash", v, p - Vector2(0, 6), 16 * (1 - t), 1 - t / 0.3, v)
			if t < 2.4:
				for i in 2:
					var s := fmod(t * 0.9 + i * 0.5, 1)
					_spr("smoke", v + i, p - Vector2(sin(i + t) * 2, 4 + s * 16), 5 + s * 8, 0.45 * (1 - s) * (1 - t / 2.4), v + s)
		"hulk":   # yonayotgan korpus: oldin alanga, keyin siyraklashgan tutun
			var t := k * f.dur as float
			var hot := clampf(1 - t / 6, 0, 1)
			for i in 3:
				var s := fmod(t * 0.8 + i / 3.0, 1)
				_spr("smoke", v + i, p - Vector2(sin(i + t) * 3 - s * 8, 6 + s * 30), r * (0.6 + s * 1.1), 0.6 * (1 - s) * minf(1, s * 6) * clampf((f.dur - t) / 4, 0, 1), v + s)
				if hot > 0 and not _behind(p, f.x + f.y): _spr("fire", v + i + int(t * 9), p + Vector2((i - 1) * r * 0.45, -4 - fmod(t * 1.7 + i * 0.4, 1) * 7), r * (0.35 + 0.3 * hot), 0.85 * hot, i + t)
		"crash":   # qulayotgan samolyot ortidagi alanga va tutun
			for i in 7:
				var s := maxf(0, k - i * 0.05)
				var at := U.to_screen(lerpf(f.x, f.x2, s), lerpf(f.y, f.y2, s), f.z * (1 - s * s))
				_spr("fire" if i < 2 else "smoke", v + i, at - Vector2(0, i * 2), r * (0.8 + i * 0.2), 0.9 - i * 0.12, v + i + k * 3)
		"ruin": _ruin_fx(f, k * f.dur, v)
		"sink": _sink_fx(f, k, v)
		"heal":
			var c := Color(0.43, 1, 0.5, 1 - k)
			p = (p - Vector2(0, k * 14)).round()
			_fx.draw_rect(Rect2(p - Vector2(1, 3), Vector2(2, 6)), c)
			_fx.draw_rect(Rect2(p - Vector2(3, 1), Vector2(6, 2)), c)

## Portlash, alanga va nurlar atrofni yoritadi (ayniqsa tunda ko'rinadi)
func _draw_flares() -> void:
	var lag := _time_lag()
	var big := view.grow(160)
	var lit := func(p: Vector2, r: float, c: Color) -> void: _glow.draw_texture_rect(_glow_tex, Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2, r * 1.2)), false, c)
	for f in S.effects:
		var t: float = f.t + lag
		if t < 0 or t >= f.dur: continue
		var p := U.to_screen(f.x, f.y, f.z)
		if not big.has_point(p): continue
		var k: float = t / f.dur
		match f.type:
			"exp": if k < 0.6: lit.call(p, f.r * (3.2 + k * 2), Color(1, 0.5, 0.2, 0.42 * (1 - k / 0.6)))
			"flash":
				if t > 0.12: continue
				var tip := _muzzle(f.get("src", 0)) if f.get("src", 0) else []
				if not tip.is_empty(): p = U.to_screen(tip[0].x, tip[0].y, tip[1])
				lit.call(p, f.r * 4.5, Color(1, 0.75, 0.35, 0.6 * (1 - t / 0.12)))
			"beam": lit.call(U.to_screen(f.x2, f.y2, f.z2), 26, Color(f.col if f.has("col") else Color(DB.teams[f.team].light), 0.6 * (1 - k)))
			"flame": lit.call(U.to_screen(f.x2, f.y2, 4), 38, Color(1, 0.55, 0.2, 0.5 * (1 - k)))
			"fire", "crash": lit.call(p if f.type == "fire" else U.to_screen(lerpf(f.x, f.x2, k), lerpf(f.y, f.y2, k), f.z * (1 - k * k)), 24, Color(1, 0.55, 0.2, 0.4 * (1 - k * 0.6)))
	for it in _ground:   # yonayotgan binolar atrofini yoritadi
		if it.e == null or it.e.is_unit or it.e.hp >= it.e.max_hp * 0.5: continue
		var lvl := hurt_of(it.e)
		if lvl < 2 or not S.visible_to_player(it.e): continue
		var list := _wounds(it.e, lvl)
		if not list.is_empty(): lit.call(it.pos + U.to_screen(list[0][0], list[0][1], list[0][2]), (22 + it.e.w * 6) * (1.3 if lvl == 3 else 0.9), Color(1, 0.5, 0.2, 0.34 + 0.08 * sin(clk * 11 + it.e.id) + 0.06 * sin(clk * 17)))
	for p in S.projectiles:
		if p.kind == "rocket" and p.t + lag >= 0 and S.vis[0][clampi(S.tile_of(p.x, p.y), 0, S.vis[0].size() - 1)]: lit.call(_shot_at(p, (p.t + lag) / p.dur)[0], 13, Color(1, 0.6, 0.25, 0.5))

## Havodagi qoldiqlar: qulayotgan samolyot va uchib ketgan minora
func _draw_falling() -> void:
	var lag := _time_lag()
	for f in S.effects:
		if f.type != "crash" and f.type != "toss": continue
		var k := clampf((f.t + lag) / f.dur, 0, 1)
		if f.type == "toss":   # portlashdan uchib ketgan minora
			if f.t < 0: continue
			var top := "ut|%s|%d|%d|1" % [Sprites.skin(f.kind, f.team), DB.team_id(f.team), Sprites.qdir(f.dir + k * 9)]
			if Sprites.has(top): _burnt(_upper, Sprites.pair(top)[0], U.to_screen(lerpf(f.x, f.x2, k), lerpf(f.y, f.y2, k), 4 * k * (1 - k) * 34), 1.0, f.team)
			continue
		if f.type == "crash":
			var at := U.to_screen(lerpf(f.x, f.x2, k), lerpf(f.y, f.y2, k), f.z * (1 - k * k)) + Vector2(0, DB.units[f.kind].get("hover", 40.0))
			_blit(_upper, Sprites.pair(_crash_key(f, k))[0], at, 1.0, DB.tint(f.team))

const RUIN := 1.6     # soniya: bino shuncha vaqtda parchalanib qulaydi, keyin vayronasi yerda qoladi
var _ruins := {}      # qulagan bino -> parchalari (faqat ko'rinish)

## Bino rasmi uchburchak parchalarga bo'linadi: har biri [markazi, uchlari, uv, tushadigan joyi, kechikishi, tushish vaqti, burilishi, otilish balandligi, qorayishi].
## Yerdagi qismi deyarli joyida qoladi, balanddagilari bino turgan maydonga sochiladi
func _shards(f: Dictionary) -> Dictionary:
	var id := [f.kind, f.x, f.y, f.team]
	if _ruins.has(id): return _ruins[id]
	var kind: String = f.kind + (str(f.floors) if f.kind == "house" and f.floors > 1 else "")
	var key := "b|%s|%d|5|1|0|0" % [Sprites.skin(kind, f.team, f.get("side", -1)), DB.team_id(f.team)]
	if not Sprites.has(key): return {}
	if _ruins.size() > 40: _ruins.clear()
	var spr: Sprites.Spr = Sprites.pair(key)[0]
	var size := spr.src.size
	var step := clampf(sqrt(size.x * size.y / 110), 9, 22)
	var nx := maxi(2, roundi(size.x / step))
	var ny := maxi(2, roundi(size.y / step))
	var half := Vector2(size.x * 0.44, size.x * 0.22)   # yerdagi maydonning yarmi
	var v := int(f.x * 7 + f.y * 13)
	var at := func(i: int, j: int) -> Vector2:   # to'r tuguni: ichkaridagilari tasodifiy surilgan
		var q := Vector2(i, j)
		if i > 0 and i < nx: q.x += (U.hash2(v + i, j, 21) - 0.5) * 0.7
		if j > 0 and j < ny: q.y += (U.hash2(v + i, j, 22) - 0.5) * 0.7
		return q * size / Vector2(nx, ny)
	var out := []
	var tall := maxf(1, -spr.off.y)
	for j in ny: for i in nx:
		var c: Array[Vector2] = [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
		for t: Array in ([[0, 1, 2], [0, 2, 3]] if (i + j) % 2 else [[0, 1, 3], [1, 2, 3]]):
			var n := out.size()
			var mid: Vector2 = (c[t[0]] + c[t[1]] + c[t[2]]) / 3
			var from := mid + spr.off
			var r := [U.hash2(v + n, 1, 23), U.hash2(v + n, 2, 24), U.hash2(v + n, 3, 25), U.hash2(v + n, 4, 26)]
			var x: float = clampf(from.x * (0.75 + r[0] * 0.5), -half.x, half.x)
			var edge := half.y * (1 - absf(x) / half.x)
			var y: float = maxf(from.y, lerpf(-edge, edge, r[1]))
			y -= maxf(0, 1 - Vector2(x / half.x, y / half.y).length()) * minf(20, half.x * 0.3) * r[2]   # o'rtasi uyum bo'lib turadi
			y = maxf(y, from.y - 4)   # yerdagi parcha ko'tarilmaydi
			var high := maxf(0, y - from.y)
			var hop: float = (14 + r[3] * 34) if r[2] > 0.82 and high > 8 else 0.0   # ba'zilarini portlash yuqoriga otadi
			if hop: x *= 1.35
			var pts := []
			var uv := []
			for q: int in t:
				pts.append(c[q] - mid)
				uv.append((spr.src.position + c[q]) / Sprites.sheet.get_size())
			out.append([from, pts, uv, Vector2(x, y), 0.1 + r[0] * 0.22 + 0.16 * clampf(-from.y / tall, 0, 1), minf(0.95, sqrt((high + hop * 2) / 260.0) + 0.05), (r[1] - 0.5) * minf(3.6, high / 9.0), hop, 0.55 + r[3] * 0.5])
	out.sort_custom(func(p: Array, q: Array) -> bool: return p[3].y < q[3].y)
	_ruins[id] = {list = out, page = spr.page}
	return _ruins[id]

## Qulayotgan bino va uning vayronasi: hamma parcha bitta chaqiruvda
func _draw_ruin(n: Node2D, f: Dictionary, t: float) -> void:
	var g := _shards(f)
	if g.is_empty(): return
	var base := U.to_screen(f.x, f.y).round()
	if not view.grow(200).has_point(base): return
	var still := t >= RUIN
	if not still or not g.has("pts"):   # yotgan vayrona qayta hisoblanmaydi
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		var cols := PackedColorArray()
		var ids := PackedInt32Array()
		var red: float = 4.0 * DB.tint(f.team)
		var green: float = 4.0 * g.page
		var shake := Vector2(sin(t * 70) * 1.5 * (1 - t / 0.35), 0) if t < 0.35 else Vector2.ZERO
		for s: Array in g.list:
			var k := clampf((t - s[4]) / s[5], 0, 1)
			var land: Vector2 = s[3]
			var from: Vector2 = s[0]
			var p := base + Vector2(lerpf(from.x, land.x, k), lerpf(from.y, land.y, k * k) - s[7] * 4 * k * (1 - k)) + shake
			var flat := Vector2(1 - 0.12 * k, 1 - 0.35 * k * minf(1, absf(s[6])))
			var dark := lerpf(1, s[8], k)
			for i in 3:
				ids.append(ids.size())
				pts.append(p + (s[1][i] as Vector2).rotated(s[6] * k) * flat)
				uvs.append(s[2][i])
				cols.append(Color(dark + red, dark * 0.95 + green, dark * 0.92, 1))
		if still: g.merge({pts = pts, uvs = uvs, cols = cols, ids = ids})
		else:
			RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), ids, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), Sprites.sheet.get_rid())
			return
	var a := clampf((f.dur - t) / 4, 0, 1)
	var c: PackedColorArray = g.cols
	if a < 1:
		c = c.duplicate()
		for i in c.size(): c[i].a = a
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), g.ids, g.pts, c, g.uvs, PackedInt32Array(), PackedFloat32Array(), Sprites.sheet.get_rid())

## Ekrandagi nuqtani oldinroqda turgan bino to'sadimi: uzoq yonadigan olov uning tomida yonayotgandek ko'rinmasin
func _behind(p: Vector2, d: float) -> bool:
	for z: float in [6.0, 18.0, 32.0]:
		var w := U.to_world(p + Vector2(0, z)) / T
		var x := floori(w.x)
		var y := floori(w.y)
		if x < 0 or y < 0 or x >= S.W or y >= S.H or not S.bld[y * S.W + x]: continue
		var b := S.get_ent(S.bld[y * S.W + x])
		if b and b.x + b.y > d and b.kind != "wall" and S.visible_to_player(b): return true
	return false

## Qulash changi, uchqunlari, keyin vayronadagi olov va tutun
func _ruin_fx(f: Dictionary, t: float, v: int) -> void:
	var size: float = maxf(DB.buildings[f.kind].w, DB.buildings[f.kind].h) * 16.0
	if t < 0.5:   # ichidan yorib chiqqan portlashlar
		for i in 3:
			var q := (t - i * 0.12) / 0.26
			if q > 0 and q < 1: _spr("flash" if q < 0.3 else "fire", v + i, U.to_screen(f.x + (U.hash2(v, i, 31) - 0.5) * size, f.y + (U.hash2(v, i, 32) - 0.5) * size, 10 + i * 9), size * (0.8 + q * 0.6), 1 - q * q, v + i)
		_debris(f.x, f.y, 14, size * 0.8, t / 0.5, v, 16)
	if t > 0.4 and t < 2.8:   # yerga urilgan parchalardan ko'tarilgan chang
		var k := (t - 0.4) / 2.4
		var wide := 1 - (1 - k) * (1 - k)
		for i in 12:
			var a := i / 12.0 * TAU + v
			var d := size * (0.5 + wide * (0.8 + 0.3 * U.hash2(v, i, 33)))
			_spr("puff", v + i, U.to_screen(f.x + cos(a) * d, f.y + sin(a) * d, 3 + k * 14), size * (0.6 + wide * 0.9), 0.6 * (1 - k) * minf(1, k * 8), a + k)
	if t > 0.9:   # vayrona yonib turadi
		var hot := clampf(1 - t / 9, 0, 1)
		var thin := clampf((18 - t) / 8, 0, 1)
		for i in 3:
			var p := U.to_screen(f.x + (U.hash2(v, i, 34) - 0.5) * size * 1.1, f.y + (U.hash2(v, i, 35) - 0.5) * size * 1.1).round()
			var s := fmod(t * 0.6 + i / 3.0, 1)
			if thin > 0: _spr("smoke", v + i, p - Vector2(sin(i + t) * 3 - s * 10, 6 + s * 36), 9 + s * 17, 0.5 * (1 - s) * minf(1, s * 6) * thin, v + s)
			if hot > 0 and not _behind(p, f.x + f.y): _spr("fire", v + i + int(t * 9), p - Vector2(0, 4 + fmod(t * 1.7 + i * 0.4, 1) * 6), 11 + 9 * hot, 0.9 * minf(1, hot * 2), i + t)

# ---------- Tuman ustidagi belgilar ----------
func _bar(p: Vector2, w: float, f: float, c := Color.TRANSPARENT) -> void:
	p = p.round()
	if c.a == 0: c = Color("3ccf5a") if f > 0.6 else Color("ffc04a") if f > 0.3 else Color("cf3a2c")
	_over.draw_rect(Rect2(p - Vector2.ONE, Vector2(roundf(w) + 2, 4)), Color("0e0c0a"))
	_over.draw_rect(Rect2(p, Vector2(maxf(1, roundf(w * clampf(f, 0, 1))), 2)), c)

func _text(p: Vector2, s: String, c: Color, size := 12, w := 60) -> void:
	_over.draw_string_outline(UiTheme.font(size), p, s, HORIZONTAL_ALIGNMENT_CENTER, w, UiTheme.px(size), 3, Color("0e0c0a"))
	_over.draw_string(UiTheme.font(size), p, s, HORIZONTAL_ALIGNMENT_CENTER, w, UiTheme.px(size), c)

func _draw_over() -> void:
	if S == null: return
	for list: Array[Item] in [_ground, _air]:
		for it in list:
			var e := it.e
			if e == null or it.parts.is_empty(): continue   # rasmi yo'q bitta obyekt qolganlarning HP chizig'ini to'xtatmasin
			var marked := selected.has(e.id) or hover == e.id
			var top: Vector2 = it.parts[0][2] + Vector2(0, (_unit_top(e) if e.is_unit else it.parts[0][0].off.y) - 6)
			if not e.is_unit:
				var icon := top - Vector2(30, 3)
				if e.repairing and fmod(clk * 3, 1) < 0.6: Icons.put(_over, "repair", top + Vector2(-12, -28), 24, Color("f4f2ea"))
				elif (e.owner == 0 and e.def.power < 0 and S.players[0].low_power or _idle(e)) and e.built >= 1 and fmod(clk * 2.5, 1) < 0.6: Icons.put(_over, "bolt", top + Vector2(-12, -28), 24, Color("ffc04a"))
				if not e.garrison.is_empty(): _text(icon, "%d/%d" % [e.garrison.size(), e.gar_cap()], Color(DB.teams[e.owner].light))
				if e.cap_t > 0: _bar(top + Vector2(-9, 5), 18, e.cap_t / e.def.hold, Color(DB.teams[e.cap_by].light))
				if e.plus_p >= 0 and e.owner == 0: _bar(top + Vector2(-14, 5), 28, e.plus_p / Economy.plus_price(S, e), Color("7fd6ff"))
				if tool == "boost" and e.owner == 0 and e.plus_p < 0 and Economy.plus_why(S, e) == "": _text(top + Vector2(-30, -8), "$%d" % Economy.plus_price(S, e), Color("9cff9c") if S.players[0].credits >= Economy.plus_price(S, e) else Color("ffb070"), 14)
				if e.def.has("income") and e.owner < 2 and e.built >= 1: _bar(top + Vector2(-9, 5), 18, e.inc_t / e.def.income.every, Color("ffc04a"))
				if marked or e.hp < e.max_hp or all_hp and e.kind != "wall" and e.kind != "bridge": _bar(top - Vector2((e.w + e.h) * 7.2, 0), (e.w + e.h) * 14.4, e.hp / e.max_hp)
				continue
			if not marked and not all_hp and (e.owner != 0 or e.hp >= e.max_hp * 0.999): continue
			var w := 12.0 if e.infantry else e.radius * 2.4
			_bar(top - Vector2(w / 2, 0), w, e.hp / e.max_hp)
			if e.def.has("shield"): _over.draw_rect(Rect2((top - Vector2(w / 2, 3)).round(), Vector2(roundf(w * e.shield / e.def.shield.max), 1)), Color("7fd6ff"))
			if e.cargo > 0 and marked: _over.draw_rect(Rect2((top + Vector2(-w / 2, 3)).round(), Vector2(roundf(w * e.cargo / e.def.capacity), 1)), Color("ffc04a"))
			if e.def.has("ammo") and e.owner == 0 and marked:
				for i in e.ammo: _over.draw_rect(Rect2((top + Vector2(-w / 2 + i * 4, 3)).round(), Vector2(3, 1)), Color("ffe09a"))
			if e.stance and marked: _over.draw_rect(Rect2((top + Vector2(-w / 2 - 6, -1)).round(), Vector2(4, 4)), PATROL if e.stance == Ent.HOLD else Color("ff8a5a"))
			if marked and S.relief and not e.is_air() and not e.naval and S.level(e) > 0:
				var q := top + Vector2(w / 2 + 7, 1)
				_over.draw_colored_polygon(PackedVector2Array([q + Vector2(-4, 3), q + Vector2(4, 3), q + Vector2(0, -4)]), Color("ffe09a"))
			if marked and S.sheltered(e): _over.draw_circle(top + Vector2(w / 2 + 15, 1), 3, Color("5fbf4a"))
			for i in e.rank(): _over.draw_rect(Rect2((top + Vector2(-3 + i * 4, -6)).round(), Vector2(3, 3)), Color("ffc04a"))
	var tr := S.get_ent(aim_tree)
	if tr:
		var at := U.to_screen(tr.x, tr.y)
		_ellipse(_over, at.round(), 13, SEL_ENEMY)
		_bar(at + Vector2(-10, 6), 20, tr.hp / tr.max_hp)
	_draw_ranges()
	_draw_orders()
	for id: int in selected:
		var b := S.get_ent(id)
		if b and not b.is_unit and b.owner == 0 and b.rally != Vector2.INF:
			var q := U.to_screen(b.rally.x, b.rally.y)
			_over.draw_dashed_line(U.to_screen(b.x, b.y), q, SEL, 1, 4)
			_ellipse(_over, q, 4, SEL)
	for st in S.strikes: _draw_strike(st)
	for q in marks:
		var c := U.to_screen(q.x, q.y)
		var k := fmod(clk * 0.7, 1.0)
		_ellipse(_over, c, 40, Color("9cff9c"))
		_ellipse(_over, c, 40 + 26 * k, Color(0.61, 1, 0.61, 1 - k))
		Icons.put(_over, "flag", c - Vector2(12, 30 + 3 * sin(clk * 3)), 24, Color("9cff9c"))
	_draw_ghost()
	if marker_t < 0.6:
		_ellipse(_over, U.to_screen(marker.x, marker.y), (16 * (1 - marker_t / 0.6) + 4) * 1.4, marker_col)

## Obyektning ta'sir doiralari: [radius (katak), rang, uzuq chiziqmi]. Masofa markazdan nishon chetigacha (Combat.dist_to)
func ranges_of(e: Ent) -> Array[Array]:
	var out: Array[Array] = []
	if not e.is_unit and e.built < 1: return out
	var fire := Color("ff8a5a") if S.friends(e.owner, 0) else Color("ff4a3a")
	var w := e.weapon
	if not w.is_empty():
		if w.get("airOnly", false): fire = Color("7fd6ff")
		out.append([float(w.range), fire, false])
		if w.get("minRange", 0.0) > 0: out.append([float(w.minRange), fire, true])
	elif not e.garrison.is_empty():
		var r := 0.0
		for g in e.garrison:
			var gw: Dictionary = DB.units[g.kind].get("weapon", {})
			if not gw.is_empty(): r = maxf(r, gw.range + 1)
		if r > 0: out.append([r, fire, false])
	if e.def.has("pulse"): out.append([float(Economy.pulse_of(e).radius), fire, false])
	if e.def.has("field"): out.append([float(e.def.field.radius), Color("7fd6ff"), true])
	if e.def.has("dome"): out.append([float(e.def.dome.radius), Color("7fd6ff"), true])
	if Combat.ambusher(S, e): out.append([2.0 if S.in_cover(e) else 3.0, Color("b9a6ff"), true])   # shu yaqinlikda payqaladi
	if e.def.has("healer"): out.append([float(e.def.healer.radius), Color("6eff80"), true])
	return out

## Guruhda bir xil rangli doiralarning faqat tashqi chegarasi chiziladi
func _draw_ranges() -> void:
	var groups := {}
	var n := 0
	if ghost != "":
		# joylashtirilayotgan bino: faqat o'zining doirasi
		var g := Ent.new()
		g.def = DB.buildings[ghost]
		g.weapon = g.def.get("weapon", {})
		g.built = 1.0
		var at := U.to_screen((ghost_tile.x + g.def.w / 2) * T, (ghost_tile.y + g.def.h / 2) * T)
		for r: Array in ranges_of(g): groups[[r[1], r[2]]] = [Vector3(at.x, at.y * 2, r[0] * T * sqrt(2))]
	for id: int in (selected if ghost == "" else {}):
		var e := S.get_ent(id)
		if e == null or e.dead or not S.visible_to_player(e): continue
		n += 1
		if n > 60: break
		var c := ent_pos(e)
		for r: Array in ranges_of(e):
			if selected.size() > 1 and r[2] and not e.weapon.is_empty(): continue   # guruhda ichki doira chalkashtiradi
			var key := [r[1], r[2]]
			if not groups.has(key): groups[key] = []
			groups[key].append(Vector3(c.x, c.y * 2, r[0] * T * sqrt(2)))
	for key: Array in groups:
		var lines := _outline(groups[key], key[1])
		if lines.is_empty(): continue
		_over.draw_multiline(lines, Color(0, 0, 0, 0.45), 4)
		_over.draw_multiline(lines, Color(key[0], 0.9), 2)

## Doiralar birlashmasining tashqi chegarasi: har doirada boshqalari yopgan yoylar topiladi, qolgani chiziladi.
## Har kadrda ishlaydi, shuning uchun bo'lak-bo'lak emas, yoylar bo'yicha hisoblanadi
func _outline(list: Array, dashed: bool) -> PackedVector2Array:
	var lines := PackedVector2Array()
	var seg := 96 if list.size() < 6 else 48
	var n := list.size()
	for i in n:
		var o: Vector3 = list[i]
		var hid := PackedVector2Array()   # yopilgan yoylar [boshi, oxiri]
		var gone := false
		for j in n:
			if j == i: continue
			var q: Vector3 = list[j]
			var dx := q.x - o.x
			var dy := q.y - o.y
			var d := sqrt(dx * dx + dy * dy)
			if d >= o.z + q.z: continue
			if d + o.z <= q.z and (d > 0.01 or q.z > o.z or j < i):
				gone = true   # butunlay boshqasining ichida
				break
			if d + q.z <= o.z or d < 0.01: continue
			var half := acos(clampf((d * d + o.z * o.z - q.z * q.z) / (2 * d * o.z), -1, 1))
			var a := fposmod(atan2(dy, dx) - half, TAU)
			if a + half * 2 > TAU:
				hid.append(Vector2(a, TAU))
				hid.append(Vector2(0, a + half * 2 - TAU))
			else: hid.append(Vector2(a, a + half * 2))
		if gone: continue
		hid.sort()
		var at := 0.0
		for h in hid:
			if h.x > at: _arc(lines, o, at, h.x, seg, dashed)
			at = maxf(at, h.y)
		if at < TAU: _arc(lines, o, at, TAU, seg, dashed)
	return lines

func _arc(lines: PackedVector2Array, o: Vector3, from: float, to: float, seg: int, dashed: bool) -> void:
	var st := TAU / seg
	var k := int(from / st)
	while k * st < to:
		if not (dashed and k % 4 > 1):
			var a := maxf(from, k * st)
			var b := minf(to, (k + 1) * st)
			lines.append(Vector2(o.x + cos(a) * o.z, (o.y + sin(a) * o.z) / 2))
			lines.append(Vector2(o.x + cos(b) * o.z, (o.y + sin(b) * o.z) / 2))
		k += 1

## Tanlangan birliklarning yo'li: joriy manzil, keyin navbat
func _draw_orders() -> void:
	var lines := {}   # rang -> nuqtalar: hammasi bitta chaqiruvda chiziladi
	_order_lines(lines)
	for c: Color in lines: if not lines[c].is_empty(): _over.draw_multiline(lines[c], c, 1)

## Uzuq chiziqning faqat ekrandagi qismi
func _dashes(out: PackedVector2Array, a: Vector2, b: Vector2, dash: float) -> void:
	var l := a.distance_to(b)
	if l < 1: return
	var d := (b - a) / l
	var v := view.grow(8)
	var t0 := 0.0
	var t1 := l
	for ax in 2:
		if absf(d[ax]) < 0.0001:
			if a[ax] < v.position[ax] or a[ax] > v.end[ax]: return
			continue
		var p := (v.position[ax] - a[ax]) / d[ax]
		var q := (v.end[ax] - a[ax]) / d[ax]
		t0 = maxf(t0, minf(p, q))
		t1 = minf(t1, maxf(p, q))
	var t := floorf(t0 / (dash * 2)) * dash * 2
	while t < t1:
		out.append(a + d * t)
		out.append(a + d * minf(t + dash, l))
		t += dash * 2

func _order_lines(lines: Dictionary) -> void:
	var dash := 5.0 if selected.size() <= 10 else 10.0
	var n := 0
	for id: int in selected:
		var u := S.get_ent(id)
		if u == null or not u.is_unit or u.owner != 0 or (u.queue.is_empty() and n > 12): continue
		n += 1
		if n > 40: return
		var p := U.to_screen(u.x, u.y, u.alt())
		var cur := {type = u.order, x = u.ox, y = u.oy, target = u.otarget}
		var list: Array = [] if u.order == "idle" else [cur]
		list.append_array(u.queue)
		for q: Dictionary in list:
			var at := Vector2(q.get("x", 0.0), q.get("y", 0.0))
			if q.type in ["attack", "enter", "capture", "return"]:
				var t := S.get_ent(q.target)
				if t == null or t.dead or not S.visible_to_player(t): continue
				at = Vector2(t.x, t.y)
			elif q.type == "harvest": at = Vector2(q.target % S.W + 0.5, q.target / S.W + 0.5) * T
			var to := U.to_screen(at.x, at.y)
			var c := PATROL if u.patrol else Color("ff8a5a") if q.type == "attack" or q.type == "amove" else SEL
			c.a = 0.55
			if not lines.has(c): lines[c] = PackedVector2Array()
			var pts: PackedVector2Array = lines[c]
			_dashes(pts, p, to, dash)
			lines[c] = pts
			if q.type == "enter" or q.type == "capture": Icons.put(_over, "enter", to - Vector2(6, 14 + absf(sin(clk * 4)) * 4), 12, SEL)
			else: _over.draw_rect(Rect2(to.round() - Vector2.ONE, Vector2(3, 3)), c)
			p = to

const DOME: Array[int] = [4, 7, 9, 11, 12, 13, 14, 15, 15, 16, 16, 16, 15]   # parashyut qatorlarining yarim eni
func _draw_strike(st: Dictionary) -> void:
	if st.kind == "rocks": return   # qoyalarning o'zi: _upper dagi "rocks" effekti
	var p := U.to_screen(st.x, st.y)
	var r: float = st.radius * T * 1.414
	var k := minf(1, st.t / st.delay)
	var c := Color(1, 0.24, 0.16, 0.6 + 0.4 * sin(clk * 12))
	if st.kind == "frost" or st.kind == "drop": c = Color(Color("a6e4ff") if st.kind == "frost" else Color("b9cf4c"), c.a)
	elif st.kind == "tremor" or st.kind == "tunnel" or st.kind == "cargo": c = Color(Color({tremor = "e0a060", tunnel = "a8e05a", cargo = "4d8fe0"}[st.kind]), c.a)
	_ellipse(_over, p, r, c)
	_ellipse(_over, p, r * (1 - k), c)
	if st.kind == "frost":
		# ayoz: markazga yog'ilayotgan qor (yerdagi qirov _draw_marks da, birliklar ostida)
		for i in 44:
			var a := i * 2.4
			var fall := fposmod(U.hash2(i, 3) + clk * 0.9, 1)
			var q := p + Vector2(cos(a), sin(a) * 0.5) * r * sqrt(U.hash2(i, 7)) + Vector2(sin(clk * 3 + i) * 4, -70 * (1 - fall))
			_flake(q.round(), i % 3 == 0, minf(1, k * 3) * minf(1, fall * 5))
		return
	if st.kind == "tremor": return   # yoriqning o'zi yerda: _draw_marks
	if st.kind == "tunnel":
		# tuproq ko'tarilib, o'rtasida tuynuk ochiladi
		var w := 8 + 18 * k   # tuynukning o'zi yerda, birliklar ostida: _draw_decals
		for i in 14:
			var a := i * 2.4
			var h := absf(sin(clk * 5 + i * 1.3)) * 14 * k
			_over.draw_rect(Rect2((p + Vector2(cos(a) * (w + 5), sin(a) * (w + 5) * 0.5 - h)).round(), Vector2(3, 3)), Color("a98458") if i % 2 else Color("5a4128"))
		return
	if st.kind == "cargo":
		_barge(U.to_screen(st.fx, st.fy).lerp(p, smoothstep(0.0, 0.85, k)), Color(DB.teams[st.owner].color))
		return
	if st.kind == "drop":
		# qutilar parashyutda tushadi, yerda soyasi yig'iladi
		var mine := Color(DB.teams[st.owner].color)
		for i in Support.DROP:
			var spot := p + (Vector2.ZERO if i == 4 else Vector2((i % 2) * 44 - 22 + (i / 2) * 14 - 7, (i / 2) * 24 - 12))
			_disc(spot, 7 + 5 * k, Color(0, 0, 0, 0.12 + 0.22 * k))
			var q := (spot + Vector2(sin(clk * 2.4 + i * 1.7) * 5 * (1 - k), -(260 + i * 30) * (1 - k))).round()
			for x: int in [-14, -5, 5, 14]: _over.draw_line(q + Vector2(x, -32), q + Vector2(signi(x) * 3, -11), Color("2a2730"), 1)
			for h in DOME.size():
				var w: int = DOME[h]
				var y := -46 + h
				_over.draw_rect(Rect2(q + Vector2(-w - 1, y), Vector2(w * 2 + 2, 1)), Color("1b1920"))
				_over.draw_rect(Rect2(q + Vector2(-w, y), Vector2(w * 2, 1)), Color("e4decb").darkened(h * 0.03))
				_over.draw_rect(Rect2(q + Vector2(-w * 0.45, y), Vector2(w * 0.9, 1)), mine.lightened(0.15 - h * 0.03))
			_over.draw_rect(Rect2(q + Vector2(-6, -12), Vector2(12, 12)), Color("1b1920"))
			_over.draw_rect(Rect2(q + Vector2(-5, -11), Vector2(10, 10)), Color("4c5a62"))
			_over.draw_rect(Rect2(q + Vector2(-5, -8), Vector2(10, 3)), mine)
		return
	if st.kind == "orbital":
		var a := maxf(0, (k - 0.55) / 0.45)
		if a > 0:
			if not st.done: _ray(p, 3 + a * 15, a)
	elif k > 0.5 and not st.done:
		var m := (p - Vector2(0, 700 * (1 - (k - 0.5) / 0.5))).round()
		if _rocket == null: _rocket = _art(ROCKET, ROCKET_COL)
		# dumidagi alanga va siyraklashadigan tutun
		var tail := m - Vector2(0, _rocket.get_height() - 4)
		for i in range(9, -1, -1):
			var q := Sprites.fx_rect("fire" if i < 4 else "smoke", i + int(clk * 16) if i < 4 else i, 16 - i * 1.6 if i < 4 else 8 + i * 1.8, 0 if i < 6 else 1 if i < 8 else 2)
			_over.draw_texture_rect_region(Sprites.fx_tex, Rect2((tail - Vector2(sin(i * 2.1) * i * 0.5, 2 + i * 9) - q.size / 2).round(), q.size), q)
		_over.draw_texture(_rocket, m - Vector2(_rocket.get_width() / 2.0, _rocket.get_height()))

## Legion raketasi: uchi pastda
const ROCKET: Array[String] = [
	"aaa.aeeeffgga.aaa",
	"arraaeeeffggaarda",
	"arraaeeeffggaarda",
	"arrraeeeffggarrda",
	"arrraeeeffggarrda",
	".arraeeeffggarda.",
	"..araeeeffggada..",
	"...aaeeeffggaa...",
	"....aeeeffgga....",
	"....aeeeffgga....",
	"....ayyyyyyya....",
	"....aYYYYYYYa....",
	"....aeeeffgga....",
	"....aeeeffgga....",
	"....aeeeffgga....",
	"....aeekkkgga....",
	"....aeeeffgga....",
	"....aeeeffgga....",
	"....aeeeffgga....",
	"....aeekkkgga....",
	"....aeeeffgga....",
	"....aeeeffgga....",
	"....ayyyyyyya....",
	"....aYYYYYYYa....",
	"....aeeeffgga....",
	"....aeeeffgga....",
	"....aeeeffgga....",
	"....aRRrrrrda....",
	"....aRRrrrrda....",
	"....aRRrrrrda....",
	".....aRrrrda.....",
	".....aRrrrda.....",
	"......aRrda......",
	"......aRrda......",
	".......ara.......",
	"........a........",
]
const ROCKET_COL := {a = "14131a", e = "f2f0e4", f = "b9bcc0", g = "7d828c", d = "7a2018", R = "f0705a", r = "cc3828", y = "ffc04a", Y = "b07818", k = "3a3f4a"}
var _rocket: ImageTexture = null

func _art(rows: Array[String], pal: Dictionary) -> ImageTexture:
	var wide := 0
	for q in rows: wide = maxi(wide, q.length())
	var im := Image.create(wide, rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size(): for x in rows[y].length(): if rows[y][x] != ".": im.set_pixel(x, y, Color(pal[rows[y][x]]))
	return ImageTexture.create_from_image(im)

func _flake(q: Vector2, big: bool, a: float) -> void:
	_over.draw_rect(Rect2(q, Vector2(2, 2)), Color(0.94, 0.99, 1, a))
	if big:
		_over.draw_rect(Rect2(q + Vector2(-2, 0), Vector2(6, 1)), Color(0.75, 0.92, 1, a * 0.8))
		_over.draw_rect(Rect2(q + Vector2(0, -2), Vector2(1, 6)), Color(0.75, 0.92, 1, a * 0.8))

## Piksel-art doira: 2 pikselli qatorlardan, cheti zinapoya
func _pix_disc(n: Node2D, p: Vector2, r: float, c: Color) -> void:
	var o := (p / 2).round() * 2
	var h := int(r / 4)
	for y in range(-h, h + 1):
		var w := roundf(sqrt(maxf(0, r * r - 16.0 * y * y)) / 2) * 2
		if w > 0: n.draw_rect(Rect2(o + Vector2(-w, y * 2), Vector2(w * 2, 2)), c)

## Orbital nur: bir necha tusli ustun, chetlari titraydi, ichida pastga oqayotgan yorug' bo'laklar
func _ray(p: Vector2, w: float, a: float) -> void:
	var o := (p / 2).round() * 2
	var top := minf(view.position.y, o.y) - 20
	var tick := int(clk * 24)
	for i in 3: _pix_disc(_over, p, w * (3.4 - i * 0.8), Color(0.35, 0.78, 1, 0.16 * a))
	var bands := [[1.7, Color(0.16, 0.45, 0.86, 0.35 * a)], [1.2, Color(0.24, 0.66, 0.98, 0.6 * a)], [0.8, Color(0.55, 0.9, 1, 0.85 * a)], [0.42, Color(0.96, 1, 1, a)]]
	for b in 4:
		var c: Color = bands[b][1]
		var y := o.y
		var j := 0
		while y > top:
			var half := maxf(1, roundf((w * bands[b][0] + (U.hash2(j, tick, b) - 0.5) * (6 if b < 3 else 2)) / 2)) * 2
			_over.draw_rect(Rect2(o.x - half, y - 12, half * 2, 12), c)
			y -= 12
			j += 1
		var foot := roundf(w * bands[b][0] / 2) * 2
		for q in range(0, int(foot / 2), 2):   # tagi yumaloq
			var half := roundf(sqrt(foot * foot - 4.0 * q * q) / 2) * 2
			_over.draw_rect(Rect2(o.x - half, o.y + q, half * 2, 2), c)
	for i in 12:
		var x := roundf((U.hash2(i, 5) - 0.5) * w * 2.6 / 2) * 2
		var y := lerpf(top, o.y, fposmod(U.hash2(i, 6) + clk * (1.6 + U.hash2(i, 7)), 1))
		_over.draw_rect(Rect2(o.x + x, roundf(y / 2) * 2, 2, minf(16, o.y - y)), Color(0.9, 1, 1, 0.8 * a))
	for i in 10:   # tagidan sachragan uchqunlar
		var u := fposmod(U.hash2(i, 8) + clk * 2.2, 1)
		var dir := i * 2.4
		_over.draw_rect(Rect2((p + Vector2(cos(dir) * w * (1 + u * 3), sin(dir) * w * (0.5 + u * 1.5) - 36 * u * (1 - u))).round(), Vector2(2, 2)), Color(0.8, 0.97, 1, a * (1 - u)))

## Yer silkinishi yorig'i: bitta katta yoriq, undan ajralgan shoxlar va ingichka darzlar. O'rtasidan ikki uchiga qarab ochiladi va kengayadi,
## orqa devorida tuproq qatlamlari ko'rinadi, chetida siniq bo'laklar yotadi (hech narsa otilib uchmaydi). Rasm 2 pikselli kataklarda,
## ochilishi CRACK_STEPS bosqichda: har bosqich bitta tekstura, chizish — bitta chaqiruv.
## `_cracks`: [ekrandagi nuqtalar, ildizi ochiladigan payt 0..1, eng katta kengligi]
const CRACK_STEPS := 14
const CRACK_WALL: Array[Color] = [Color("3b2a19"), Color("96693f"), Color("7f5631"), Color("8a6038"), Color("5f4026"), Color("46301d"), Color("2f1f13"), Color("1d130c")]
var _crack_got := {}
func _cracks(x: float, y: float, r: float) -> Array:
	return _crack(x, y, r).lines

func _crack(x: float, y: float, r: float) -> Dictionary:
	var id := Vector2(x, y)
	if _crack_got.has(id): return _crack_got[id]
	if _crack_got.size() > 6: _crack_got.clear()
	var v := int(x * 3 + y * 7)
	var mid := U.to_screen(x, y)
	var lines := []
	var walk := func(from: Vector2, way: float, long: float, born: float, wide: float, s: int) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var at := from
		var gone := 0.0
		var j := 0
		while gone < long:
			var turn := way + (0.55 if j % 2 else -0.55) * (0.5 + U.hash2(s, j, 31))   # siniq chiziq: navbat bilan ikki tomonga
			var step := minf(10 + U.hash2(s, j, 32) * 18, maxf(4, long - gone))
			var to := at + Vector2(cos(turn), sin(turn) * 0.6) * step
			for q in range(0, int(step), 2): pts.append(at.lerp(to, q / step))
			at = to
			gone += step
			j += 1
		lines.append([pts, born, wide])
		return pts
	var base := (U.hash2(v, 1, 30) - 0.5) * 0.9   # ekranda yotiqroq: orqa devori ko'rinib tursin
	var main: PackedVector2Array = walk.call(mid - Vector2(cos(base), sin(base) * 0.6) * r * 1.35, base, r * 2.7, 0.0, 30.0, v)
	var shift := mid - main[main.size() / 2]
	for i in main.size(): main[i] += shift
	lines[0][0] = main
	for i in 4:
		var f: float = [0.2, 0.4, 0.6, 0.8][i] + (U.hash2(v, i, 33) - 0.5) * 0.08
		var born := 0.5 * absf(2 * f - 1) + 0.1
		var way := base + (0.0 if f > 0.5 else PI) + (0.95 + U.hash2(v, i, 34) * 0.4) * (1 if i % 2 else -1)
		var arm: PackedVector2Array = walk.call(main[int(main.size() * f)], way, r * (0.6 + U.hash2(v, i, 35) * 0.4), born, 15.0, v + i * 17 + 3)
		for j in 2: walk.call(arm[int(arm.size() * (0.4 + j * 0.3))], way + (0.8 if j else -0.8), r * (0.2 + U.hash2(v, i * 2 + j, 36) * 0.2), minf(0.75, born + 0.2), 4.0, v + i * 17 + j + 40)
	for i in 4: walk.call(main[int(main.size() * (0.12 + i * 0.25))], base + PI / 2 * (1 if i % 2 else -1), r * 0.32, 0.45, 4.0, v + i + 90)
	# kataklar: har biri qachon ochilishi (0..1)
	var box := Rect2(mid, Vector2.ZERO)
	for w: Array in lines: for q: Vector2 in w[0]: box = box.expand(q)
	var org := Vector2i(((box.position - Vector2(24, 24)) / 2).floor())
	var gw := int(box.size.x / 2) + 26
	var gh := int(box.size.y / 2) + 26
	var birth := PackedFloat32Array()
	birth.resize(gw * gh)
	birth.fill(9)
	var blocks := []   # siniq bo'laklar: [katak, eni, ochilish payti]
	for l in lines.size():
		var pts: PackedVector2Array = lines[l][0]
		var n := pts.size()
		for i in n:
			var at := U.to_world(pts[i])
			if S != null and (_over_void(at.x, at.y) or S.ore[S.tile_of(at.x, at.y)] > 0): continue   # suv, jar va ruda ostida yorilmaydi
			var f := i / float(n)
			var taper := minf(1, minf(f, 1 - f) / 0.38) if l == 0 else 1 - f
			var half := maxf(0.6, lines[l][2] / 4 * taper * (0.8 + 0.4 * U.hash2(i / 5, l, 37)))
			var from: float = 0.55 * absf(2 * f - 1) if l == 0 else lines[l][1] + (0.95 - lines[l][1]) * 0.6 * f
			var c := Vector2i((pts[i] / 2).round()) - org
			var ry := maxf(0.6, half * 0.62)
			for yy in range(-ceili(ry), ceili(ry) + 1):
				for xx in range(-ceili(half), ceili(half) + 1):
					var d := sqrt(xx * xx / (half * half) + yy * yy / (ry * ry))
					if d > 1: continue
					var k := (c.y + yy) * gw + c.x + xx
					birth[k] = minf(birth[k], from + (0.98 - from) * 0.8 * d)
			if lines[l][2] > 10 and i % 9 == 4 and U.hash2(i, l, 38) < 0.8:
				var up := 1 if U.hash2(i, l, 39) < 0.6 else -1   # ko'proq oldingi labda
				blocks.append([c + Vector2i(int(U.hash2(i, l, 40) * 7) - 3, up * (int(ry) + 3 + int(U.hash2(i, l, 41) * 4))), 2 + int(U.hash2(i, l, 42) * 4), from + 0.3])
	var cells := PackedInt32Array()
	for i in birth.size(): if birth[i] < 2: cells.append(i)
	_crack_got[id] = {lines = lines, org = org, w = gw, h = gh, birth = birth, cells = cells, blocks = blocks, step = -1, tex = null}
	return _crack_got[id]

func _draw_cracks(n: Node2D, x: float, y: float, r: float, k: float, a: float) -> void:
	var g := _crack(x, y, r)
	var step := int(k * CRACK_STEPS)
	if step == 0: return
	if g.step != step:
		g.step = step
		var im := _crack_image(g, step / float(CRACK_STEPS))
		if g.tex == null: g.tex = ImageTexture.create_from_image(im)
		else: g.tex.update(im)
	n.draw_texture_rect(g.tex, Rect2(Vector2(g.org) * 2, Vector2(g.w, g.h) * 2), false, Color(1, 1, 1, a))

func _crack_image(g: Dictionary, k: float) -> Image:
	var w: int = g.w
	var birth: PackedFloat32Array = g.birth
	var im := Image.create(w, g.h, false, Image.FORMAT_RGBA8)
	var deep := PackedByteArray()   # orqa labdan necha katak pastda
	deep.resize(birth.size())
	for i: int in g.cells:
		if birth[i] > k: continue
		var x := i % w
		var y := i / w
		var d := mini(deep[i - w] + 1, 40)
		deep[i] = d
		# orqa lab: o't ildizi osilgan qora chet, yonlari va oldingi yorug' lab
		if d == 1: im.set_pixel(x, y - 1, Color("4a3520", 0.85))
		if birth[i + w] > k:
			im.set_pixel(x, y + 1, Color("cfa26a") if U.hash2(x / 2, y, 43) < 0.75 else Color("a87c4c"))
			if U.hash2(x, y, 44) < 0.7: im.set_pixel(x, y + 2, Color("6b4a2c", 0.8))
		for e: int in [-1, 1]: if birth[i + e] > k and im.get_pixel(x + e, y).a == 0: im.set_pixel(x + e, y, Color("8a6440", 0.9))
		var layer := d - 1 + int(U.hash2(x / 3, 0, 45) * 2) if d > 1 else 0   # qatlamlar notekis
		var c := CRACK_WALL[mini(layer, 7)] if layer < 9 else Color("0c0705")
		if d > 1 and layer < 6 and U.hash2(x / 2, 7, 46) < 0.28: c = c.darkened(0.3)   # devordagi tik qirralar
		im.set_pixel(x, y, c)
	for q: Array in g.blocks:
		if q[2] > k: continue
		var c: Vector2i = q[0]
		var n: int = q[1]
		if c.x < n + 2 or c.y < 4 or c.x + n + 2 >= w or c.y + 4 >= g.h or deep[c.y * w + c.x] or deep[(c.y + 2) * w + c.x]: continue
		im.fill_rect(Rect2i(c.x - n, c.y + 2, n * 2 + 1, 1), Color(0.05, 0.03, 0.02, 0.45))
		im.fill_rect(Rect2i(c.x - n, c.y, n * 2, 2), Color("6a4a2c"))
		im.fill_rect(Rect2i(c.x, c.y, n, 2), Color("4c341f"))
		im.fill_rect(Rect2i(c.x - n + 1, c.y - 1, n * 2 - 2, 1), Color("b98d59"))
		im.fill_rect(Rect2i(c.x - n, c.y, n, 1), Color("a27848"))
	return im

## Yuk kemasi (havo yostig'ida): qal'adan qirg'oqqa tank olib keladi
func _barge(p: Vector2, team: Color) -> void:
	p = p.round()
	_disc(p + Vector2(0, 6), 30, Color(0, 0, 0, 0.3))
	for i in 10: _over.draw_rect(Rect2(p + Vector2(cos(i * 0.63) * 27, 5 + sin(i * 0.63) * 12 - absf(sin(clk * 9 + i)) * 3), Vector2(3, 2)), Color(0.9, 0.97, 1, 0.7))
	var hull := PackedVector2Array([p + Vector2(-26, 0), p + Vector2(0, -13), p + Vector2(26, 0), p + Vector2(0, 13)])
	var side := PackedVector2Array([p + Vector2(-26, 0), p + Vector2(0, 13), p + Vector2(26, 0), p + Vector2(26, 7), p + Vector2(0, 20), p + Vector2(-26, 7)])
	_over.draw_colored_polygon(side, Color("1f262c"))
	_over.draw_colored_polygon(hull, Color("4c5a62"))
	_over.draw_colored_polygon(PackedVector2Array([p + Vector2(-18, 0), p + Vector2(0, -9), p + Vector2(18, 0), p + Vector2(0, 9)]), Color("2c353b"))
	_over.draw_line(p + Vector2(-26, 3), p + Vector2(0, 16), team, 2)
	_over.draw_line(p + Vector2(0, 16), p + Vector2(26, 3), team.darkened(0.2), 2)
	# ustidagi tank yopqich ostida
	_over.draw_colored_polygon(PackedVector2Array([p + Vector2(-12, -3), p + Vector2(0, -12), p + Vector2(12, -3), p + Vector2(0, 5)]), team.darkened(0.1))
	_over.draw_colored_polygon(PackedVector2Array([p + Vector2(-12, -3), p + Vector2(0, 5), p + Vector2(0, 8), p + Vector2(-12, 1)]), team.darkened(0.45))
	_over.draw_colored_polygon(PackedVector2Array([p + Vector2(12, -3), p + Vector2(0, 5), p + Vector2(0, 8), p + Vector2(12, 1)]), team.darkened(0.6))

func _disc(p: Vector2, r: float, c: Color) -> void:
	_over.draw_set_transform(p, 0, Vector2(1, 0.5))
	_over.draw_circle(Vector2.ZERO, r, c)
	_over.draw_set_transform(Vector2.ZERO)

## Osmondan tushgan nur: yerga ellips bo'lib tegadi
func _tile_poly(x: int, y: int, c: Color) -> void:
	_over.draw_colored_polygon(PackedVector2Array([U.to_screen(x * T + 1, y * T + 1), U.to_screen(x * T + 31, y * T + 1), U.to_screen(x * T + 31, y * T + 31), U.to_screen(x * T + 1, y * T + 31)]), c)

func _draw_ghost() -> void:
	if ghost == "": return
	if ghost == "wall":
		var n := 0
		var cost := Economy.price(S.players[0], "wall")
		var money := S.players[0].credits
		var plan := {}
		var line := Economy.wall_line(wall_from if wall_from.x >= 0 else ghost_tile, ghost_tile, wall_box)
		for c in line: if S.can_place("wall", c.x, c.y, 0, true): plan[c] = true
		for c in line:
			var fits := plan.has(c)
			if fits: n += 1
			# sariq: joyi bor, lekin pul yetmaydi
			_tile_poly(c.x, c.y, Color(1, 0.24, 0.24, 0.4) if not fits else Color(1, 0.78, 0.3, 0.4) if n * cost > money else Color(0.3, 1, 0.3, 0.35))
		var show: Array = plan.keys()
		show.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x + a.y < b.x + b.y)
		for c: Vector2i in show:   # bo'lajak devorning o'zi, ulanishlari bilan
			_blit(_over, Sprites.pair("b|%s|0|5|0|0|0" % Sprites.skin(_wall_kind(c.x, c.y, 0, plan), 0))[0], U.to_screen((c.x + 0.5) * T, (c.y + 0.5) * T).round(), 0.6, DB.tint(0))
		if n > 0: _text(U.to_screen((ghost_tile.x + 0.5) * T, (ghost_tile.y + 0.5) * T) + Vector2(-90, -20), "%d × $%d = $%d" % [n, cost, n * cost], Color("ffc04a") if n * cost <= money else Color("ff7a5a"), 12, 180)
		return
	var d: Dictionary = DB.buildings[ghost]
	var good := S.can_place(ghost, ghost_tile.x, ghost_tile.y, 0, true)
	for y in range(ghost_tile.y, ghost_tile.y + int(d.h)):
		for x in range(ghost_tile.x, ghost_tile.x + int(d.w)):
			var tile_ok := x >= 0 and y >= 0 and x < S.W and y < S.H
			if tile_ok:
				var i := y * S.W + x
				tile_ok = (S.terrain[i] == U.Ter.WATER if d.get("naval", false) else S.terrain[i] < 2 or (d.get("float", false) and S.terrain[i] == U.Ter.WATER)) and not S.bld[i] and not S.ice[i] and S.ore[i] == 0 and S.explored[i] == 1
			_tile_poly(x, y, Color(0.3, 1, 0.3, 0.3) if good else Color(1, 0.78, 0.3, 0.35) if tile_ok else Color(1, 0.24, 0.24, 0.4))
	var it := Item.new()
	it.pos = U.to_screen((ghost_tile.x + d.w / 2) * T, (ghost_tile.y + d.h / 2) * T).round()
	if good and d.get("float", false) and S.terrain[ghost_tile.y * S.W + ghost_tile.x] == U.Ter.WATER: _pontoon(_over, ghost_tile, Vector2i(d.w, d.h), 0.6)
	_model_parts(it, Sprites.skin(ghost, 0), DB.team_id(0), 5, 0, 1, 0, -PI / 4, Vector2.ZERO, 0, 0.6)
	for q in it.parts: _blit(_over, q[0], q[2], q[3], DB.tint(0))

## Suvdagi bino ostidagi ponton: taxta sahn, temir bochkalar va suvdagi soyasi
func _pontoon(n: Node2D, at: Vector2i, size: Vector2i, al := 1.0) -> void:
	var a := Vector2(at) * T - Vector2(3, 3)
	var b := Vector2(at + size) * T + Vector2(3, 3)
	var p: Array[Vector2] = [U.to_screen(a.x, a.y), U.to_screen(b.x, a.y), U.to_screen(b.x, b.y), U.to_screen(a.x, b.y)]
	var dn := Vector2(0, 6)
	n.draw_colored_polygon(PackedVector2Array([p[3] + dn, p[2] + dn, p[1] + dn, p[1] + dn * 1.7, p[2] + dn * 1.9, p[3] + dn * 1.7]), Color(0.03, 0.08, 0.13, 0.5 * al))
	n.draw_colored_polygon(PackedVector2Array([p[3], p[2], p[2] + dn, p[3] + dn]), Color(Color(look.wood[2]), al))
	n.draw_colored_polygon(PackedVector2Array([p[1], p[2], p[2] + dn, p[1] + dn]), Color(Color(look.wood[2]).lightened(0.12), al))
	n.draw_colored_polygon(PackedVector2Array(p), Color(Color(look.wood[0]), al))
	for k in size.x * 2 + 1:
		var f := (k + 0.5) / (size.x * 2 + 1)
		n.draw_line(p[3].lerp(p[2], f) + Vector2(0, 1), p[3].lerp(p[2], f) + dn, Color(Color8(24, 23, 21), al), 2.0)
	for k in size.y * 2 + 1:
		var f := (k + 0.5) / (size.y * 2 + 1)
		n.draw_line(p[1].lerp(p[2], f) + Vector2(0, 1), p[1].lerp(p[2], f) + dn, Color(Color8(34, 33, 30), al), 2.0)
	n.draw_polyline(PackedVector2Array([p[0], p[1], p[2], p[3], p[0]]), Color(Color(look.ink), al), 1.0)

## Ostida yer yo'q (suv yoki jar, ko'priksiz): chuqur va kuyik iz chizilmaydi
func _over_void(x: float, y: float) -> bool:
	var i := S.tile_of(x, y)
	return S.terrain[i] in [U.Ter.WATER, U.Ter.EDGE, U.Ter.CHASM] and not S.brg[i]

## Buzilgan ko'prik qoldig'i: `_bridge` uchun ko'rinishdagi obyekt (raqami manfiy, `S.entities` da yo'q)
var _wrecks := {}
func _wreck(r: Dictionary) -> Ent:
	var id := -1 - int(r.tiles[0])
	if not _wrecks.has(id):
		var a := Vector2i(S.W, S.H)
		var b := Vector2i.ZERO
		for t: int in r.tiles:
			a = a.min(Vector2i(t % S.W, t / S.W))
			b = b.max(Vector2i(t % S.W, t / S.W))
		var e := Ent.new()
		e.id = id
		e.kind = "debris"
		e.tx = a.x; e.ty = a.y
		e.w = b.x - a.x + 1; e.h = b.y - a.y + 1
		e.def = DB.buildings.bridge
		_wrecks[id] = e
	return _wrecks[id]

## Bino atrofidagi bosilgan yer: poydevor maysaga yopishtirilgandek ko'rinmasin
var _ore_got := {}   # katak -> [rasm, joyi, kattaligi]
func _yard_add(e: Ent, state: int) -> void:
	_yard.append(e.id * 2 + state)
	_yard_e.append(e)

func _apron(n: Node2D, e: Ent) -> void:
	var rim := func(g: float, rough: float, salt: int) -> PackedVector2Array:   # notekis chet: har 10 pikselda bir nuqta
		var pts := PackedVector2Array()
		var a := Vector2(e.tx, e.ty) * T - Vector2(g, g)
		var b := Vector2(e.tx + e.w, e.ty + e.h) * T + Vector2(g, g)
		var c := [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]
		for side in 4:
			var from: Vector2 = c[side]
			var to: Vector2 = c[(side + 1) % 4]
			var out := (to - from).normalized().orthogonal()
			var cnt := int(from.distance_to(to) / 10)
			for k in cnt:
				var q := from.lerp(to, (k + 0.5) / cnt) + out * (U.hash2(e.tx * 7 + k, e.ty * 5 + side, salt) - 0.3) * rough
				pts.append(U.to_screen(q.x, q.y))
		return pts
	n.draw_colored_polygon(rim.call(8.0, 9.0, 401), look.dirt)
	n.draw_colored_polygon(rim.call(5.0, 5.0, 402), look.dirt)
	n.draw_colored_polygon(rim.call(2.5, 0.0, 403), Color(0, 0, 0, 0.16))   # poydevor tagidagi soya
	# chetga sochilgan shag'al (yorug' usti, to'q tagi) va orasidan chiqqan o't
	var lit := PackedVector2Array()
	var low := PackedVector2Array()
	var weed := PackedVector2Array()
	var around := (e.w + e.h) * 2 * T
	for k in int(around / 9):
		var h := U.hash2(e.tx * 11 + k, e.ty * 3, 404)
		var at := fposmod(k * 9.0 + h * 9, around)
		var far := 3.0 + U.hash2(e.tx + k, e.ty * 13, 405) * 9
		var q := Vector2(e.tx, e.ty) * T
		var w := e.w * T
		var d := e.h * T
		if at < w: q += Vector2(at, -far)
		elif at < w + d: q += Vector2(w + far, at - w)
		elif at < w * 2 + d: q += Vector2(at - w - d, d + far)
		else: q += Vector2(-far, at - w * 2 - d)
		var v := U.to_screen(q.x, q.y).round()
		if h < 0.3: weed.append_array([v, v + Vector2(0, -3), v + Vector2(2, 0), v + Vector2(3, -2)])
		else:
			var wide := 2.0 if h < 0.75 else 3.0
			lit.append_array([v, v + Vector2(wide, 0)])
			low.append_array([v + Vector2(0, 1), v + Vector2(wide + 1, 1)])
	if not low.is_empty(): n.draw_multiline(low, Color(0, 0, 0, 0.38), 1)
	if not lit.is_empty(): n.draw_multiline(lit, Color(look.rock[2]).lightened(0.1), 1)
	if not weed.is_empty(): n.draw_multiline(weed, Color(look.grass[2]).lightened(0.12), 1)

## Shaharcha tomorqasi: egatlar, ko'katlar va past to'siq (faqat ko'rinish, ustidan yuriladi)
func _garden(n: Node2D, q: Array) -> void:
	var a := Vector2(q[1], q[2]) * T + Vector2(7, 7)
	var b := Vector2(q[1] + q[3], q[2] + q[4]) * T - Vector2(7, 7)
	var at := func(x: float, y: float) -> Vector2: return U.to_screen(x, y).round()
	var soil := Color(look.sand[0]).darkened(0.2).lerp(Color("6b4a2c"), 0.4)
	n.draw_colored_polygon(PackedVector2Array([at.call(a.x, a.y), at.call(b.x, a.y), at.call(b.x, b.y), at.call(a.x, b.y)]), soil)
	var dark := PackedVector2Array()
	var lit := PackedVector2Array()
	var leaf := PackedVector2Array()
	var tips := PackedVector2Array()
	var y := a.y + 4
	while y < b.y - 2:   # egatlar
		dark.append_array([at.call(a.x + 3, y), at.call(b.x - 3, y)])
		lit.append_array([at.call(a.x + 3, y + 3), at.call(b.x - 3, y + 3)])
		var x := a.x + 6
		while x < b.x - 5:
			var h := U.hash2(int(x), int(y), 611)
			if h > 0.2:
				var v: Vector2 = at.call(x, y + 3)
				leaf.append_array([v + Vector2(-2, 0), v + Vector2(3, 0), v + Vector2(-2, -1), v + Vector2(3, -1), v + Vector2(-1, -2), v + Vector2(2, -2)])
				if h > 0.45: tips.append_array([v + Vector2(-1, -2), v + Vector2(1, -2)])
			x += 8
		y += 9
	n.draw_multiline(dark, soil.darkened(0.3), 1)
	n.draw_multiline(lit, soil.lightened(0.14), 1)
	if not leaf.is_empty(): n.draw_multiline(leaf, Color(look.forest[1]), 1)
	if not tips.is_empty(): n.draw_multiline(tips, Color(look.lip), 1)
	var wood := Color("6b4a2c").lerp(Color(look.ink), 0.15)
	for side in [[a, Vector2(b.x, a.y)], [a, Vector2(a.x, b.y)], [Vector2(b.x, a.y), b], [Vector2(a.x, b.y), b]]:
		var cnt := int((side[0] as Vector2).distance_to(side[1]) / 12)
		for k in cnt + 1:
			var w: Vector2 = side[0].lerp(side[1], float(k) / cnt)
			var v: Vector2 = at.call(w.x, w.y)
			n.draw_rect(Rect2(v + Vector2(-1, -5), Vector2(2, 6)), wood)
			n.draw_rect(Rect2(v + Vector2(-1, -5), Vector2(2, 1)), wood.lightened(0.3))
		var from: Vector2 = at.call(side[0].x, side[0].y)
		var to: Vector2 = at.call(side[1].x, side[1].y)
		n.draw_line(from - Vector2(0, 3), to - Vector2(0, 3), wood.lightened(0.12), 1)

## Har obyektning yeri alohida tugunda bir marta chiziladi: kamera siljib yangisi ko'ringanda qolganlari qayta chizilmaydi
var _yard_nodes := {}   # id * 2 + holat -> tugun
func _lay_yard() -> void:
	var on := {}
	for i in _yard.size():
		var k := _yard[i]
		on[k] = true
		if _yard_nodes.has(k):
			_yard_nodes[k].visible = true
			continue
		var n := Node2D.new()
		var e := _yard_e[i]
		n.draw.connect(func() -> void:
			if e.kind == "bridge" or e.kind == "debris": _bridge(n, e)
			elif e.afloat: _pontoon(n, Vector2i(e.tx, e.ty), Vector2i(e.w, e.h))
			elif not e.def.get("naval", false): _apron(n, e))
		_bridges.add_child(n)
		if e.kind != "bridge" and e.kind != "debris": _bridges.move_child(n, 0)   # ko'prik binolar yeridan keyin chiziladi
		_yard_nodes[k] = n
	for k: int in _yard_nodes.keys():
		if on.has(k): continue
		if _yard_nodes.size() > 300:
			_yard_nodes[k].queue_free()
			_yard_nodes.erase(k)
		else: _yard_nodes[k].visible = false

var _gardens: Node2D   # bino yeridan pastda
func _lay_gardens() -> void:
	if _gardens: _gardens.free()
	_gardens = Node2D.new()
	_bridges.get_parent().add_child(_gardens)
	_bridges.get_parent().move_child(_gardens, _bridges.get_index())
	for q: Array in S.sites:
		if q[0] != "bed": continue
		var n := Node2D.new()
		n.draw.connect(_garden.bind(n, q))
		_gardens.add_child(n)

func _clear_yard() -> void:
	_wrecks.clear()
	for n: Node2D in _yard_nodes.values(): n.queue_free()
	_yard_nodes.clear()

## Yog'och ko'prik: ikki uchida tosh tayanch, alohida taxtalar, pastida to'sin va ustunlar, yonlarida panjara.
## u — ko'prik bo'ylab, v — ko'ndalang (piksel), z — balandlik; v ning katta tomoni tomoshabinga yaqin
## Ko'prik uslubi (faqat ko'rinish): cho'lda Qarshi ko'prigidek g'isht arka, qishda g'o'la ustunli, orollarda arqonli taxta,
## qolgan joyda tosh arka, harbiy po'lat ferma yoki taxta: joyiga qarab, har safar bir xil. Uslublar docs/kopriklar.md da
func span_style(e: Ent) -> String:
	if S.coral(): return "wood"
	if S.theme == "chol": return "brick"
	if S.theme == "qish": return "log"
	var h := U.hash2(e.tx, e.ty, 351)
	return "stone" if h < 0.45 else "steel" if h < 0.75 else "wood"

## [asosiy, och, to'q] — arka toshi yoki g'ishti
func _brickwork(style: String) -> Array:
	var c := Color("a8683e") if style == "brick" else Color(look.left).lerp(Color(look.rock[2]), 0.45)
	c = c.lerp(Color(look.left), 0.12)
	return [c, c.lightened(0.26), c.darkened(0.36)]

## Tosh yoki g'isht arkali ko'prik: past keng arkalar, tirgaklar (g'ishtniki dumaloq, tagi tosh), tuproq yo'l va past devor
func _masonry(n: Pen, e: Ent, L: int, B: int, at: Callable, quad: Callable, face: Callable, style: String, hurt: bool) -> void:
	var ink := Color(look.ink)
	var m := _brickwork(style)
	var base: Color = Color(look.left).lerp(Color(look.rock[2]), 0.6) if style == "brick" else m[0]
	const LOW := -21.0
	quad.call(-8.0, L + 8.0, B - 4.0, B + 12.0, LOW, Color(ink, 0.35))
	quad.call(-14.0, L + 14.0, 0.0, B, 0.0, ink)
	face.call(-14.0, L + 14.0, B, LOW, 7.0, m[0])
	_courses(n, func(u: float, z: float) -> Vector2: return at.call(u, B, z), -14.0, L + 14.0, LOW, 1.0, style, m, e.tx * 9 + e.ty)
	# peshtoq: devor tagidagi bo'rtiq qator va uning soyasi
	face.call(-14.0, L + 14.0, B + 1, 0.5, 3.0, (m[1] as Color).darkened(0.1))
	n.draw_line(at.call(-14, B + 1, 0), at.call(L + 14, B + 1, 0), Color(ink, 0.75), 1.0)
	for k in int((L + 28) / 4.0): if style == "brick" or k % 2: n.dot(at.call(-13 + k * 4.0, B + 1, 1.5), m[2])   # tishchalar
	for k in int((L + 28) / 9.0):   # suv oqqan izlar
		var h := U.hash2(k + e.tx * 3, e.ty, 401)
		if h > 0.6: n.draw_line(at.call(-12 + k * 9.0, B + 0.5, -1), at.call(-12 + k * 9.0, B + 0.5, -3 - h * 9), Color(m[2], 0.4), 1.0)
	# arkalar
	var under := S.terrain[(e.ty + e.h / 2) * S.W + e.tx + e.w / 2]
	var void_ := Color(look.chasm).darkened(0.35) if under == U.Ter.CHASM else Color(look.water[0]).darkened(0.45)
	var cnt := maxi(1, roundi(L / 56.0))
	var bay := float(L) / cnt
	for k in cnt:
		var c := bay * (k + 0.5)
		var half := bay * 0.5 - 8
		var rim := PackedVector2Array()
		var hole := PackedVector2Array()
		for q in 11:
			var a := PI * q / 10.0
			rim.append(at.call(c - cos(a) * (half + 3), B, LOW + sin(a) * 18.5))
			hole.append(at.call(c - cos(a) * half, B, LOW + sin(a) * 15.5))
		n.draw_colored_polygon(rim, m[1])
		n.draw_colored_polygon(hole, void_)
		var wedges := 21 if style == "brick" else 13   # ponasimon toshlar: tusi har xil, usti yorug', o'rtasida qulf tosh
		for q in wedges:
			var a0 := PI * q / wedges
			var a1 := PI * (q + 1) / wedges
			var key := style == "stone" and q == wedges / 2
			var over := 2.5 if key else 0.0
			var tone := (m[0] as Color).lerp(m[1], 0.25 + 0.75 * U.hash2(q + k * 31, e.tx + e.ty, 402))
			if key: tone = (m[1] as Color).lightened(0.12)
			var w: Array[Vector2] = [at.call(c - cos(a0) * half, B, LOW + sin(a0) * 15.5), at.call(c - cos(a1) * half, B, LOW + sin(a1) * 15.5), at.call(c - cos(a1) * (half + 3 + over), B, LOW + sin(a1) * (18.5 + over)), at.call(c - cos(a0) * (half + 3 + over), B, LOW + sin(a0) * (18.5 + over))]
			n.draw_colored_polygon(PackedVector2Array(w), tone)
			n.draw_line(w[0], w[3], m[2], 1.0)
			n.draw_line(w[2], w[3], Color(m[2], 0.6), 1.0)
		for q in 5: n.draw_line(hole[q] + Vector2(2, 0), hole[q + 1] + Vector2(2, 1), (m[2] as Color).darkened(0.1 + q * 0.06), 3.0)   # arka ichining yorug' yuzi
		n.draw_polyline(hole.slice(0, 11), ink, 1.0)
	# tirgaklar
	for k in range(0, cnt + 1):
		var c := clampf(bay * k, 1.0, L - 1.0)
		if style == "brick":
			for q in 6:   # yarim silindr
				var a0 := PI * q / 6.0
				var a1 := PI * (q + 1) / 6.0
				for z: Array in [[LOW - 2, -12.0, base], [-12.0, -3.0, m[0]]]:
					var t: Color = (z[2] as Color).lightened(0.22 - q * 0.09) if q < 3 else (z[2] as Color).darkened((q - 2) * 0.11)
					n.draw_colored_polygon(PackedVector2Array([at.call(c - cos(a0) * 8, B + sin(a0) * 7, z[1]), at.call(c - cos(a1) * 8, B + sin(a1) * 7, z[1]), at.call(c - cos(a1) * 8, B + sin(a1) * 7, z[0]), at.call(c - cos(a0) * 8, B + sin(a0) * 7, z[0])]), t)
			var cap := PackedVector2Array()
			for q in 7: cap.append(at.call(c - cos(PI * q / 6.0) * 8, B + sin(PI * q / 6.0) * 7, -3))
			n.draw_colored_polygon(cap, m[1])
			n.draw_polyline(cap, m[2], 1.0)
			var bend := func(u: float, z: float) -> Vector2: return at.call(c - cos(u) * 8.2, B + sin(u) * 7.2, z)
			for z: Array in [[LOW - 2, -12.0, 3.4, 5, base, 0.8], [-12.0, -3.0, 2.0, 8, m[0], 0.55]]:   # tagi yirik tosh, usti mayda g'isht
				var row := 0
				var y: float = z[0]
				while y < z[1] - 0.5:
					for q in int(z[3]):
						var h := U.hash2(q + k * 17 + row * 5, e.tx + e.ty * 3, 403)
						var a0: float = PI * (q + 0.5 * (row % 2)) / z[3]
						var a1: float = minf(PI, a0 + PI / z[3])
						var side := 0.2 - 0.4 * a0 / PI
						var t: Color = (z[4] as Color).lerp(z[4].lightened(0.3) if h > 0.5 else z[4].darkened(0.3), absf(h - 0.5))
						t = t.lightened(side) if side > 0 else t.darkened(-side * 1.4)
						n.draw_colored_polygon(PackedVector2Array([bend.call(a0, y + z[2] - 0.6), bend.call(a1, y + z[2] - 0.6), bend.call(a1, y), bend.call(a0, y)]), t)
						n.draw_line(bend.call(a0, y + z[2] - 0.6), bend.call(a1, y + z[2] - 0.6), t.lightened(0.14), 1.0)
						n.draw_line(bend.call(a0, y), bend.call(a0, y + z[2]), Color(m[2], z[5]), 1.0)
					y += z[2]
					row += 1
			var collar := PackedVector2Array()
			for q in 9: collar.append(bend.call(PI * q / 8.0, -12.0))
			n.draw_polyline(collar, Color(m[2], 0.9), 1.0)
			for q: float in [-8.0, 8.0]: n.draw_line(at.call(c + q, B, -3), at.call(c + q, B, LOW - 2), ink, 1.0)
		else:   # suv kesar: uchburchak
			var tip := Vector2(c, B + 9)
			for q: Array in [[c - 7, m[1], 0.1], [c + 7, m[2], 0.0]]:
				n.draw_colored_polygon(PackedVector2Array([at.call(q[0], B, -4), at.call(tip.x, tip.y, -7), at.call(tip.x, tip.y, LOW - 2), at.call(q[0], B, LOW - 2)]), (m[0] as Color).lerp(q[1], 0.5))
			n.draw_colored_polygon(PackedVector2Array([at.call(c - 7, B, -4), at.call(tip.x, tip.y, -7), at.call(c + 7, B, -4)]), m[1])
			for side in 2:
				var tone: Array = m if side == 0 else [(m[0] as Color).darkened(0.18), m[0], (m[2] as Color).darkened(0.15)]
				var from := Vector2(c - 7, B) if side == 0 else tip
				var to := tip if side == 0 else Vector2(c + 7, B)
				_courses(n, func(u: float, z: float) -> Vector2: return at.call(lerpf(from.x, to.x, u / 12.0), lerpf(from.y, to.y, u / 12.0), z), 0.0, 12.0, LOW - 2, -7.0, style, tone, k * 7 + side + e.tx)
			n.draw_polyline(PackedVector2Array([at.call(c - 7, B, LOW - 2), at.call(c - 7, B, -4), at.call(tip.x, tip.y, -7), at.call(c + 7, B, -4), at.call(c + 7, B, LOW - 2)]), ink, 1.0)
			n.draw_line(at.call(tip.x, tip.y, -7), at.call(tip.x, tip.y, LOW - 2), m[1], 1.0)
			if drip_(): for q in 7:   # mox: tirgakning ikki yuzida
				var h := U.hash2(q, k + e.tx, 367)
				var g := absf(h * 2 - 1)
				n.draw_rect(Rect2((at.call(c - 6 + h * 12, B + 9 * (1 - g), -7 - U.hash2(k, q + e.ty, 368) * 11) as Vector2).round(), Vector2(2, 1 + q % 2)), Color(look.grass[1]).darkened(0.1 + 0.08 * (q % 3)))
	# yo'l: bosilgan tuproq, g'ildirak izi, chetida tosh
	var soil := Color(look.sand[0]).lerp(Color("8a6844"), 0.35)
	quad.call(-14.0, L + 14.0, 5.0, B - 5.0, 0.0, soil)
	for v: float in [B * 0.34, B * 0.66]: quad.call(-14.0, L + 14.0, v - 4, v + 4, 0.0, soil.darkened(0.13))
	var pal := _trim(m, look.wood.map(func(c: String) -> Color: return Color(c)))
	for v: float in [B * 0.34, B * 0.66]:   # g'ildirak izi: ikki qirrasi va ko'ndalang tish izlari
		for k in int((L + 28) / 3.0):
			var u := -14 + k * 3.0
			var h := U.hash2(k + int(v), e.tx * 3 + e.ty, 404)
			if h > 0.25: n.draw_line(at.call(u, v - 3 + h), at.call(u, v + 2 + h), soil.darkened(0.2 + 0.1 * h), 1.0)
			if h < 0.6: n.draw_line(at.call(u, v - 4.5), at.call(u + 3, v - 4.5), soil.lightened(0.12), 1.0)
	for k in int(L * B / 14.0):
		var u := -13 + U.hash2(k + e.tx * 11, e.ty, 353) * (L + 26)
		var v := 6 + U.hash2(k, e.tx + e.ty * 7, 354) * (B - 12)
		var h := U.hash2(k, e.tx, 355)
		var q: Vector2 = at.call(u, v)
		if h > 0.9:   # tosh: usti yorug', tagida soya
			n.dot(q + Vector2(0, 1), soil.darkened(0.45), 3)
			n.dot(q, (m[1] as Color).lerp(soil, 0.3), 3)
			n.dot(q - Vector2(0, 1), (m[1] as Color).lightened(0.15), 2)
		else: n.dot(q, soil.lightened(0.05 + h * 0.2) if h > 0.45 else soil.darkened(0.1 + h * 0.5), 2 if h > 0.7 else 1)
	for v: float in [5.5, B - 6.0]:   # chetida to'plangan tuproq va o't
		for k in int((L + 28) / 4.0):
			var h := U.hash2(k + int(v) * 3, e.tx + e.ty, 405)
			var q: Vector2 = at.call(-13 + k * 4.0, v + (h - 0.5) * 2)
			n.dot(q, soil.darkened(0.3), 3)
			if h > 0.62 and S.theme != "chol":
				var g := Color(look.grass[1]).darkened(0.15 * (k % 2))
				n.dot(q - Vector2(0, 1), g, 1, 2)
				n.dot(q + Vector2(1, -2), g.lightened(0.18), 1, 2)
	_deck_shade(n, at, -10.0, L + 10.0, 5.0, B - 5.0, 7.0)
	if hurt:
		for k in 3:
			var c := Vector2(L * (0.2 + 0.3 * k), B * (0.3 + 0.4 * U.hash2(k, e.tx, 356)))
			var pts := PackedVector2Array()
			for q in 7: pts.append(at.call(c.x + cos(TAU * q / 7) * (5 + 5 * U.hash2(q, k, 357)), c.y + sin(TAU * q / 7) * (4 + 5 * U.hash2(k, q, 358))))
			n.draw_colored_polygon(pts, ink)
			n.draw_polyline(pts, m[2], 1.0)
	# past devor: orqadagisi ichki yuzi bilan, oldingisi yuqorida chizilgan yuzning davomi
	for v: float in [0.0, B - 5.0]:
		var u := -14.0
		var k := 0
		while u < L + 13:
			var w := minf(14.0, L + 14 - u)
			if not (hurt and U.hash2(k + e.tx, e.ty + int(v), 359) > 0.72):
				var h := U.hash2(k + e.tx * 3, e.ty + int(v), 360)
				if v == 0.0:
					face.call(u, u + w, 5.0, 0.0, 7.0, (m[2] as Color).lerp(m[0], 0.35))
					_courses(n, func(a: float, z: float) -> Vector2: return at.call(a, 5.0, z), u, u + w, 0.0, 6.5, style, [(m[2] as Color).lerp(m[0], 0.4), (m[2] as Color).lerp(m[0], 0.75), (m[2] as Color).darkened(0.2)], k + e.tx * 5)
				quad.call(u, u + w, v, v + 5, 7.0, (m[1] as Color).darkened(0.12 * h))
				n.draw_line(at.call(u, v, 7), at.call(u, v + 5, 7), m[2], 1.0)
				n.draw_line(at.call(u + 1, v + 0.8, 7), at.call(u + w - 1, v + 0.8, 7), (m[1] as Color).lightened(0.16), 1.0)
				n.draw_line(at.call(u + 1, v + 4.6, 7), at.call(u + w - 1, v + 4.6, 7), Color(m[2], 0.55), 1.0)
				if style == "brick": for q in 3: n.draw_line(at.call(u + w * (q + 1) / 4.0, v + 1, 7), at.call(u + w * (q + 1) / 4.0, v + 4, 7), Color(m[2], 0.35), 1.0)
				if h > 0.7: n.draw_polyline(PackedVector2Array([at.call(u + w * 0.3, v, 7), at.call(u + w * 0.45, v + 2, 7), at.call(u + w * 0.4, v + 5, 7)]), Color(m[2], 0.8), 1.0)
				for q in 4: n.dot(at.call(u + 1 + U.hash2(q + k * 5, e.tx, 406) * (w - 2), v + 1 + U.hash2(q, k + e.ty, 407) * 3, 7), (m[2] if q % 2 else m[1]) as Color)
				if drip_() and h < 0.35:
					for q in 5: n.dot(at.call(u + 2 + q * 1.6, v + 1 + U.hash2(q, k, 408) * 3, 7), Color(look.grass[1]).darkened(0.12 * (q % 3)), 2)
			else: quad.call(u, u + w, v, v + 5, 1.0, m[2])
			u += w
			k += 1
	n.draw_line(at.call(-14, B, 7), at.call(L + 14, B, 7), (m[1] as Color).lightened(0.2), 1.0)
	n.draw_line(at.call(-14, 0, 7), at.call(L + 14, 0, 7), Color(ink, 0.7), 1.0)
	var feet := []
	for k in cnt + 1: feet.append(clampf(bay * k, 1.0, L - 1.0))
	if style == "brick":   # koshin: feruza va oq naqsh, tirgak ustida ravoqcha
		face.call(-14.0, L + 14.0, B + 1.2, 0.0, 5.5, Color("1f4f7a"))
		for k in int((L + 28) / 6.0):
			var u := -14 + k * 6.0
			if hurt and U.hash2(k, e.tx + e.ty, 484) > 0.6:
				face.call(u, u + 6, B + 1.2, 0.0, 5.5, m[2] if k % 2 else m[0])
				continue
			n.draw_colored_polygon(PackedVector2Array([at.call(u, B + 1.2, 2.8), at.call(u + 3, B + 1.2, 5.3), at.call(u + 6, B + 1.2, 2.8), at.call(u + 3, B + 1.2, 0.3)]), Color("37b3b0"))
			n.dot(at.call(u + 3, B + 1.2, 3.4), Color("f3ead0"), 2, 2)
			n.dot(at.call(u, B + 1.2, 4.6), Color("e0b04a"))
			n.dot(at.call(u, B + 1.2, 1.2), Color("7fdcd2"))
		for z: float in [0.0, 6.0]: n.draw_line(at.call(-14, B + 1.2, z), at.call(L + 14, B + 1.2, z), Color("f0dcae") if z > 1 else ink, 1.0)
	else:
		for k in int(L / 26.0) + 1:   # suv tarnovi va tomchilari
			var o: Vector2 = at.call(8 + k * 26.0, B + 2, -2)
			if feet.any(func(f: float) -> bool: return absf(f - 8 - k * 26.0) < 12): continue
			n.draw_rect(Rect2(o.round() - Vector2(2, 1), Vector2(5, 4)), ink)
			n.draw_rect(Rect2(o.round() - Vector2(1, 1), Vector2(3, 2)), m[1])
			for q in 3: n.dot(o + Vector2(0, 5 + q * 4), Color("bfe3ee", 0.8 - q * 0.2), 1, 2)
		if drip_(): for k in 5:   # devordan osilib o'sgan o't, gullari bilan
			var h := U.hash2(k, e.tx * 5 + e.ty, 485)
			var u := -10 + (k + h * 0.7) * (L + 16) / 5.0
			var o: Vector2 = at.call(u, B + 1, 7)
			for q in int(6 + h * 11):
				var side := roundi(sin(q * 0.9 + h * 6) * 1.6)
				n.dot(o + Vector2(side, q * 1.6), pal.g if q % 2 else pal.G, 3 if q < 5 else 2, 2)
				if q % 4 == 2: n.dot(o + Vector2(side + (2 if q % 8 == 2 else -2), q * 1.6), Color("f4e7ff") if h > 0.5 else Color("ffd65c"), 2, 2)
	_mirror(n, e, L, B, at, LOW - 1, m[0], feet)
	_banks(n, e, L, B, at, LOW, pal, 2.2)
	for v: float in [0.0, B - 5.0]: for u: float in [-18.0, L + 10.0]:
		_pillar(n, at, quad, face, u, v - 1.5, m)
		if style == "brick": n.art(at.call(u + 4, v + 2.5, 13), CUPOLA, pal.merged({T = Color("7fe0d4"), t = Color("2fa6a4"), d = Color("1b6f7c"), b = Color("2a62a0")}, true))
	if style == "stone": for q in _lamp_spots(e): n.art(q + Vector2(0, 2), LAMP, pal.merged({g = Color("59616e"), d = Color("343a46")}, true))

# Ko'prik jihozlari (piksel rasmlar): i — kontur, qolgani `_trim` dagi ranglar
const LAMP := ["..ii..", ".iggi.", "igggdi", "iyYyoi", "iYWYyi", "iyYyoi", "igggdi", ".idgi.", "..gi.."]
const CUPOLA := ["....y....", "....i....", "...iTi...", "..iTttii.", ".iTTttdi.", ".iTttddi.", "iTTtttddi", "iTtttdddi", "iwbwbwbwi", "iiiiiiiii"]
const BAG := [".iiiiiii.", "iSSsssssi", "iSssssdsi", "issssdddi", ".iiiiiii."]
const BARREL := [".iiiiii.", "iAaaaaci", "iiiiiiii", "iAAaaaci", "iggggggi", "iAAaaaci", "iAaaaaci", "iggggggi", "iAaaacci", ".iiiiii."]
const SIGN := ["..iiiii..", ".iyyyyyi.", "iyyiyiyyi", "iyyiiiyyi", "iyyiyiyyi", ".iyyyyyi.", "..iiiii..", "...igi...", "...igi...", "...igi...", "...igi..."]
const ROCK_ := ["...iiii..", "..iLLmmi.", ".iLLmmmdi", "iLLmmmddi", "iLmmmdddi", ".iiiiiii."]
const REED := [".b...b...", ".b.g.b.g.", ".g.g.g.g.", "gg.gGg.Gg", ".g.GgG.g.", ".GgGgGgG.", "..GgGgG.."]
const RING := [".iiiii.", "iwwrwwi", "iwiiiwi", "iri.iri", "iwiiiwi", "iwwrwwi", ".iiiii."]

func _trim(m: Array, wood: Array) -> Dictionary:
	var g := Color(look.grass[1])
	return {i = Color(look.ink), g = g.darkened(0.12), G = g.lightened(0.18), b = Color("7a4e2c"), y = Color("f2b13c"), Y = Color("ffdc78"), W = Color("fffbe0"), o = Color("c97a2a"),
		d = (m[2] as Color).darkened(0.1), L = m[1], m = m[0], w = Color("eef0e6"), r = Color("c8442e"), a = wood[1], A = wood[0], c = wood[2], S = Color("d8c398"), s = Color("b89f70")}

## Ko'prik bo'ylab k-katakning old yoni suvmi
func _wet_at(e: Ent, k: float) -> bool:
	var x := e.tx + int(k) if e.w >= e.h else e.tx + e.w
	var y := e.ty + e.h if e.w >= e.h else e.ty + int(k)
	return x >= 0 and y >= 0 and x < S.W and y < S.H and S.terrain[y * S.W + x] == U.Ter.WATER

## Fonarlar joyi: to'rt burchakdagi ustun uchi
func _lamp_spots(e: Ent) -> Array[Vector2]:
	var along := e.w >= e.h
	var L := maxi(e.w, e.h) * T
	var B := mini(e.w, e.h) * T
	var st := span_style(e)
	if st == "brick" or st == "steel": return []
	var end := 14.0 if st == "stone" else 3.0 if st == "log" else 6.0
	var out: Array[Vector2] = []
	for v: float in ([2.5, B - 2.5] if st == "stone" else [0.0, B]): for u: float in [-end, L + end]:
		out.append((U.to_screen(e.tx * T + u, e.ty * T + v) if along else U.to_screen(e.tx * T + v, e.ty * T + u)) - Vector2(0, 17 if st == "stone" else 16))
	return out

## Quyoshdan tushgan soya: orqa devor yoki panjara (balandligi h) yo'l ustiga soladi
func _deck_shade(n: Pen, at: Callable, u0: float, u1: float, v: float, vmax: float, h: float, gaps := 0) -> void:
	var f := Sprites.fall(h)
	var axis: Vector2 = at.call(0.0, 1.0) - at.call(0.0, 0.0)
	var way: Vector2 = at.call(1.0, 0.0) - at.call(0.0, 0.0)
	var det := axis.x * way.y - axis.y * way.x
	var dv := clampf((f.x * way.y - f.y * way.x) / det, 0.0, vmax - v)      # soya siljishi yo'l o'qlarida
	var du := (axis.x * f.y - axis.y * f.x) / det
	var c := Color(look.ink, 0.3)
	if gaps == 0:
		n.draw_colored_polygon(PackedVector2Array([at.call(u0, v), at.call(u1, v), at.call(u1 + minf(0, du), v + dv), at.call(u0 + maxf(0, du), v + dv)]), c)
		return
	n.draw_line(at.call(u0 + maxf(0, du), v + dv), at.call(u1 + minf(0, du), v + dv), c, 2.0)
	for k in gaps + 1:
		var u := lerpf(u0, u1, float(k) / gaps)
		if u + du > u0 and u + du < u1: n.draw_line(at.call(u, v), at.call(u + du, v + dv), c, 2.0)

## Suvdagi aks (to'lqinda uzilgan chiziqlar) va tirgak tagidagi ko'pik; jarda yo'q
func _mirror(n: Pen, e: Ent, L: int, B: int, at: Callable, low: float, c: Color, feet: Array) -> void:
	if S.terrain[(e.ty + e.h / 2) * S.W + e.tx + e.w / 2] != U.Ter.WATER: return
	for r in 7:
		for k in int(L / 7.0):
			var h := U.hash2(k + r * 13, e.tx + e.ty * 3, 481)
			if h < 0.25 + r * 0.07: continue
			var u := 8 + k * 7.0 + h * 4
			if u > L - 12: continue
			n.draw_line(at.call(u, B, low - 3 - r * 2.6), at.call(minf(L - 6, u + 4 + h * 5), B, low - 3 - r * 2.6), Color(c if r % 2 else c.darkened(0.35), 0.42 - r * 0.05), 1.0)
	for f: float in feet:
		if f < 8 or f > L - 8: continue
		for q in 7:
			var h := U.hash2(q, int(f) + e.tx, 482)
			var o: Vector2 = at.call(f - 10 + q * 3.2, B + 5, low + sin(q * 1.4) * 2)
			n.dot(o, Color(0.93, 0.98, 1, 0.85 if h > 0.4 else 0.5), 2 + int(h * 3))

## Qirg'oqdagi tosh, qamish va uyumlar: ko'prik yerga qo'yilgandek emas, joyiga o'rnashgandek ko'rinsin
func _banks(n: Pen, e: Ent, L: int, B: int, at: Callable, low: float, pal: Dictionary, step := 5.0) -> void:
	for side in 2:
		for k in 4:
			var h := U.hash2(k + side * 7, e.tx * 3 + e.ty, 483)
			var u: float = -16 + k * step if side == 0 else L + 16 - k * step
			var o: Vector2 = at.call(u, B + 3 + h * 4, low + 1)
			if h > 0.5: n.art(o, ROCK_, pal)
			elif drip_(): n.art(o, REED, pal)
			else: n.dot(o, pal.d, 4, 2)

## Terim: har tosh yoki g'isht alohida — o'z tusi, yorug' usti, soya tagi, ora-orada ko'chgan joyi. p(u, z) — yuzadagi nuqta
func _courses(n: Pen, p: Callable, u0: float, u1: float, z0: float, z1: float, style: String, m: Array, sd: int) -> void:
	var step := 2.9 if style == "brick" else 4.6
	var rows := maxi(1, roundi((z1 - z0) / step))
	step = (z1 - z0) / rows
	for r in rows:
		var z := z0 + r * step
		var u := u0 - (3.0 if r % 2 else 0.0)
		var k := 0
		while u < u1 - 0.5:
			var h := U.hash2(k * 7 + sd, r * 13 + sd, 411)
			var g := U.hash2(k * 5 + sd, r * 3 + sd, 412)
			var w := 6.0 if style == "brick" else 5.5 + g * 7
			var a := maxf(u, u0)
			var b := minf(u + w, u1)
			u += w
			k += 1
			if b - a < 1: continue
			var c: Color = (m[0] as Color).lerp(m[1] if h > 0.5 else m[2], absf(h - 0.5) * 0.9)
			if g > 0.94: c = (m[2] as Color).darkened(0.15)                # ko'chgan g'isht o'rni
			n.draw_colored_polygon(PackedVector2Array([p.call(a, z + step), p.call(b, z + step), p.call(b, z), p.call(a, z)]), c)
			n.draw_line(p.call(a, z + step - 0.5), p.call(b, z + step - 0.5), c.lightened(0.16), 1.0)
			n.draw_line(p.call(a, z), p.call(b, z), Color(m[2], 0.6), 1.0)
			n.draw_line(p.call(a, z), p.call(a, z + step), Color(m[2], 0.75), 1.0)
			if style == "stone" and b - a > 5:
				n.dot(p.call(lerpf(a, b, 0.3 + 0.4 * g), z + step * 0.5), c.darkened(0.2), 2)
				if h > 0.8: n.dot(p.call(lerpf(a, b, 0.6), z + step * 0.6), c.lightened(0.2), 2)

## Vodiyda toshlarni mox bosadi (cho'l va qishda yo'q)
func drip_() -> bool:
	return S.theme != "chol" and S.theme != "qish"

## Ko'prik boshidagi tosh ustun
func _pillar(n: Pen, at: Callable, quad: Callable, face: Callable, u: float, v: float, m: Array) -> void:
	face.call(u, u + 8, v + 8, -4.0, 13.0, m[0])
	n.draw_colored_polygon(PackedVector2Array([at.call(u + 8, v, 13), at.call(u + 8, v + 8, 13), at.call(u + 8, v + 8, -4), at.call(u + 8, v, -4)]), m[2])
	var ink := Color(look.ink)
	var style := "brick" if S.theme == "chol" else "stone"
	var sd := int(u) * 3 + int(v)
	_courses(n, func(a: float, z: float) -> Vector2: return at.call(u + a, v + 8, z), 0.0, 8.0, -4.0, 12.5, style, m, sd)
	_courses(n, func(a: float, z: float) -> Vector2: return at.call(u + 8, v + 8 - a, z), 0.0, 8.0, -4.0, 12.5, style, [m[2], (m[2] as Color).lerp(m[0], 0.5), (m[2] as Color).darkened(0.3)], sd + 5)
	n.draw_line(at.call(u, v + 8, 13), at.call(u, v + 8, -4), ink, 1.0)
	n.draw_line(at.call(u + 8, v, 13), at.call(u + 8, v, -4), ink, 1.0)
	n.draw_line(at.call(u + 8, v + 8, 12), at.call(u + 8, v + 8, -4), m[1], 1.0)
	quad.call(u - 1, u + 9, v - 1, v + 9, 13.0, m[2])
	quad.call(u - 1, u + 9, v - 1, v + 9, 15.0, m[1])
	n.draw_polyline(PackedVector2Array([at.call(u - 1, v + 9, 15), at.call(u - 1, v - 1, 15), at.call(u + 9, v - 1, 15), at.call(u + 9, v + 9, 15), at.call(u - 1, v + 9, 15)]), Color(ink, 0.55), 1.0)
	# qalpoq: qiya yuzlar va uchidagi tosh shar
	var peak: Vector2 = at.call(u + 4, v + 4, 18)
	n.draw_colored_polygon(PackedVector2Array([at.call(u, v + 8, 15), at.call(u + 8, v + 8, 15), peak]), (m[1] as Color).lightened(0.1))
	n.draw_colored_polygon(PackedVector2Array([at.call(u + 8, v + 8, 15), at.call(u + 8, v, 15), peak]), (m[0] as Color).darkened(0.1))
	n.draw_line(at.call(u + 8, v + 8, 15), peak, (m[1] as Color).lightened(0.3), 1.0)
	n.dot(peak + Vector2(-2, -4), ink, 5, 5)
	n.dot(peak + Vector2(-1, -4), m[0], 3, 4)
	n.dot(peak + Vector2(-1, -4), (m[1] as Color).lightened(0.25), 2, 1)
	n.dot(peak + Vector2(1, -2), m[2], 1, 2)

const STEEL: Array[Color] = [Color("66705f"), Color("a3ad92"), Color("363d38")]

## Harbiy yig'ma ko'prik: ikki yonda po'lat fermalar (ramka va kesishgan tirgaklar), tagida ko'ndalang to'sinlar, usti taxta
func _bailey(n: Pen, e: Ent, L: int, B: int, at: Callable, quad: Callable, face: Callable, wood: Array, ink: Color, hurt: bool) -> void:
	quad.call(4.0, L - 4.0, 8.0, B + 2.0, -15.0, Color(ink, 0.35))
	var con := Color(look.left).lerp(Color("8d9088"), 0.5)
	var piers := maxi(1, int(L / 64))
	for k in range(1, piers + 1):   # beton tirgak
		var u := L * k / float(piers + 1)
		face.call(u - 6, u + 6, B - 2, -21, -4, con)
		n.draw_colored_polygon(PackedVector2Array([at.call(u + 6, 4, -4), at.call(u + 6, B - 2, -4), at.call(u + 6, B - 2, -21), at.call(u + 6, 4, -21)]), con.darkened(0.35))
		for z: float in [-9.0, -13.0, -17.0]:   # qolip choklari va teshiklari
			n.draw_line(at.call(u - 6, B - 2, z), at.call(u + 6, B - 2, z), con.darkened(0.2), 1.0)
			n.draw_line(at.call(u - 6, B - 2, z - 1), at.call(u + 6, B - 2, z - 1), con.lightened(0.12), 1.0)
			n.draw_line(at.call(u + 6, B - 2, z), at.call(u + 6, 4, z), con.darkened(0.5), 1.0)
			for q: float in [-3.5, 3.5]: n.dot(at.call(u + q, B - 2, z + 2), con.darkened(0.45))
		for q in 5: n.draw_line(at.call(u - 5 + q * 2.4, B - 2, -5), at.call(u - 5 + q * 2.4, B - 2, -6 - U.hash2(q, k + e.tx, 421) * 9), Color(con.darkened(0.4), 0.35), 1.0)   # zang va suv izi
		n.draw_line(at.call(u - 6, B - 2, -4), at.call(u - 6, B - 2, -21), con.lightened(0.25), 1.0)
		quad.call(u - 7, u + 7, 2.0, B, -4.0, con.lightened(0.1))
	var stone := con.darkened(0.1)
	_abutments(n, e, L, B, at, quad, face, stone)
	face.call(-4.0, L + 4.0, B + 2, -6, 0, STEEL[2])
	for k in range(0, int(L / 16) + 1): n.draw_rect(Rect2((at.call(k * 16.0, B + 2, -3) as Vector2).round() - Vector2(1, 2), Vector2(3, 4)), STEEL[0])   # to'sin uchlari
	n.draw_line(at.call(-4, B + 2, -0.5), at.call(L + 4, B + 2, -0.5), STEEL[1], 1.0)
	n.draw_line(at.call(-4, B + 2, -5.5), at.call(L + 4, B + 2, -5.5), STEEL[0], 1.0)
	for k in int((L + 8) / 4.0): n.dot(at.call(-3 + k * 4.0, B + 2, -2), STEEL[1] if k % 4 else STEEL[2])   # parchinlar
	for k in int(L / 32) + 1:   # ko'ndalang to'sinlar orasidagi tirgak
		n.draw_line(at.call(k * 32.0, B - 1, -5), at.call(minf(L, k * 32.0 + 16), B - 1, -10), STEEL[2], 2.0)
		n.draw_line(at.call(minf(L, k * 32.0 + 16), B - 1, -10), at.call(minf(L, k * 32.0 + 32), B - 1, -5), STEEL[2], 2.0)
	quad.call(-4.0, L + 4.0, 0.0, B, 0.0, ink)
	var cnt := int((L + 8) / 6)
	for k in cnt:
		var h := U.hash2(e.tx * 7 + k, e.ty, 361)
		if hurt and h > 0.82: continue
		var u := -4 + k * 6.0
		var c: Color = (wood[0] as Color).lerp(wood[1], 0.25 + h * 0.7).lerp(Color("8b8578"), 0.3)
		quad.call(u, u + 5.2, 7.0, B - 7.0, 0.0, c)
		n.draw_line(at.call(u, 7), at.call(u, B - 7), c.lightened(0.2), 1.0)
		n.draw_line(at.call(u + 5, 7), at.call(u + 5, B - 7), c.darkened(0.35), 1.0)
		for q in 5:   # tola, tirnalgan joy, dog'
			var g := U.hash2(k * 3 + q, e.ty + q * 7, 422)
			var v := 8 + g * (B - 24)
			n.draw_line(at.call(u + 1.5 + q % 3, v), at.call(u + 1.5 + q % 3, v + 4 + g * 7), c.darkened(0.1 + 0.12 * g) if q % 2 else c.lightened(0.09), 1.0)
		for q: float in [10.0, B - 11.0]: n.dot(at.call(u + 2.5, q), STEEL[1].lightened(0.2))
		if h > 0.88: quad.call(u, u + 5.2, 12 + h * 10, 24 + h * 12, 0.0, c.darkened(0.22))
	for v: float in [8.0, B - 8.0]:   # taxtani bosib turadigan po'lat chet
		n.draw_line(at.call(-4, v), at.call(L + 4, v), ink, 4.0)
		n.draw_line(at.call(-4, v, 1), at.call(L + 4, v, 1), STEEL[1], 2.0)
		for k in int((L + 8) / 8.0):
			n.dot(at.call(-2 + k * 8.0, v, 1), STEEL[2])
			if U.hash2(k, e.tx + int(v), 423) > 0.72: n.dot(at.call(k * 8.0, v, 1), Color("8a5230"), 2)   # zang
	for v: float in [B * 0.34, B * 0.66]: quad.call(-4.0, L + 4.0, v - 3, v + 3, 0.0, Color(ink, 0.13))
	_deck_shade(n, at, -4.0, L + 4.0, 3.0, B - 8.0, 13.0, maxi(2, int(L / 10)))
	for v: float in [2.0, B - 1.0]: _truss(n, at, v, -4.0, L + 4.0, e, hurt, ink)
	var pal := _trim([con, con.lightened(0.25), con.darkened(0.3)], wood)
	for k in int(L / 12.0) + 1:   # truba va osilgan kabel
		var a: Vector2 = at.call(k * 12.0 - 4, B + 3, -8)
		var b: Vector2 = at.call(minf(L + 4, k * 12.0 + 8), B + 3, -8)
		for q: Array in [[ink, 4.0], [Color("9a4a32"), 2.0]]: n.draw_line(a, b, q[0], q[1])
		n.draw_line(a - Vector2(0, 1), b - Vector2(0, 1), Color("cf7a58"), 1.0)
		n.draw_rect(Rect2(a.round() - Vector2(1, 2), Vector2(2, 5)), STEEL[1])
	if not hurt: for k in maxi(1, int(L / 20.0)):
		var seg := (L + 8.0) / maxi(1, int(L / 20.0))
		var was: Vector2 = at.call(-4 + k * seg, B, 11)
		for q in range(1, 7):
			var o: Vector2 = at.call(-4 + (k + q / 6.0) * seg, B, 11 - 6 * sin(PI * q / 6.0))
			n.draw_line(was, o, Color("20242a"), 1.0)
			was = o
	var feet := []
	for k in range(1, piers + 1): feet.append(L * k / float(piers + 1))
	_mirror(n, e, L, B, at, -22.0, STEEL[0], feet)
	_banks(n, e, L, B, at, -10.0, pal)
	for side in 2:   # qum qoplari: ikki uchida, uch qavat
		var u: float = -13.0 if side == 0 else L + 13.0
		for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2)]:
			n.art(at.call(u, B + 2 - q.x * 6 - q.y * 3, q.y * 4 - 2), BAG, pal.merged({d = Color("8f784e")}, true))
	n.art(at.call(L + 12, 3, 0), SIGN, pal.merged({g = STEEL[1]}, true))
	for v: float in [2.0, B - 1.0]: for u: float in [-6.0, L + 6.0]:   # chetidagi ogohlantiruvchi ustun
		var c: Vector2 = (at.call(u, v) as Vector2).round() - Vector2(3, 17)
		n.draw_rect(Rect2(c - Vector2.ONE, Vector2(8, 20)), ink)
		for q in 6: n.draw_rect(Rect2(c + Vector2(0, q * 3), Vector2(6, 3)), Color("d8a838") if q % 2 == 0 else Color("2c2a28"))
		n.draw_rect(Rect2(c, Vector2(1, 18)), Color(1, 1, 1, 0.3))
		n.draw_rect(Rect2(c + Vector2(5, 0), Vector2(1, 18)), Color(0, 0, 0, 0.25))
		n.draw_rect(Rect2(c + Vector2(-1, 17), Vector2(8, 3)), STEEL[2])        # tagidagi plita, boltlari
		for q: int in [0, 5]: n.dot(c + Vector2(q, 18), STEEL[1])
		n.draw_rect(Rect2(c + Vector2(1, -5), Vector2(4, 4)), ink)              # signal chirog'i
		n.draw_rect(Rect2(c + Vector2(2, -4), Vector2(2, 2)), Color("ff7a3c"))
		n.dot(c + Vector2(2, -4), Color("ffd9a0"))

func _truss(n: Pen, at: Callable, v: float, u0: float, u1: float, e: Ent, hurt: bool, ink: Color) -> void:
	const TOP := 13.0
	var m := maxi(2, roundi((u1 - u0) / 20.0))
	var seg := (u1 - u0) / m
	for pass_ in 2:   # avval qora chet, keyin po'lat
		for k in m:
			if hurt and U.hash2(k + e.tx, int(v) + e.ty, 362) > 0.75: continue
			var a := u0 + k * seg
			var b := a + seg
			var w := 4.0 if pass_ == 0 else 2.0
			for q: Array in [[a, 1.0, b, TOP], [a, TOP, b, 1.0]]: n.draw_line(at.call(q[0], v, q[1]), at.call(q[2], v, q[3]), ink if pass_ == 0 else STEEL[0], w - 1)
			n.draw_line(at.call(a, v, 0), at.call(a, v, TOP), ink if pass_ == 0 else STEEL[0], w)
			n.draw_line(at.call(b, v, 0), at.call(b, v, TOP), ink if pass_ == 0 else STEEL[0], w)
			n.draw_line(at.call(a, v, TOP), at.call(b, v, TOP), ink if pass_ == 0 else STEEL[1], w + 1)
			n.draw_line(at.call(a, v, 1), at.call(b, v, 1), ink if pass_ == 0 else STEEL[0], w + 1)
	for k in m + 1: n.draw_rect(Rect2((at.call(u0 + k * seg, v, TOP) as Vector2).round() - Vector2(1, 1), Vector2(3, 3)), STEEL[2])
	for k in m:
		if hurt and U.hash2(k + e.tx, int(v) + e.ty, 362) > 0.75: continue
		var a := u0 + k * seg
		var c: Vector2 = (at.call(a + seg * 0.5, v, 7) as Vector2).round()
		n.draw_rect(Rect2(c - Vector2(2, 2), Vector2(5, 4)), STEEL[2])          # o'rtadagi biriktiruvchi plita
		n.draw_rect(Rect2(c - Vector2(1, 2), Vector2(3, 1)), STEEL[1])
		n.dot(c, STEEL[1].lightened(0.25))
		n.draw_line(at.call(a + seg * 0.5, v, 1), at.call(a + seg * 0.5, v, TOP), Color(STEEL[2], 0.9), 1.0)
		for q in 5:   # belbog'dagi parchinlar va yaltiroq qirra
			n.dot(at.call(a + 2 + q * seg / 5.0, v, TOP), STEEL[2] if q % 2 else STEEL[1].lightened(0.3))
			n.dot(at.call(a + 2 + q * seg / 5.0, v, 1), STEEL[1])
		for z: float in [1.0, TOP]: n.draw_rect(Rect2((at.call(a, v, z) as Vector2).round() - Vector2(2, 1), Vector2(4, 3)), STEEL[0].lightened(0.12))
		n.dot(at.call(a, v, TOP), STEEL[2])
		if U.hash2(k * 3, e.tx + int(v), 424) > 0.55: n.draw_line(at.call(a, v, TOP - 2), at.call(a, v, TOP - 7), Color("8a5230"), 1.0)   # zang oqqan
	n.draw_line(at.call(u0, v, TOP + 1), at.call(u1, v, TOP + 1), Color(STEEL[1].lightened(0.25), 0.8 if not hurt else 0.0), 1.0)

## G'ola ustunli ko'prik: kesishgan tirgakli yog'och ramkalar, dumaloq g'o'lalar qatori, og'ir panjara; qishda ustida qor
func _trestle(n: Pen, e: Ent, L: int, B: int, at: Callable, quad: Callable, face: Callable, wood: Array, ink: Color, hurt: bool) -> void:
	quad.call(4.0, L - 4.0, 8.0, B + 2.0, -15.0, Color(ink, 0.35))
	var log := func(a: Vector2, b: Vector2, w: float) -> void:
		n.draw_line(a, b, ink, w + 2)
		n.draw_line(a, b, wood[2], w)
		n.draw_line(a - Vector2(0, w * 0.25), b - Vector2(0, w * 0.25), wood[1], maxf(1.0, w * 0.5))
		if w >= 3:   # po'stloq: yorug' usti, uzuq choklar, butoq
			n.draw_line(a - Vector2(0, w * 0.5), b - Vector2(0, w * 0.5), (wood[0] as Color).lightened(0.05), 1.0)
			var cuts := int(a.distance_to(b) / 5)
			for q in cuts:
				var h := U.hash2(q + int(a.x), int(a.y), 431)
				var o := a.lerp(b, (q + h) / cuts)
				n.draw_line(o, o + (b - a).normalized() * 3, (wood[2] as Color).darkened(0.3), 1.0)
				if h > 0.8: n.dot(o - Vector2(1, 1), ink, 2)
	var snow := Color("eef4fb")
	var bents := maxi(2, int(L / 26))
	for k in range(0, bents):
		var u := L * (k + 0.5) / bents
		for q: Array in [[u - 9, -21.0, u, -4.0], [u + 9, -21.0, u, -4.0]]: log.call(at.call(q[0], B, q[1]), at.call(q[2], B, q[3]), 3.0)
		log.call(at.call(u, B - 2, -22), at.call(u, B - 2, -3), 4.0)
		if k + 1 < bents:   # ramkalar orasidagi kesishgan tirgak
			var u1 := L * (k + 1.5) / bents
			log.call(at.call(u, B, -18), at.call(u1, B, -6), 2.0)
			log.call(at.call(u, B, -6), at.call(u1, B, -18), 2.0)
	for k in bents:   # bog'langan arqon va boltlar
		var c: Vector2 = at.call(L * (k + 0.5) / bents, B, -5)
		for q in 3: n.draw_line(c + Vector2(-4, q * 2 - 1), c + Vector2(4, q * 2), Color("cbb184").darkened(0.12 * q), 1.0)
		n.dot(c + Vector2(0, 7), Color("8a8f96"), 2, 2)
	_abutments(n, e, L, B, at, quad, face, Color(look.left).lerp(Color(look.rock[2]), 0.5))
	for v: float in [B * 0.5, B]: log.call(at.call(-4, v, -5), at.call(L + 4, v, -5), 5.0)
	var feet := []
	for k in bents: feet.append(L * (k + 0.5) / bents)
	_mirror(n, e, L, B, at, -22.0, wood[2], feet)
	for k in bents:   # ustun tagidagi muz va qor uyumi (faqat suvda)
		if not _wet_at(e, feet[k] / T): continue
		var o: Vector2 = at.call(feet[k], B + 2, -22)
		n.draw_colored_polygon(PackedVector2Array([o + Vector2(-13, 1), o + Vector2(-6, -2), o + Vector2(5, -3), o + Vector2(13, 0), o + Vector2(7, 4), o + Vector2(-7, 4)]), Color("b9d6ee"))
		n.draw_polyline(PackedVector2Array([o + Vector2(-13, 1), o + Vector2(-6, -2), o + Vector2(5, -3), o + Vector2(13, 0)]), Color.WHITE, 1.0)
		n.draw_line(o + Vector2(-4, 1), o + Vector2(3, 3), Color("7fa8cc"), 1.0)
	for side in 2: for k in 5:   # tayanch ustidagi qor
		var h := U.hash2(k + side * 5, e.tx + e.ty, 486)
		var u: float = -14 + h * 6 if side == 0 else L + 6 + h * 6
		quad.call(u, u + 5 + h * 4, B * k / 5.0 - 1, B * (k + 0.8) / 5.0, 1.0, snow)
		n.draw_line(at.call(u, B * (k + 0.8) / 5.0, 1), at.call(u + 5 + h * 4, B * (k + 0.8) / 5.0, 1), Color("a9bcd6"), 1.0)
	var cnt := int((L + 8) / 8)
	for k in cnt:   # ko'ndalang g'o'lalar
		var h := U.hash2(e.tx * 7 + k, e.ty, 363)
		if hurt and h > 0.8: continue
		var u := -2 + k * 8.0
		var a: Vector2 = at.call(u, 1.0 - h * 3)
		var b: Vector2 = at.call(u, B + 3 + h * 3)
		n.draw_line(a, b, ink, 8.0)
		n.draw_line(a, b, (wood[2] as Color).lightened(0.05 * h), 6.0)
		n.draw_line(a - Vector2(0, 1), b - Vector2(0, 1), (wood[0] as Color).lerp(wood[1], 0.35 + h * 0.5), 4.0)
		n.draw_line(a - Vector2(0, 2), b - Vector2(0, 2), (wood[0] as Color).lightened(0.2), 1.0)
		for q in 7:   # po'stloq choklari, butoq, ko'chgan joy
			var g := U.hash2(k * 9 + q, e.tx + e.ty * 5, 432)
			var o := a.lerp(b, (q + g) / 7.0) + Vector2(0, int(g * 4) - 1)
			n.draw_line(o, o + (b - a).normalized() * (2 + g * 5), (wood[2] as Color).darkened(0.25 * g) if q % 3 else (wood[0] as Color).lightened(0.12), 1.0)
			if g > 0.86:
				n.dot(o, ink, 2, 2)
				n.dot(o, wood[2])
		n.draw_rect(Rect2((b - Vector2(2, 2)).round(), Vector2(5, 5)), ink)
		n.draw_rect(Rect2((b - Vector2(1, 1)).round(), Vector2(3, 3)), (wood[0] as Color).lightened(0.25))
		n.dot(b, (wood[1] as Color))                                                                    # yillik halqa
		n.dot(b + Vector2(1, 1), (wood[0] as Color).darkened(0.15))
	if S.theme == "qish":   # g'ildirak yurmaydigan joylarda qor
		for k in int(L / 5.0):
			var h := U.hash2(k + e.tx * 5, e.ty, 364)
			for v: float in [5.0 + h * 5, B - 5 - h * 6, B * 0.5 + h * 6 - 3]: if U.hash2(k, int(v), 365) > 0.35: 
				quad.call(k * 5.0, k * 5.0 + 6, v - 2 - h * 2, v + 2 + h, 1.0, Color(snow, 0.92))
				n.draw_line(at.call(k * 5.0, v + 2 + h, 1), at.call(k * 5.0 + 6, v + 2 + h, 1), Color("a9bcd6"), 1.0)      # qor soyasi
				n.dot(at.call(k * 5.0 + 1 + h * 3, v - h, 1), Color.WHITE, 2)
				if h > 0.6: n.dot(at.call(k * 5.0 + 3, v + 5 + h * 2, 1), Color(snow, 0.8))
			if k % 2 == 0:   # to'sindan osilgan sumalak
				var q: Vector2 = at.call(k * 5.0, B + 3, -6)
				n.draw_line(q, q + Vector2(0, 2 + h * 5), Color("cfe4f7"), 1.0)
				n.dot(q, snow, 3)
	_deck_shade(n, at, 0.0, L, 1.0, B - 2.0, 12.0, maxi(2, int(L / 24)))
	for v: float in [0.0, B]:
		var m := maxi(2, int(L / 24))
		for k in m + 1:
			var u := -3 + float(L + 6) * k / m
			if k < m and not (hurt and U.hash2(e.tx + k, e.ty + int(v), 366) > 0.7):
				var u1 := -3 + float(L + 6) * (k + 1) / m
				log.call(at.call(u, v, 5), at.call(u1, v, 5), 2.0)
				log.call(at.call(u, v, 12), at.call(u1, v, 12), 3.0)
				if S.theme == "qish":
					n.draw_line(at.call(u, v, 14), at.call(u1, v, 14), snow, 2.0)
					n.draw_line(at.call(u, v, 13), at.call(u1, v, 13), Color("b4c6de"), 1.0)
					for q in 4: if U.hash2(k * 4 + q, int(v) + e.tx, 433) > 0.5: n.dot(at.call(lerpf(u, u1, (q + 0.5) / 4), v, 15), Color.WHITE, 3)
			var top: Vector2 = (at.call(u, v) as Vector2).round()
			_stake(n, top, 15, 6, wood, ink)
			if S.theme == "qish": 
				n.draw_rect(Rect2(top + Vector2(-3, -17), Vector2(7, 3)), snow)
				n.draw_rect(Rect2(top + Vector2(-3, -15), Vector2(7, 1)), Color("b4c6de"))
			for q in 2: n.draw_rect(Rect2(top + Vector2(-3, -7 + q * 2), Vector2(6, 1)), Color("cbb184").darkened(0.15 * q))   # arqon
	_fit_wood(n, e, L, B, at, wood, Color(look.left).lerp(Color(look.rock[2]), 0.5), hurt)

## Buzilgan arka: ikki chetda qolgan devor, singan tirgaklar va pastda uyum
func _rubble(n: Pen, e: Ent, L: int, B: int, at: Callable, quad: Callable, face: Callable, style: String) -> void:
	var ink := Color(look.ink)
	var m := _brickwork(style)
	const LOW := -19.0
	var wet := S.terrain[(e.ty + e.h / 2) * S.W + e.tx + e.w / 2] == U.Ter.WATER
	var chunk := func(c: Vector2, z: float, r: float, k: int) -> void:
		var o: Vector2 = at.call(c.x, c.y, z)
		var t: Color = (m[0] as Color).lerp(m[1], U.hash2(k, e.tx, 371) * 0.5)
		if wet and c.x > 14 and c.x < L - 14: n.draw_line(o + Vector2(-r - 2, r), o + Vector2(r + 2, r), Color(look.water[2], 0.35), 1.0)   # atrofidagi suv halqasi
		n.draw_colored_polygon(PackedVector2Array([o + Vector2(-r, 0), o + Vector2(0, -r * 0.6), o + Vector2(r, 0), o + Vector2(r, r * 0.7), o + Vector2(0, r * 1.3), o + Vector2(-r, r * 0.7)]), ink)
		n.draw_colored_polygon(PackedVector2Array([o + Vector2(1 - r, 0), o + Vector2(0, 1 - r * 0.6), o + Vector2(r - 1, 0), o + Vector2(0, r * 0.55)]), t.lightened(0.15))
		n.draw_colored_polygon(PackedVector2Array([o + Vector2(1 - r, 0), o + Vector2(0, r * 0.55), o + Vector2(0, r * 1.2), o + Vector2(1 - r, r * 0.65)]), t.darkened(0.1))
		n.draw_colored_polygon(PackedVector2Array([o + Vector2(r - 1, 0), o + Vector2(0, r * 0.55), o + Vector2(0, r * 1.2), o + Vector2(r - 1, r * 0.65)]), m[2])
		n.draw_line(o + Vector2(1 - r, 0), o + Vector2(0, r * 0.55), t.lightened(0.4), 1.0)     # qirra, terim choki, o'yiq, mox
		n.draw_line(o + Vector2(0, r * 0.55), o + Vector2(r - 1, 0), t.lightened(0.3), 1.0)
		if r > 4:
			n.draw_line(o + Vector2(1 - r, r * 0.35), o + Vector2(0, r * 0.9), m[2], 1.0)
			n.draw_line(o + Vector2(-r * 0.5, r * 0.3), o + Vector2(-r * 0.5, r * 0.65), m[2], 1.0)
			n.draw_line(o + Vector2(0, r * 0.9), o + Vector2(r - 1, r * 0.35), (m[2] as Color).darkened(0.3), 1.0)
		for q in 3: n.dot(o + Vector2((U.hash2(q, k, 461) - 0.5) * r, U.hash2(k, q, 462) * r * 0.3 - 1), t.darkened(0.12) if q % 2 else t.lightened(0.3))
		if drip_() and k % 3 == 0: for q in 3: n.dot(o + Vector2(q * 2 - 3, -1 + q % 2), Color(look.grass[1]).darkened(0.1 * q), 2)
	var cnt := maxi(1, roundi(L / 56.0))
	for k in range(1, cnt):   # singan tirgak
		var u := float(L) * k / cnt
		var h := 6 + U.hash2(k, e.tx + e.ty, 372) * 7
		face.call(u - 7, u + 7, B - 2, LOW - 2, LOW + h, m[0])
		_courses(n, func(a: float, z: float) -> Vector2: return at.call(a, B - 2, z), u - 7, u + 7, LOW - 2, LOW + h, style, m, k + e.tx)
		quad.call(u - 7, u + 7, 6.0, B - 2, LOW + h, m[1])
		for q in 5: chunk.call(Vector2(u - 6 + U.hash2(q, k, 373) * 12, 8 + (B - 14) * q / 4.0), LOW + h, 3 + U.hash2(k, q, 374) * 3, q)
	var order: Array[Vector3] = []
	for k in int(L * B / 190.0): order.append(Vector3(8 + U.hash2(k + e.tx * 5, e.ty, 375) * (L - 16), 6 + U.hash2(k, e.tx + e.ty * 3, 376) * (B - 8), 3 + U.hash2(k, e.ty, 377) * 5))
	order.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x + a.y < b.x + b.y)
	for k in order.size(): chunk.call(Vector2(order[k].x, order[k].y), LOW, order[k].z, k)
	for side in 2:   # chetida qolgan, notekis uzilgan yo'l va ustunlar
		var back := L + 10.0 if side else -18.0
		_pillar(n, at, quad, face, back, -1.5, m)
		for k in 6:
			var v0 := B * k / 6.0
			var far := 7 + U.hash2(k + side * 9, e.tx + e.ty, 378) * 15
			var u0 := -14.0 if side == 0 else L - far
			var u1 := far if side == 0 else L + 14.0
			var end := v0 + B / 6.0
			var tone: Color = (m[0] as Color).darkened(0.12 * U.hash2(k, side, 379))
			n.draw_colored_polygon(PackedVector2Array([at.call(u0, end), at.call(u1, end), at.call(u1 - (6 if side == 0 else 0), end, -11), at.call(u0 + (6 if side else 0), end, -11)]), tone)
			n.draw_colored_polygon(PackedVector2Array([at.call(u1, v0), at.call(u1, end), at.call(u1 - 5, end, -11), at.call(u1 - 5, v0, -11)]), m[2])
			quad.call(u0, u1, v0, end, 0.0, Color(look.sand[0]).lerp(Color("8a6844"), 0.35) if k in range(1, 5) else m[1])
			var edge := far if side == 0 else L - far
			var dir := -1.0 if side == 0 else 1.0
			if k == 5: _courses(n, func(a: float, z: float) -> Vector2: return at.call(a, end, z), u0 + (3 if side else 0), u1 - (3 if side == 0 else 0), -10.5, -0.5, style, m, side + e.tx)
			_courses(n, func(a: float, z: float) -> Vector2: return at.call(u1 + z * 0.45, end - a, z), 0.0, end - v0, -10.5, -0.5, style, [m[2], (m[2] as Color).lerp(m[0], 0.4), (m[2] as Color).darkened(0.3)], k)
			for q in 12:   # yo'l tuprog'i, singan chetidagi toshlar va yoriqlar
				var h := U.hash2(q + k * 13, side * 5 + e.tx, 463)
				var c: Vector2 = at.call(lerpf(u0 + 1, u1 - 1, h), v0 + 1 + U.hash2(q, k + e.ty, 464) * (end - v0 - 2))
				var base: Color = Color(look.sand[0]).lerp(Color("8a6844"), 0.35) if k in range(1, 5) else m[1]
				n.dot(c, base.darkened(0.1 + 0.25 * h) if q % 3 else base.lightened(0.18), 2 if h > 0.5 else 1)
			for q in 3: n.dot(at.call(edge + dir * (1 + q * 2), v0 + 1 + q * 2), m[1] if q % 2 else m[2], 3, 2)
			if k % 2: n.draw_polyline(PackedVector2Array([at.call(edge, v0 + 3), at.call(edge + dir * 5, v0 + 5), at.call(edge + dir * 8, v0 + 3), at.call(edge + dir * 13, v0 + 6)]), Color(ink, 0.6), 1.0)
			if k in [0, 5]: for q in 3: n.draw_line(at.call(lerpf(u0, u1, (q + 0.5) / 3), v0), at.call(lerpf(u0, u1, (q + 0.5) / 3), end), Color(m[2], 0.7), 1.0)
			n.draw_line(at.call(far if side == 0 else L - far, v0), at.call(far if side == 0 else L - far, end), ink, 1.0)
		_pillar(n, at, quad, face, back, B - 6.5, m)

## Buzilgan po'lat ko'prik: qiyshaygan ferma bo'laklari
func _bent_steel(n: Pen, e: Ent, L: int, B: int, at: Callable) -> void:
	var ink := Color(look.ink)
	for k in 3:
		var c := Vector2(L * (0.22 + 0.28 * k), B * (0.25 + 0.5 * U.hash2(k, e.tx, 381)))
		var a := (U.hash2(k, e.ty, 382) - 0.5) * 1.6
		var d := Vector2.from_angle(a) * 14
		var up := 7 + U.hash2(e.tx, k, 383) * 6
		var p: Array[Vector2] = [at.call(c.x - d.x, c.y - d.y, -18), at.call(c.x + d.x, c.y + d.y, -15), at.call(c.x + d.x * 0.8, c.y + d.y * 0.8, -15 + up), at.call(c.x - d.x * 1.1, c.y - d.y * 1.1, -18 + up)]
		for q: Array in [[ink, 4.0], [STEEL[0], 2.0]]:
			for z: Vector2i in [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 0), Vector2i(0, 2), Vector2i(1, 3)]: n.draw_line(p[z.x], p[z.y], q[0], q[1])
		n.draw_line(p[3], p[2], STEEL[1], 1.0)
		for q in 6:   # parchinlar, zang, tugun plitalari
			var t := (q + 0.5) / 6.0
			n.dot(p[3].lerp(p[2], t), STEEL[2] if q % 2 else STEEL[1].lightened(0.3))
			n.dot(p[0].lerp(p[1], t), STEEL[1] if q % 2 else Color("8a5230"), 2)
			n.dot(p[0].lerp(p[2], t), Color("8a5230") if q % 3 == 0 else STEEL[1])
		for q in p: n.draw_rect(Rect2(q.round() - Vector2(2, 1), Vector2(4, 3)), STEEL[0].lightened(0.1))
		n.dot(p[1], STEEL[2])
		# uzilgan panel: qiyshiq tayoqlar va uchlari
		for q in 3:
			var o := p[2] if q % 2 else p[3]
			var to := o + Vector2((U.hash2(q, k, 471) - 0.5) * 16, 2 - U.hash2(k, q, 472) * 9)
			n.draw_line(o, to, ink, 3.0)
			n.draw_line(o, to, STEEL[0], 1.0)
			n.dot(to, STEEL[1].lightened(0.3))

func _bridge(node: Node2D, e: Ent) -> void:
	var pen: Pen = _pens.get(e.id) if e.kind == "bridge" and e.hp >= e.def.hp * 0.5 else null
	if pen == null:
		pen = Pen.new()
		_draw_bridge(pen, e)
	_pens.erase(e.id)
	pen.flush(node)

## Butun ko'priklar jang ochilayotganda, har kadrda bittadan tayyorlanadi: bittasi 2-8 ms, birinchi ko'ringanda kadr sakramasin
var _pens := {}       # id -> Pen
var _pen_q := []
func _bake_bridge() -> void:
	var e: Ent = _pen_q.pop_back()
	if e.hp < e.def.hp * 0.5 or _yard_nodes.has(e.id * 2): return
	var pen := Pen.new()
	_draw_bridge(pen, e)
	_pens[e.id] = pen

func _draw_bridge(n: Pen, e: Ent) -> void:
	var along := e.w >= e.h
	var L := maxi(e.w, e.h) * T
	var B := mini(e.w, e.h) * T
	var o := Vector2(e.tx, e.ty) * T
	var at := func(u: float, v: float, z := 0.0) -> Vector2:
		return (U.to_screen(o.x + u, o.y + v) if along else U.to_screen(o.x + v, o.y + u)) - Vector2(0, z)
	var quad := func(u0: float, u1: float, v0: float, v1: float, z: float, c: Color) -> void:
		n.draw_colored_polygon(PackedVector2Array([at.call(u0, v0, z), at.call(u1, v0, z), at.call(u1, v1, z), at.call(u0, v1, z)]), c)
	var face := func(u0: float, u1: float, v: float, z0: float, z1: float, c: Color) -> void:   # yon devor
		n.draw_colored_polygon(PackedVector2Array([at.call(u0, v, z1), at.call(u1, v, z1), at.call(u1, v, z0), at.call(u0, v, z0)]), c)
	var ink := Color(look.ink)
	var hurt: bool = e.hp / e.def.hp < 0.5
	var wood: Array = look.wood.map(func(c: String) -> Color: return Color(c).darkened(0.22 if hurt else 0.0))
	var stone := Color(look.left).lerp(Color(look.rock[2]), 0.5)
	var style := span_style(e)
	if e.kind == "debris":
		if style in ["stone", "brick"]: _rubble(n, e, L, B, at, quad, face, style)
		else: _bridge_debris(n, e, L, B, at, wood, ink)
		if style == "steel": _bent_steel(n, e, L, B, at)
		if style not in ["stone", "brick"]: _abutments(n, e, L, B, at, quad, face, stone)
		if style == "wood": _posts(n, L, B, at, ink, stone)
		return
	match style:
		"stone", "brick": return _masonry(n, e, L, B, at, quad, face, style, hurt)
		"steel": return _bailey(n, e, L, B, at, quad, face, wood, ink, hurt)
		"log": return _trestle(n, e, L, B, at, quad, face, wood, ink, hurt)
	# suv yoki jar ustidagi soya, ustunlar va ko'ndalang to'sinlar
	quad.call(4.0, L - 4.0, 8.0, B + 2.0, -15.0, Color(ink, 0.35))
	for k in range(1, maxi(2, int(L / 32))):
		var u := L * k / float(maxi(2, int(L / 32)))
		for v: float in [6.0, B - 5.0]:
			n.draw_line(at.call(u, v, 0), at.call(u, v, -19), ink, 5.0)
			n.draw_line(at.call(u, v, 0), at.call(u, v, -18), wood[2], 3.0)
			n.draw_line(at.call(u, v, 0) - Vector2(1, 0), at.call(u, v, -18) - Vector2(1, 0), wood[1], 1.0)
		n.draw_line(at.call(u - 13, B - 3, -3), at.call(u, B - 3, -14), ink, 3.0)
		n.draw_line(at.call(u + 13, B - 3, -3), at.call(u, B - 3, -14), ink, 3.0)
		n.draw_line(at.call(u - 13, B - 3, -3), at.call(u, B - 3, -14), wood[1], 1.0)
		n.draw_line(at.call(u + 13, B - 3, -3), at.call(u, B - 3, -14), wood[1], 1.0)
	_abutments(n, e, L, B, at, quad, face, stone)
	# uslubi foydalanuvchi namunasidan: notekis taxtalar, dumaloq to'sinlar, yog'och ustunlar, tarang tutqich va osilgan arqon
	for v: float in [B - 1.0, B * 0.5]:   # taxtalar ostidagi g'o'la to'sinlar
		n.draw_line(at.call(0, v, -5), at.call(L, v, -5), ink, 6.0)
		n.draw_line(at.call(0, v, -5), at.call(L, v, -5), wood[2], 4.0)
		n.draw_line(at.call(0, v, -4), at.call(L, v, -4), wood[1], 1.0)
	var cnt := int(L / 7)
	var w := float(L) / cnt
	for k in cnt:
		var h := U.hash2(e.tx * 7 + k, e.ty, 311)
		var g := U.hash2(e.tx * 7 + k, e.ty, 312)
		if hurt and h > 0.8 and k % 2 == 1: continue
		var u := k * w
		var v0 := 1.0 - h * 5
		var v1 := B + g * 5
		var skew := (h - 0.5) * 1.6
		var c: Color = (wood[0] as Color).lerp(wood[1], 0.1 + g * 0.8)
		var body := PackedVector2Array([at.call(u + skew, v0), at.call(u + w - 1 + skew, v0 + 1), at.call(u + w - 1 - skew, v1), at.call(u - skew, v1 - 1)])
		var low := PackedVector2Array()
		for q in body: low.append(q + Vector2(0, 3))
		n.draw_colored_polygon(low, ink)                                             # taxta qalinligi
		n.draw_colored_polygon(body, c)
		n.draw_line(body[0], body[3], c.lightened(0.24), 1.0)
		n.draw_line(body[1], body[2], (wood[2] as Color).darkened(0.25), 1.0)
		n.draw_line(body[3] + Vector2(0, 1), body[2] + Vector2(0, 1), wood[2], 1.0)   # kesilgan uchi
		var v := 10 + h * (B - 34)
		n.draw_line(at.call(u + w * 0.5, v), at.call(u + w * 0.5, v + 7 + g * 12), c.darkened(0.2), 1.0)
		for q in 7:   # tola, yoriq, butoq
			var f := U.hash2(k * 7 + q, e.tx + e.ty * 3, 451)
			var y := 4 + f * (B - 14)
			var x := u + 1 + (q % 3) * w * 0.3
			n.draw_line(at.call(x, y), at.call(x, y + 3 + f * 8), c.darkened(0.08 + 0.16 * f) if q % 3 else c.lightened(0.1), 1.0)
			if f > 0.9:
				n.dot(at.call(x, y), (wood[2] as Color).darkened(0.35), 2, 2)
				n.dot(at.call(x, y) - Vector2(1, 1), c.lightened(0.15), 3)
		if h > 0.75: n.draw_colored_polygon(PackedVector2Array([at.call(u + w * 0.3, v1 - 3), at.call(u + w * 0.7, v1 - 3), at.call(u + w * 0.5, v1)]), ink)   # yorilgan uchi
		for q: float in [6.0, B - 6.0]: n.draw_rect(Rect2((at.call(u + w * 0.45, q) as Vector2).round(), Vector2.ONE), ink)
	for v: float in [B * 0.34, B * 0.66]: quad.call(0, L, v - 3, v + 3, 0, Color(ink, 0.1))   # g'ildirak izi
	_deck_shade(n, at, 0.0, L, 1.0, B - 2.0, 11.0, maxi(2, int(L / 22)))
	# panjara: orqada yog'och tutqich, oldinda osilgan arqon
	var rope := Color("cbb184").lerp(wood[0], 0.3)
	for v: float in [0.0, B]:
		var m := maxi(2, int(L / 22))
		for k in range(0, m + 1):
			var u := float(L) * k / m
			if k < m and not (hurt and U.hash2(e.tx + k, e.ty + int(v), 313) > 0.7):
				var u1 := float(L) * (k + 1) / m
				if v == 0.0:
					n.draw_line(at.call(u, v, 10), at.call(u1, v, 10), ink, 4.0)
					n.draw_line(at.call(u, v, 10), at.call(u1, v, 10), wood[1], 2.0)
					n.draw_line(at.call(u, v, 11), at.call(u1, v, 11), (wood[0] as Color).lightened(0.12), 1.0)
				else:
					var sag := PackedVector2Array()
					for q in 5: sag.append((at.call(lerpf(u, u1, q / 4.0), v, 9.0 - 5.0 * (1 - pow(q / 2.0 - 1, 2))) as Vector2).round())
					n.draw_polyline(sag, ink, 3.0)
					n.draw_polyline(sag, rope, 1.0)
					for q in 9:   # eshilgan arqon
						var knot := sag[q / 2].lerp(sag[mini(4, q / 2 + 1)], 0.5 * (q % 2))
						n.dot(knot, rope.darkened(0.35) if q % 2 else rope.lightened(0.25))
			_stake(n, at.call(u, v), 12, 5, wood, ink)
			for q in 3: n.draw_rect(Rect2((at.call(u, v) as Vector2).round() + Vector2(-3, -11 + q), Vector2(6, 1)), rope.darkened(0.14 * q))
	_posts(n, L, B, at, ink, stone)
	_fit_wood(n, e, L, B, at, wood, stone, hurt)

## Yog'och ko'priklar jihozi: burchak fonarlari, orolda to'r, qutqaruv halqasi va bochka
func _fit_wood(n: Pen, e: Ent, L: int, B: int, at: Callable, wood: Array, stone: Color, hurt: bool) -> void:
	var pal := _trim([stone, stone.lightened(0.25), stone.darkened(0.3)], wood)
	var iron := pal.merged({g = Color("59616e"), d = Color("343a46")}, true)
	if span_style(e) == "wood":
		var feet := []
		for k in range(1, maxi(2, int(L / 32))): feet.append(L * k / float(maxi(2, int(L / 32))))
		_mirror(n, e, L, B, at, -19.0, wood[2], feet)
		_banks(n, e, L, B, at, -10.0, pal)
		if not hurt:   # quritishga osilgan to'r
			var u0 := L * 0.3
			for k in 9:
				var u := u0 + k * 2.6
				var deep := 9 + 4 * sin(k * 1.1)
				n.draw_line(at.call(u, B + 1, 8), at.call(u + 2, B + 1, 8 - deep), Color("e3d6b0", 0.8), 1.0)
				n.draw_line(at.call(u + 2, B + 1, 8), at.call(u, B + 1, 8 - deep), Color("b9a77c", 0.8), 1.0)
				if k % 2: n.dot(at.call(u, B + 1, 8 - deep), Color("d8643c"), 2, 2)
			for z: float in [6.0, 2.0]: n.draw_line(at.call(u0, B + 1, z), at.call(u0 + 23, B + 1, z), Color("d0c090", 0.7), 1.0)
		n.art(at.call(L - 8, B + 1, 0), RING, pal)
	n.art(at.call(-11, 5, 0), BARREL, iron)
	n.art(at.call(-12, 13, 0), BARREL, iron)
	for q in _lamp_spots(e): if not hurt or U.hash2(int(q.x), int(q.y), 487) > 0.4: n.art(q, LAMP, iron)

## Tosh tayanchlar: egilgan qirg'oqni yopib, quruqlikka kirib turadi (ko'prik buzilsa ham qoladi)
func _abutments(n: Pen, e: Ent, L: int, B: int, at: Callable, quad: Callable, face: Callable, stone: Color) -> void:
	for u: float in [-15.0, L - 5.0]:
		face.call(u, u + 20, B + 2, -10, 0, stone.darkened(0.42))
		_courses(n, func(a: float, z: float) -> Vector2: return at.call(u + a, B + 2, z), 0.0, 20.0, -10.0, 0.0, "stone", [stone.darkened(0.3), stone.darkened(0.12), stone.darkened(0.52)], int(u) + e.tx)
		n.draw_colored_polygon(PackedVector2Array([at.call(u + 20, -2), at.call(u + 20, B + 2), at.call(u + 20, B + 2, -10), at.call(u + 20, -2, -10)]), stone.darkened(0.3))
		_courses(n, func(a: float, z: float) -> Vector2: return at.call(u + 20, B + 2 - a, z), 0.0, B + 4.0, -10.0, 0.0, "stone", [stone.darkened(0.42), stone.darkened(0.28), stone.darkened(0.6)], int(u) + e.ty)
		quad.call(u, u + 20, -2, B + 2, 0, stone.darkened(0.55))
		var rows := int(B / 12)
		for r in rows:
			for c in 2:
				var v0 := -1.0 + (B + 2.0) * r / rows
				var j := U.hash2(e.tx + r, e.ty + c, 301 + int(u))
				quad.call(u + 1 + c * 10 - (r % 2) * c * 3, u + 10 + c * 9 - (r % 2) * (1 - c) * 3, v0 + 0.5, v0 + (B + 2.0) / rows - 1, 0, stone.lightened(0.16 * j).darkened(0.12 * (1 - j)))
				var u0 := u + 1 + c * 10 - (r % 2) * c * 3
				var u1 := u + 10 + c * 9 - (r % 2) * (1 - c) * 3
				var v1 := v0 + (B + 2.0) / rows - 1
				n.draw_line(at.call(u0, v0 + 0.7), at.call(u1, v0 + 0.7), stone.lightened(0.3), 1.0)     # yorug' qirra
				n.draw_line(at.call(u0 + 0.5, v0 + 0.7), at.call(u0 + 0.5, v1), stone.lightened(0.2), 1.0)
				n.draw_line(at.call(u0, v1), at.call(u1, v1), stone.darkened(0.3), 1.0)
				for q in 6:   # o'yiqlar
					var g := U.hash2(q + r * 7, c * 5 + e.tx + int(u), 442)
					n.dot(at.call(lerpf(u0 + 1, u1 - 1, g), lerpf(v0 + 2, v1 - 1, U.hash2(q, r + c * 3 + e.ty, 443))), stone.darkened(0.22) if q % 3 else stone.lightened(0.25), 2 if g > 0.6 else 1)
				if j > 0.7: n.draw_polyline(PackedVector2Array([at.call(lerpf(u0, u1, 0.3), v0), at.call(lerpf(u0, u1, 0.5), lerpf(v0, v1, 0.5)), at.call(lerpf(u0, u1, 0.45), v1)]), stone.darkened(0.4), 1.0)
				if drip_() and j < 0.4: for q in 4: n.dot(at.call(u0 + 1 + q * 1.5, v1 - U.hash2(q, r, 444) * 3), Color(look.grass[1]).darkened(0.15 * (q % 2)), 2)

## Yog'och ustuncha: chap yoni yorug', tepasi kesilgan
func _stake(n: Pen, at: Vector2, h: int, w: int, wood: Array, ink: Color) -> void:
	var c := at.round() - Vector2(w / 2, h)
	n.draw_rect(Rect2(c + Vector2(-1, -1), Vector2(w + 2, h + 3)), ink)
	n.draw_rect(Rect2(c, Vector2(w, h + 1)), wood[1])
	n.draw_rect(Rect2(c + Vector2(w - w / 2, 0), Vector2(w / 2, h + 1)), wood[2])
	n.draw_rect(Rect2(c, Vector2(w, 2)), (wood[0] as Color).lightened(0.3))
	n.draw_rect(Rect2(c + Vector2(w / 2 - 1, 0), Vector2(2, 1)), wood[1])      # kesimdagi halqa
	n.draw_rect(Rect2(c + Vector2(0, 2), Vector2(1, h - 1)), (wood[0] as Color).lightened(0.08))
	for q in h / 3:   # tola va yoriqlar
		var g := U.hash2(int(at.x) + q, int(at.y), 441)
		n.dot(c + Vector2(1 + int(g * (w - 2)), 3 + q * 3), (wood[2] as Color).darkened(0.25), 1, 2)

## Burchaklardagi yo'g'on yog'och ustunlar: arqon o'ralgan, tagida toshlar
func _posts(n: Pen, L: int, B: int, at: Callable, ink: Color, stone: Color) -> void:
	var wood: Array = look.wood.map(func(c: String) -> Color: return Color(c))
	for v: float in [0.0, B]:
		for u: float in [-6.0, L + 6.0]:
			var c: Vector2 = (at.call(u, v) as Vector2).round()
			_stake(n, c + Vector2(0, 2), 19, 8, wood, ink)
			for q in 2: n.draw_rect(Rect2(c + Vector2(-4, -9 + q * 3), Vector2(8, 1)), Color("cbb184").darkened(0.12 * q))
			for q in 3:
				var o := c + Vector2(-7 + q * 5, 2 + (q % 2) * 2)
				n.draw_rect(Rect2(o - Vector2.ONE, Vector2(6, 5)), ink)
				n.draw_rect(Rect2(o, Vector2(4, 3)), stone.darkened(0.1 * q))
				n.draw_rect(Rect2(o, Vector2(3, 1)), stone.lightened(0.25))

## Buzilgan ko'prik: suvdan chiqib turgan singan ustunlar, pastda yotgan taxtalar, chetlarida osilib qolgan bo'laklar
func _bridge_debris(n: Pen, e: Ent, L: int, B: int, at: Callable, wood: Array, ink: Color) -> void:
	var rnd := func(k: int, salt: int) -> float: return U.hash2(e.tx * 7 + k, e.ty * 3, salt)
	const LOW := -17.0   # suv yoki jar tubi
	# pastga tushgan taxta va to'sinlar: har xil burchakda, tagida soya
	for k in int(L * B / 260.0):
		var c := Vector2(10 + rnd.call(k, 321) * (L - 20), 6 + rnd.call(k, 322) * (B - 12))
		var a: float = (rnd.call(k, 323) - 0.5) * 2.6 + PI / 2
		var half: float = 5 + rnd.call(k, 324) * 9
		var d := Vector2.from_angle(a)
		var s: Vector2 = d.orthogonal() * (1.6 + rnd.call(k, 325) * 1.6)
		var pts := PackedVector2Array()
		for q: Vector2 in [c - d * half - s, c + d * half - s, c + d * (half - 3) + s, c - d * half + s]: pts.append(at.call(q.x, q.y, LOW))
		var low := PackedVector2Array()
		for q in pts: low.append(q + Vector2(1, 2))
		var tone: Color = (wood[0] as Color).lerp(wood[2], 0.25 + rnd.call(k, 326) * 0.6)
		n.draw_colored_polygon(low, Color(ink, 0.55))
		n.draw_colored_polygon(pts, tone)
		n.draw_line(pts[0], pts[1], tone.lightened(0.2), 1.0)
		for q in 5:   # tola, yoriq va singan uchi
			var g: float = rnd.call(k * 5 + q, 327)
			var o := pts[0].lerp(pts[1], 0.05 + 0.75 * g).lerp(pts[3].lerp(pts[2], 0.05 + 0.75 * g), 0.25 + 0.15 * q)
			n.draw_line(o, o + (pts[1] - pts[0]) * 0.18, tone.darkened(0.12 + 0.2 * g), 1.0)
		n.draw_line(pts[1], pts[2] + (pts[1] - pts[0]).normalized() * 2, tone.lightened(0.3), 1.0)
		for q: int in [0, 1]: n.dot(pts[q].lerp(pts[3 - q], 0.5) + (pts[1] - pts[0]) * (0.12 if q == 0 else -0.12), ink)   # mix o'rni
	# singan ustunlar: balandligi va qiyaligi har xil, uchi o'tkir
	var cnt := maxi(2, int(L / 32))
	for k in range(1, cnt):
		for v: float in [6.0, B - 5.0]:
			var h: float = rnd.call(k * 2 + int(v > 10), 331)
			if h > 0.85: continue
			var foot: Vector2 = at.call(L * k / float(cnt), v, LOW - 2)
			var top := foot + Vector2((rnd.call(k * 2 + int(v > 10), 332) - 0.5) * 9, -6 - h * 12)
			n.draw_line(foot, top, ink, 5.0)
			n.draw_line(foot, top, wood[2], 3.0)
			n.draw_line(foot - Vector2(1, 0), top - Vector2(1, 0), wood[1], 1.0)
			n.draw_line(top + Vector2(1, 0), top + Vector2(1, -3), ink, 1.0)
			n.draw_line(top, top - Vector2(0, 3), wood[0], 1.0)
			for q in 3:
				var o := foot.lerp(top, 0.2 + 0.25 * q)
				n.dot(o + Vector2(q % 2, 0), (wood[2] as Color).darkened(0.35), 1, 3)
				n.draw_line(foot + Vector2(-5 - q, q), foot + Vector2(5 + q, q), Color(look.water[2], 0.25), 1.0)
	# ikki chetida qolgan taxtalar: uchiga qarab pastga egiladi, uzunligi notekis
	for side in 2:
		for k in 5:
			var v0 := 1.0 + (B - 2.0) * k / 5
			var v1 := v0 + (B - 2.0) / 5 - 1
			var far: float = 9 + rnd.call(k + side * 10, 341) * 17
			var sag: float = -2 - far * (0.25 + rnd.call(k + side * 10, 342) * 0.35)
			var u0 := 3.0 if side == 0 else L - 3.0
			var u1 := u0 + (far if side == 0 else -far)
			var c: Color = (wood[0] as Color).lerp(wood[1], rnd.call(k + side * 10, 343))
			var edge: float = (rnd.call(k + side * 10, 344) - 0.5) * 8
			var pts := PackedVector2Array([at.call(u0, v0), at.call(u1, v0, sag), at.call(u1 + edge, v1, sag), at.call(u0, v1)])
			var low := PackedVector2Array()
			for q in pts: low.append(q + Vector2(0, 3))
			n.draw_colored_polygon(low, wood[2].darkened(0.35))
			n.draw_colored_polygon(pts, c)
			for q in 6:   # tola, butoq, mix
				var g: float = rnd.call(k * 6 + q + side * 40, 345)
				var o := pts[0].lerp(pts[1], 0.08 + g * 0.6).lerp(pts[3].lerp(pts[2], 0.08 + g * 0.6), 0.15 + q * 0.13)
				n.draw_line(o, o + (pts[1] - pts[0]) * (0.12 + 0.2 * g), c.darkened(0.1 + 0.2 * g) if q % 3 else c.lightened(0.14), 1.0)
				if g > 0.8: n.dot(o, (wood[2] as Color).darkened(0.3), 2, 2)
			n.draw_line(pts[0], pts[1], c.lightened(0.18), 1.0)
			n.draw_line(pts[3], pts[2], c.darkened(0.35), 1.0)
			n.dot(pts[0].lerp(pts[3], 0.5) + (pts[1] - pts[0]) * 0.1, ink)
			for q in 3:   # sinib titilgan uchi
				var o := pts[1].lerp(pts[2], (q + 0.5) / 3)
				n.draw_line(o, o + (pts[1] - pts[0]).normalized() * (2 + 3 * rnd.call(k * 3 + q, 346)), c.lightened(0.1 * q), 1.0)
			n.draw_line(pts[1], pts[2], ink, 1.0)
