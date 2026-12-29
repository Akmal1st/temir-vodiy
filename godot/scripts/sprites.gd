extends Node
## Voksel modellardan oldindan chizilgan sprite'lar (data/atlas*.png, dusk*.png, shade_*.png, sprites.json; tools/godot-sprites.js yasaydi).
## Alfa qiymatida jamoa rangi ulushi yashiringan: team_mat'siz chizmang.

const QN := 32
var pages: Texture2DArray      # hamma atlas bitta teksturada: turli sahifadagi sprite'lar ham bitta chaqiruvda chiziladi
var sheet: Texture2D           # chizishda beriladigan bo'sh oq tekstura (o'lchami sahifaniki); haqiqiy rasmni shader `pages` dan o'qiydi
var models: Dictionary
var fx_tex: Texture2D
var pit_tex: Texture2D
var icons: Texture2D
var ui: Dictionary
var suns: Dictionary           # mavzu -> soyaning 1 birlik balandlikka siljishi (ekranda)
var shades: Texture2DArray     # shu mavzuning soyalari (faqat alfa, bitta kanalda)
var _sun := ""
var _set := ""                 # hozirgi atlas: atlas (yorug'lik chapdan) yoki dusk (o'ngdan)
var _s := {}   # kalit -> [Spr, soya Spr yoki null]

class Spr:
	var page: int            # sahifa + 1; chizishda modulate.g ga 4 * page qo'shiladi
	var src: Rect2
	var off: Vector2

func _ready() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites.json"))
	pages = _array("atlas", int(d.pages))
	_set = "atlas"
	suns = d.suns
	var white := Image.create_empty(pages.get_width(), pages.get_height(), false, Image.FORMAT_L8)
	white.fill(Color.WHITE)
	sheet = ImageTexture.create_from_image(white)
	DB.team_mat.set_shader_parameter("pages", pages)
	models = d.models
	for k: String in models: if k.ends_with("_l"): _skins[k.trim_suffix("_l")] = k
	ui = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui.json"))
	fx_tex = load("res://data/fx.png")
	pit_tex = load("res://data/crater.png")
	icons = load("res://data/icons.png")
	var rects: Array = d.rects
	for k: String in d.sprites:
		var v: Array = d.sprites[k]
		_s[k] = [_mk(v, rects), null]
	set_theme("kun")

## Sahifalar rasm (Image) sifatida import qilingan: videokartaga ortiqcha yuklanib, undan qayta o'qilmaydi. Bir nechtasi parallel ochiladi
func _pages(name_: String, n: int) -> Array[Image]:
	var ims: Array[Image] = []
	ims.resize(n)
	var job := WorkerThreadPool.add_group_task(func(i: int) -> void:
		ims[i] = ResourceLoader.load("res://data/%s%d.png" % [name_, i], "", ResourceLoader.CACHE_MODE_IGNORE), n, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(job)
	return ims

func _array(name_: String, n: int) -> Texture2DArray:
	var t := Texture2DArray.new()
	t.create_from_images(_pages(name_, n))
	return t

## Kun vaqtiga mos soyalar (yo'nalishi va uzunligi har xil) va yorug'lik tomoni. Xotirada faqat bitta mavzuniki turadi.
func set_theme(id: String) -> void:
	if not suns.has(id): id = "kun"
	if id == _sun: return
	_sun = id
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/shade_%s.json" % id))
	shades = _array("shade_" + id, int(d.pages))
	var i := 0
	for q: Array in _s.values():
		q[1] = _mk(d.at[i], d.rects)
		i += 1
	var side := "dusk" if suns[id][0] < 0 else "atlas"
	if side == _set: return
	_set = side
	var ims := _pages(side, pages.get_layers())
	for k in ims.size(): pages.update_layer(ims[k], k)

## z balandlikdagi narsa soyasining ekrandagi siljishi
func fall(z: float) -> Vector2:
	return Vector2(suns[_sun][0], suns[_sun][1]) * z

func _mk(v: Variant, rects: Array) -> Spr:
	if v == null: return null
	var r: Array = rects[int(v[0])]
	var s := Spr.new()
	s.page = int(r[0]) + 1
	s.src = Rect2(r[1], r[2], r[3], r[4])
	s.off = Vector2(-v[1], -v[2])
	return s

## Fraksiya ko'rinishi: Legion obyektlarining o'z modeli bor (`<tur>_l`, tools/godot-legion.js); side — egallangan binoning asl fraksiyasi
var _skins := {}
func skin(kind: String, owner_id: int, side := -1) -> String:
	return _skins.get(kind, kind) if (side if side >= 0 else int(DB.styles[owner_id])) == 1 else kind

func look(e: Ent) -> String:
	return skin(e.kind, e.owner, e.side)

func has(k: String) -> bool:
	return _s.has(k)

func pair(k: String) -> Array:
	return _s[k]

var _thumbs := {}
## Binoning kichraytirilgan rasmi (aylanadigan qismi bilan); bunday bino bo'lmasa null
func thumb(kind: String, owner_id: int, box: Vector2i, side := -1) -> Texture2D:
	kind = skin(kind, owner_id, side)
	var team := DB.team_id(owner_id)
	var hue := DB.tint(owner_id) - 1 if team == 0 else 0
	var key := "%s|%d|%d|%s" % [kind, team, hue, box]
	if _thumbs.has(key): return _thumbs[key]
	_thumbs[key] = null
	var base := "b|%s|%d|5|0|0|0" % [kind, team]
	if not has(base): return null
	var m: Dictionary = models[kind]
	var list := [[pair(base)[0], Vector2.ZERO]]
	for q: Array in [[m.turret, "bt|%s|%d|%d" % [kind, team, qdir(-PI / 4)]], [m.part, "bp|%s|%d|0" % [kind, team]]]:
		if q[0] != null and has(q[1]): list.append([pair(q[1])[0], U.to_screen(q[0][0], q[0][1]).round()])
	var r := Rect2(list[0][0].off, list[0][0].src.size)
	for q: Array in list: r = r.merge(Rect2(q[1] + q[0].off, q[0].src.size))
	var im := Image.create_empty(int(r.size.x), int(r.size.y), false, Image.FORMAT_RGBA8)
	for q: Array in list:
		var src: Image = (load("res://data/atlas%d.png" % (q[0].page - 1)) as Image).get_region(Rect2i(q[0].src))
		src.convert(Image.FORMAT_RGBA8)
		_decode(src, hue)
		im.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(q[1] + q[0].off - r.position))
	var k := minf(1, minf(box.x / r.size.x, box.y / r.size.y))
	if k < 1: im.resize(maxi(1, int(r.size.x * k)), maxi(1, int(r.size.y * k)), Image.INTERPOLATE_LANCZOS)
	_thumbs[key] = ImageTexture.create_from_image(im)
	return _thumbs[key]

