class_name Relief
## Tepalikning ekrandagi balandligi (piksel), faqat ko'rinish: qoidalar `Sim.height` ni o'zi biladi.
## Ikkala cheti ham tik: orqasidagi yer va obyektning pasti haqiqatan yopiladi (foydalanuvchi qarori). Obyektning yopilgan qismini
## `hide_y` topadi, `WorldView._cut` uni jamoa rangida chizadi. Yer va tuman shaderi shu jadvalni o'qiydi (`data`).

const LIFT := 36.0   # bir daraja
const K := 4         # katakka to'g'ri keladigan nuqtalar
const STEP := 32.0 / K

var S_id := 0
var W := 0
var H := 0
var flat := true                      # xaritada balandlik yo'q
var top := 0.0
var low := 0.0
var data := PackedFloat32Array()      # [999 (band emas), daraja] juftlari
var deep := PackedByteArray()         # atrofi (3 katak) bir xil: tez javob
var shade := PackedByteArray()        # oldida (ekranda pastda) balandroq yer bor katak
var level := PackedFloat32Array()     # katak darajasi, piksel
var slope := PackedByteArray()        # TerrainView._slope
var full := PackedByteArray()         # bitta katakli qiyalik (kampaniya)
var deck := {}                        # ko'prik katagi -> yo'lining balandligi

## Xarita chetidan tashqaridagi katak -> eng yaqin haqiqiy katak: ko'tarilgan tepalik ostida chetda qora joy qolmasin
var rim := {}
func _find_rim(S: Sim) -> void:
	var line := []
	for y in range(1, H - 1): for x in range(1, W - 1):
		var i := y * W + x
		if S.terrain[i] == U.Ter.EDGE and (S.terrain[i - 1] != 5 or S.terrain[i + 1] != 5 or S.terrain[i - W] != 5 or S.terrain[i + W] != 5): line.append(i)
	for step in 4:
		var next := []
		for i: int in line:
			if rim.has(i): continue
			for d: int in [1, -1, W, -W, W + 1, -W - 1]:
				var j := i + d
				if j < 0 or j >= W * H: continue
				if S.terrain[j] != U.Ter.EDGE or rim.has(j) and not next.has(j):
					rim[i] = rim.get(j, j)
					break
			if rim.has(i): next.append(i)
		line = []
		for i: int in next: for d: int in [1, -1, W, -W]:
			var j := i + d
			if j >= 0 and j < W * H and S.terrain[j] == U.Ter.EDGE and not rim.has(j): line.append(j)

static func of(S: Sim) -> Relief:
	if S.has_meta("relief"): return S.get_meta("relief")
	var r := Relief.new()
	r._build(S)
	S.set_meta("relief", r)
	return r

func _build(S: Sim) -> void:
	W = S.W; H = S.H
	var n := W * H
	var t0 := Time.get_ticks_msec()
	level.resize(n)
	slope.resize(n)
	full.resize(n)
	deep.resize(n)
	_find_rim(S)
	for i in n:
		var j: int = rim.get(i, i) if S.terrain[i] == U.Ter.EDGE else i
		level[i] = (S.height[j] - int(S.terrain[j] == U.Ter.CHASM)) * LIFT   # jarlik bir daraja chuqur
		if level[i] != 0: flat = false
		top = maxf(top, level[i])
		low = minf(low, level[i])
	if flat: return
	for y in H: for x in W:
		var i := y * W + x
		if not S.ramp[i]: continue
		slope[i] = TerrainView._slope(S, x, y)
		full[i] = int(S.gen == 1)
	# avval qator, keyin ustun bo'yicha: 3 katak atrofida boshqa daraja bormi
	var row := PackedByteArray()
	row.resize(n)
	for y in H:
		var run := 0
		for x in W:
			var i := y * W + x
			run = run + 1 if x > 0 and level[i] == level[i - 1] and not S.ramp[i] and not S.ramp[i - 1] else 1
			if run >= 7: row[i - 3] = 1
	for x in W:
		var run := 0
		for y in H:
			var i := y * W + x
			run = run + 1 if row[i] and y > 0 and row[i - W] and level[i] == level[i - W] else 1
			if run >= 7 and row[i]: deep[i - 3 * W] = 1
	# yuzasi: katak darajasi yoki qiyalik. Avval hammasi birdan (rasm sifatida kattalashtirib), keyin faqat jar atrofi
	var w := W * K
	var base := PackedFloat32Array()
	base.resize(n * 2)
	for i in n:
		base[i * 2] = 999
		base[i * 2 + 1] = level[i]
	var im := Image.create_from_data(W, H, false, Image.FORMAT_RGF, base.to_byte_array())
	im.resize(w, H * K, Image.INTERPOLATE_NEAREST)
	data = im.get_data().to_float32_array()
	var near := []   # har qatordagi jar yoki qiyalik yaqinidagi kataklar
	for y in H:
		var l := PackedInt32Array()
		for x in W: if not deep[y * W + x]: l.append(x)
		near.append(l)
	for y in H: for x: int in near[y]:
		var i := y * W + x
		if slope[i]: for q in K * K: data[((y * K + q / K) * w + x * K + q % K) * 2 + 1] = _ramp(i, (q % K + 0.5) / K, (q / K + 0.5) / K)
	# tepalik orqasidagi kataklar: ulardagi obyektning pasti yopilishi mumkin
	shade.resize(n)
	for y in range(1, H - 1): for x: int in near[y]:
		var i := y * W + x
		if x < 1 or level[i] <= low or level[i - 1] >= level[i] and level[i - W] >= level[i] and level[i - W - 1] >= level[i] and not S.ramp[i]: continue
		for dy in range(-1, 4): for dx in range(-1, 4):
			if dx + dy < 1 or x < dx or y < dy or x - dx >= W or y - dy >= H: continue
			var k := i - dy * W - dx
			if level[k] < level[i] or S.ramp[k]: shade[k] = 1
	for e in S.entities: if e.kind == "bridge": add_deck(e)
	if OS.has_environment("RELIEF"): print("RELIEF ", Time.get_ticks_msec() - t0, " ms")

