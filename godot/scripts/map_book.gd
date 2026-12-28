class_name MapBook
extends MapGen2
## Tayyor (qo'lda tuzilgan) xaritalar: data/map_<nom>.txt. Sim.gen — LIST dagi raqam.
## Foydalanuvchi qarori: unikal, simmetriyasiz, shablonga o'xshamasin: har joyning sababi bor (yo'l, qishloq, xaroba, karyer).
## Fayl: sarlavha (nomi, izoh, olcham, bazalar, tur), "baza: x y" (aylana bo'ylab), "kon: x y radius boy [baza]"
## (baza raqami berilgan kon faqat o'sha joy band bo'lganda chiqadi), "bino: turi x y" (chap yuqori katagi),
## keyin har katakka bitta belgidan ikki jadval:
##   yer:        . o't   s yo'lak   ~ suv   t daraxt   r qoya   / qiyalik   = ko'prik osti   bo'shliq — xaritadan tashqari
##   balandlik:  0 tekis   1, 2 tepalik   - chuqur
## Chiqarilgan xarita faylini o'zgartirmang: saqlashda xarita shu fayldan qayta yaratiladi. Yangisi — yangi raqam.
const LIST := {101: "qosh_dara"}
const GROUND := {".": GRASS, "s": SAND, "~": WATER, "t": TREE, "r": ROCK, "/": GRASS, "=": CHASM, " ": EDGE}
static var _got := {}

## {name, desc, size, slots, land, seats, fields, marks, rows, high}
static func info(id: int) -> Dictionary:
	if _got.has(id): return _got[id]
	var d := {name = "", desc = "", size = 112, slots = 2, land = 0, seats = [], fields = [], marks = [], rows = PackedStringArray(), high = PackedStringArray()}
	var part := ""
	for line in FileAccess.get_file_as_string("res://data/map_%s.txt" % LIST[id]).split("\n"):
		if line in ["yer:", "balandlik:"]:
			part = line
			continue
		if part != "":
			if line != "": d.rows.append(line) if part == "yer:" else d.high.append(line)
			continue
		var at := line.find(":")
		var v := line.substr(at + 1).strip_edges()
		var q := v.split(" ")
		match line.left(at):
			"nomi": d.name = v
			"izoh": d.desc = v
			"olcham": d.size = int(v)
			"bazalar": d.slots = int(v)
			"tur": d.land = int(v)
			"baza": d.seats.append(Vector2i(int(q[0]), int(q[1])))
			"kon": d.fields.append([int(q[0]), int(q[1]), float(q[2]), q[3] == "1", int(q[4]) if q.size() > 4 else -1])
			"bino": d.marks.append([q[0], Vector2i(int(q[1]), int(q[2]))])
	_got[id] = d
	return d

## n o'yinchiga (2, 4, 6, 8) qaysi bazalar beriladi: aylana bo'ylab teng oraliqda
static func ring(id: int, n: int) -> Array[int]:
	var all: int = info(id).seats.size()
	var out: Array[int] = []
	for k in n: out.append(k * all / n)
	return out

## Baza joylari ekranda (-1..1), Sim.starts tartibida
static func seats_of(id: int, n: int) -> Array[Vector2]:
	var d := info(id)
	var out: Array[Vector2] = []
	var a_ := roundi(d.size / sqrt(2.0))
	for k in ring(id, n):
		var s: Vector2i = d.seats[k]
		out.append(Vector2(s.x - s.y, s.x + s.y - 2 * a_) / a_)
	return out

## Kichik ko'rinish (jang sahifasida): ekrandagidek 45° burilgan
static func picture(id: int, w: int, h: int) -> ImageTexture:
	var d := info(id)
	var a_ := roundi(d.size / sqrt(2.0))
	var ink := {".": Color("4f8a3c"), "s": Color("a08a68"), "~": Color("2f6796"), "t": Color("2a5a32"), "r": Color("84848c"), "/": Color("d8c69a"), "=": Color("c08a50")}
	var im := Image.create(w, h, false, Image.FORMAT_RGB8)
	for py in h:
		for px in w:
			var u := (px + 0.5) / w * 2 * a_ - a_
			var v := (py + 0.5) / h * 2 * a_ - a_
			var x := clampi(roundi((u + v) / 2) + a_, 0, 2 * a_)
			var y := clampi(roundi((v - u) / 2) + a_, 0, 2 * a_)
			var c: Color = ink.get(d.rows[y][x], Color("4f8a3c"))
			match d.high[y][x]:
				"1", "2": c = c.lightened(0.16)
				"-": c = c.darkened(0.3)
			im.set_pixel(px, py, c)
	for f: Array in d.fields:
		if f[4] >= 0: continue
		var at := Vector2i(roundi((f[0] - f[1] + a_) * w / (2.0 * a_)), roundi((f[0] + f[1] - a_) * h / (2.0 * a_)))
		im.fill_rect(Rect2i(at - Vector2i(2, 1), Vector2i(4, 3)), Color("ffd060") if f[3] else Color("e0a030"))
	return ImageTexture.create_from_image(im)

func _mir(i: int) -> int:
	return i

func _init(id: int, n := 2) -> void:
	super(id, info(id).size, true, id, n)

func _generate(_relief: bool) -> void:
	var land_id := land + 3   # MapGen2 raqamni land ga yozadi
	var d := info(land_id)
	land = d.land
	var decks := PackedInt32Array()
	for i in N:
		var c: String = d.rows[i / W][i % W]
		terrain[i] = GROUND[c]
		if c == "/": ramp[i] = 1
		elif c == "=": decks.append(i)
		if land == 2 and c == "~":
			terrain[i] = GRASS
			ice[i] = 1
		if c != " ": height[i] = -1 if d.high[i / W][i % W] == "-" else int(d.high[i / W][i % W])
	# qirg'oq qumi
	var beach := PackedInt32Array()
	for i in N: if terrain[i] == GRASS and height[i] == 0 and not ramp[i] and _shore(i): beach.append(i)
	for i in beach: terrain[i] = SAND
	var used := ring(land_id, slots)
	starts.assign(used.map(func(k: int) -> Vector2i: return d.seats[k]))
	marks.assign(d.marks)
	wells = PackedInt32Array()
	for f: Array in d.fields:
		if f[4] >= 0 and not used.has(f[4]): continue
		wells.append(_at(Vector2i(f[0], f[1])))
		if f[3]: rich.append(wells[-1])
		_field_ore(f)
	# ko'priklar: "=" kataklarining har tutash bo'lagi
	bridges = []
	var left := {}
	for i in decks: left[i] = true
	while not left.is_empty():
		var q := PackedInt32Array([left.keys()[0]])
		left.erase(q[0])
		var k := 0
		while k < q.size():
			for s: int in [1, -1, W, -W]:
				if left.has(q[k] + s):
					left.erase(q[k] + s)
					q.append(q[k] + s)
			k += 1
		q.sort()
		bridges.append(q)
		# daryo ustidagi ko'prikning osti ham suv (jar emas): buzilsa, kemalar o'tadi
		if Array(q).any(func(i: int) -> bool: return [1, -1, W, -W].any(func(s: int) -> bool: return terrain[i + s] == WATER)):
			for i in q: terrain[i] = WATER
	_pockets()   # o'simlik o'ragan mayda bo'shliqlar to'ldiriladi
	var T := U.TILE
	rect = Rect2(-a * T, (W - a) * T / 2.0, 2 * a * T, a * T)