## Alfa ma'nosini oddiy shaffoflikka o'tkazadi va jamoa rangini beradi (team.gdshader ning CPU nusxasi)
func _decode(im: Image, hue: int) -> void:
	for y in im.get_height():
		for x in im.get_width():
			var c := im.get_pixel(x, y)
			if c.a8 == 0: continue
			var w := (255 - c.a8) / 40.0 if c.a8 >= 215 else 0.0
			c.a = 1.0 if c.a8 > 200 else c.a8 / 200.0
			im.set_pixel(x, y, c.lerp(DB.recolor(c, hue), w))

static func qdir(a: float, n: int = QN) -> int:
	return posmod(U.jround(a / TAU * n), n)

## walk: yurish siklining qismi (0..1) yoki -1 — turibdi; dir — robotning ko'rsatiladigan yo'nalishi (WorldView._walk)
## Kema va havo birligida: tilt — og'ish kadri (yig'uvchida — kuzov ko'tarilishi, 0..4), low — yerda turgan ko'rinishi
func unit_key(e: Ent, time: float, walk := -1.0, dir := e.dir, tilt := 0, low := e.landed) -> String:
	return _code_key(e, _unit_code(e, time, walk, dir, tilt, low))

## Kalit yozuvi har kadrda har birlik uchun qayta tuzilmasin: raqamli kod bo'yicha tayyor juftlik
var _by_code := {}   # tur -> {kod: [Spr, soya]}
func unit_pair(e: Ent, time: float, walk := -1.0, dir := e.dir, tilt := 0, low := e.landed) -> Array:
	var code := _unit_code(e, time, walk, dir, tilt, low)
	var k := look(e)
	if not _by_code.has(k): _by_code[k] = {}
	var d: Dictionary = _by_code[k]
	if not d.has(code): d[code] = pair(_code_key(e, code))
	return d[code]

## Minora va parrak sprite'i raqam bo'yicha: har kadrda kalit yozuvi tuzilmaydi
var _by_turn := {}   # ko'rinish -> {jamoa * 64 + yo'nalish: juftlik}
func turret_pair(k: String, team: int, q: int) -> Array:
	if not _by_turn.has(k): _by_turn[k] = {}
	var d: Dictionary = _by_turn[k]
	var code := team * 64 + q
	if not d.has(code): d[code] = pair("ut|%s|%d|%d|1" % [k, team, q])
	return d[code]

var _rotors: Array = []
func rotor_pair(i: int, big := false) -> Array:   # big — vertolyotning katta parragi
	if _rotors.is_empty(): for j in 8: _rotors.append(pair(("rotorb|%d" if j > 3 else "rotor|%d") % (j % 4)))
	return _rotors[i + (4 if big else 0)]