## Ko'prik yo'li: ikki qirg'og'ining balandi
func add_deck(e: Ent) -> void:
	if flat: return
	var a := Vector2i(e.tx - 1, e.ty + e.h / 2) if e.w >= e.h else Vector2i(e.tx + e.w / 2, e.ty - 1)
	var b := Vector2i(e.tx + e.w, a.y) if e.w >= e.h else Vector2i(a.x, e.ty + e.h)
	var z := low
	for q: Vector2i in [a, b]: if q.x >= 0 and q.y >= 0 and q.x < W and q.y < H: z = maxf(z, level[q.y * W + q.x])
	for y in range(e.ty, e.ty + int(e.h)): for x in range(e.tx, e.tx + int(e.w)): deck[y * W + x] = z

func _ramp(i: int, fx: float, fy: float) -> float:
	var k := (slope[i] - 1) % 4
	var q: float = [fx, 1 - fx, fy, 1 - fy][k]
	if full[i]: return level[i] + q * LIFT
	return level[i] + (q * 0.5 if slope[i] < 5 else q * 0.5 - 0.5) * LIFT

## Yerdagi nuqtaning ekrandagi balandligi
func at(x: float, y: float) -> float:
	return px(x, y) / U.KZ

func px(x: float, y: float) -> float:
	if flat: return 0.0
	var j := (int(y) >> 5) * W + (int(x) >> 5)   # tekis joy (ko'pchiligi): tez javob
	if j >= 0 and j < deep.size() and deep[j]: return level[j]
	var cx := clampi(floori(x / 32.0), 0, W - 1)
	var cy := clampi(floori(y / 32.0), 0, H - 1)
	var i := cy * W + cx
	return level[i] if slope[i] == 0 else _ramp(i, clampf(x / 32.0 - cx, 0, 1), clampf(y / 32.0 - cy, 0, 1))

## Ekrandagi nuqtada ko'rinib turgan yer (jar devorida — labi)
func back(s: Vector2) -> Vector2:
	var w := U.to_world(s)
	if flat: return w
	var z := top
	while z > low:
		if px(w.x + z / (2 * U.KY), w.y + z / (2 * U.KY)) >= z - 0.5: break
		z -= 1.0
	return w + Vector2(z, z) / (2 * U.KY)

# ---------- Tepalik nimani yopadi ----------
# Yer rasmida chegara egilgan (terrain.gdshader `warp`, `cut`): shu hisob bu yerda ham takrorlanadi, aks holda obyekt qirradan chiqib turadi.
const COL := 4     # ekran ustuni, piksel
const SEG := 64.0  # x + y bo'yicha bo'lak: qirralari birinchi so'ralganda topilib, saqlanadi
var _tiles := PackedFloat32Array()
var _cuts := PackedFloat32Array()
var _noise := PackedFloat32Array()
var _single := false
var _rims := {}
var _hid := {}

func bind(got: Dictionary, single: bool) -> void:
	if flat: return
	_tiles = got.data.to_float32_array()
	_cuts = got.cuts.to_float32_array()
	_noise = got.noise.to_float32_array()
	_single = single
	_rims.clear()
	_hid.clear()

func _wave(u: float, v: float, c: int) -> float:
	u = fposmod(u, 1.0) * 256 - 0.5
	v = fposmod(v, 1.0) * 256 - 0.5
	var x := floori(u)
	var y := floori(v)
	var a := lerpf(_noise[((y & 255) * 256 + (x & 255)) * 4 + c], _noise[((y & 255) * 256 + (x + 1 & 255)) * 4 + c], u - x)
	return lerpf(a, lerpf(_noise[((y + 1 & 255) * 256 + (x & 255)) * 4 + c], _noise[((y + 1 & 255) * 256 + (x + 1 & 255)) * 4 + c], u - x), v - y)