func _code_key(e: Ent, c: int) -> String:
	if e.infantry: return "i|%s|%d|%d|%d" % [look(e), c >> 24, c >> 16 & 255, c >> 6 & 1023]
	return "u|%s|%d|%d|%d|%d|%d" % [skin(e.def.get("hull", e.kind), e.owner), c >> 24, c >> 16 & 255, c >> 6 & 1023, c >> 1 & 31, c & 1]

## Bitlar: jamoa, yo'nalish (8), kadr (10), yuk (5), havoda (1)
func _unit_code(e: Ent, time: float, walk: float, dir: float, tilt: int, low: bool) -> int:
	var team := DB.team_id(e.owner) << 24
	if e.infantry:
		var pose := 6 + posmod(int(walk * 16), 16) if walk >= 0 else 0
		if e.dig > 0: pose = 25 if e.dig >= 1 and e.target and e.cool > e.weapon.rate * 0.7 else 22 + int(minf(e.dig, 1.0) * 2)   # qalqon ortida
		elif e.is_air(): pose = 6 + posmod(int(time * 44) + e.id, 16)   # uchar robotning parragi turganda ham aylanadi
		elif walk < 0 and not e.weapon.is_empty() and e.target and e.cool > e.weapon.rate * 0.78: pose = 4
		return team | qdir(dir, 16) << 16 | pose << 6
	var m: Dictionary = models[look(e)]
	if m.has("tilts"):
		var spin := int(m.spin)
		return team | qdir(dir) << 16 | (0 if low else (tilt * spin + (int(time * 24) + e.id) % spin) << 6 | 1)
	var n := int(m.frames)
	var f := posmod(int(walk * n), n) + int(m.legs) if walk >= 0 else 0
	var cap: float = e.def.get("capacity", 0)
	var c := U.jround(e.cargo / cap * 4) if cap > 0 else 0
	if tilt and m.has("tip"):   # ko'tarilgan kuzov: yukli holati faqat to'rt tomonga chizilgan
		if qdir(dir) % (QN / 4):
			tilt = mini(tilt, int(m.tip) - 1)
			c = 0
		f = n + tilt - 1
	if e.dig > 0 and m.has("sit"): f = n + int(m.legs) + (1 if e.dig >= 1 else 0)   # o'tirgan artilleriya
	return team | qdir(dir) << 16 | f << 6 | c << 1 | (0 if e.landed else 1)

## Panel ikonkasi va katta tasvirdagi nomi: `skin` dan farqi — devor (xaritada bo'laklari alohida modellar, tasviri esa bitta)
func badge(kind: String, owner_id: int, side := -1) -> String:
	if kind == "wall" and (side if side >= 0 else int(DB.styles[owner_id])) == 1: return "wall_l"
	return skin(kind, owner_id, side)

func icon_rect(kind: String, row: int) -> Rect2:
	return Rect2(ui.icons.find(kind) * 64, row * 48, 64, 48)

## Effekt rasmlari (tools/godot-fx.py): har o'lchami alohida chizilgan, cho'zilmaydi
const FX_SIZES: Array[int] = [6, 7, 9, 11, 13, 16, 19, 23, 28, 34, 41, 49, 59, 71, 86]
const FX_AT := {fire = 0, smoke = 12, puff = 24, flash = 36}
## Krater radiuslari (chetigacha); PIT_BIG dan kattasi faqat 2 xil va tuynugi yo'q
const PIT_SIZES: Array[int] = [5, 7, 10, 14, 19, 26, 35, 48, 66, 90, 128]
const PIT_BIG := 35

static func _close(list: Array[int], v: float) -> int:
	var i := 0
	while i < list.size() - 1 and (list[i] + list[i + 1]) * 0.5 < v: i += 1
	return i

## group: fire, smoke, puff, flash; v — shakli, level — so'nish bosqichi (0..2)
func fx_rect(group: String, v: int, size: float, level: int) -> Rect2:
	var n := _close(FX_SIZES, size)
	var y := 0
	for i in n: y += FX_SIZES[i] * 3
	var s := FX_SIZES[n]
	var k: int = FX_AT[group] + posmod(v, 4) * 3 + level
	return Rect2(k % 16 * s, y + k / 16 * s, s, s)

## Yerdagi chuqur; deep — yer osti yo'lining tuynugi. Yorug'lik tomoni mavzudagi quyoshdan
func pit_rect(r: float, v: int, deep := false) -> Rect2:
	var n := _close(PIT_SIZES, minf(r, PIT_BIG) if deep else r)
	var y := 0
	for i in n: y += PIT_SIZES[i] * 2 + PIT_SIZES[i] / 2 * 2
	var q := PIT_SIZES[n]
	var right := 1 if _set == "dusk" else 0
	var k := (v & 3) + (4 if deep else 0) + right * 8 if q <= PIT_BIG else (v & 1) + right * 2
	return Rect2(k * q * 4, y, q * 4, q * 2 + q / 2 * 2)