## Shaderdagi `lift_at`: nuqtaning rasmdagi balandligi
func _drawn(x: float, y: float) -> float:
	var cx := clampi(floori(x / 32), 0, W - 1)
	var cy := clampi(floori(y / 32), 0, H - 1)
	var c := (cy * W + cx) * 4
	var h := _tiles[c + 1]
	var a := _tiles[c + 3]
	if int(_tiles[c + 2]) & 1: return (h + 2 if h < -1.5 else h) * LIFT
	if a > 0.5:
		var q: float = [x / 32 - cx, 1 - x / 32 + cx, y / 32 - cy, 1 - y / 32 + cy][(int(a + 0.5) - 1) % 4]
		return (h + (q - 0.5 if _single else q * 0.5 - (0.0 if a > 4.5 else 0.5))) * LIFT
	var k := 1.0
	for j in 9:
		var ex := cx + j % 3 - 1
		var ey := cy + j / 3 - 1
		if ex < 0 or ey < 0 or ex >= W or ey >= H: continue
		var o := (ey * W + ex) * 4
		var gap := _tiles[o] > 5.5 and _tiles[o] < 6.5
		if _tiles[o + 3] > 0.5 or gap:
			k = minf(k, lerpf(0.65 if gap else 0.0, 1.0, smoothstep(1.0, 28.0, maxf(maxf(ex * 32 - x, x - (ex + 1) * 32), maxf(ey * 32 - y, y - (ey + 1) * 32)))))
	var px_ := x / 900
	var py := y / 900
	var qx := y / 760 + 0.31
	var qy := x / 760 + 0.31
	x += ((_wave(px_, py, 1) - 0.5) * 27 + (_wave(px_, py, 2) - 0.5) * 6) * k
	y += ((_wave(qx, qy, 1) - 0.5) * 27 + (_wave(qx, qy, 2) - 0.5) * 6) * k
	var gx := x / 16
	var gy := y / 16
	var t := (clampi(floori(gy), 0, H * 2 - 1) * W * 2 + clampi(floori(gx), 0, W * 2 - 1)) * 4
	h = _cuts[t + 1] if absf(fposmod(gx * 0.5, 1) - 0.5) + absf(fposmod(gy * 0.5, 1) - 0.5) > 0.5 else _cuts[t + 3]
	return (h + 2 if h < -1.5 else h) * LIFT

## Ekran ustunidagi ko'tarilish joylari: [x + y, balandligi] juftlari
func _rim(col: int, seg: int) -> PackedFloat32Array:
	var key := col * 65536 + seg
	if _rims.has(key): return _rims[key]
	var u := (col + 0.5) * COL
	var out := PackedFloat32Array()
	var was := _drawn((seg * SEG + u) / 2, (seg * SEG - u) / 2)
	for j in 8:
		var s := seg * SEG + (j + 1) * 8.0
		var h := _drawn((s + u) / 2, (s - u) / 2)
		if h > was + 3:
			var lo := s - 8
			var hi := s
			for q in 3:
				var m := (lo + hi) / 2
				if _drawn((m + u) / 2, (m - u) / 2) > was + 3: hi = m
				else: lo = m
			out.append(hi)
			out.append(h)
		was = h
	_rims[key] = out
	return out

## u ustunida, x + y = s chuqurlikda, z balandlikda (piksel) turgan narsaning ekranda qaysi y dan pasti yopiq (INF — ochiq)
func hide_y(u: float, s: float, z: float) -> float:
	if _tiles.is_empty(): return INF
	var col := floori(u / COL)
	var key := Vector3i(col, int(s), int(z))
	if _hid.has(key): return _hid[key]
	if _hid.size() > 30000: _hid.clear()
	var got := INF
	var h := _drawn((s + u) / 2, (s - u) / 2)   # ustunning o'zi shu chuqurlikda allaqachon tepalik ustida
	if h > z + 6: got = s * U.KY - h
	for seg in range(floori(s / SEG), floori((s + 150) / SEG) + 1):
		var r := _rim(col, seg)
		for j in range(0, r.size(), 2):
			if r[j] > s and r[j + 1] > z + 6: got = minf(got, r[j] * U.KY - r[j + 1])
	_hid[key] = got
	return got

func shaded(i: int) -> bool:
	return not flat and i >= 0 and i < shade.size() and shade[i] == 1

## Yerdagi nuqta tepalik ortida, ko'rinmaydi
func hidden(x: float, y: float) -> bool:
	if not shaded((int(y) >> 5) * W + (int(x) >> 5)): return false
	var z := px(x, y)
	return hide_y(x - y, x + y, z) < (x + y) * U.KY - z

func texture() -> ImageTexture:
	if flat: return ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGF))
	return ImageTexture.create_from_image(Image.create_from_data(W * K, H * K, false, Image.FORMAT_RGF, data.to_byte_array()))
