class_name RoadNet
## Tuproq yo'llar tarmog'i: bazalar, ko'priklar, neytral binolar va bazaga yaqin konlarni bog'laydi.
## Faqat ko'rinish: Sim ga tegmaydi, saqlanmaydi, yurish tezligiga ta'sir qilmaydi. Boshqa oqimda hisoblanadi (TerrainView.prepare).
## Natija: katakka K x K nuqtali jadval, qiymati yo'l o'qigacha masofa (0 — o'qi, 255 — FAR va undan uzoq).

const T := 32
const K := 4
const FAR := 40.0

static func field(S: Sim) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(S.W * S.H * K * K)
	out.fill(255)
	if S.gen >= 100: return out   # tayyor xaritaning yo'llari o'zida (SAND kataklari)
	for r in routes(S): _stamp(S, out, _smooth(S, r))
	for q: Array in S.sites:   # shaharcha: maydon va katta ko'cha to'g'ri chiziqli
		if q[0] == "square": _fill(S, out, Rect2(q[1], q[2], q[3], q[4]))
		elif q[0] == "street": _stamp(S, out, _middle(q))
	return out

## Yo'llar: har biri kataklar ro'yxati
static func routes(S: Sim) -> Array[PackedVector2Array]:
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, S.W, S.H)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	for y in S.H: for x in S.W:
		var at := Vector2i(x, y)
		if _shut(S, x, y): g.set_point_solid(at)
		else: g.set_point_weight_scale(at, 1.0 + 1.6 * U.hash2(x / 5, y / 5, 401) + 0.5 * U.hash2(x, y, 402))   # sal egri-bugri yursin
	for q: Array in S.sites: if q[0] == "street":
		for y in range(q[2], q[2] + q[4]): for x in range(q[1], q[1] + q[3]):
			if g.is_in_bounds(x, y) and not g.is_point_solid(Vector2i(x, y)): g.set_point_weight_scale(Vector2i(x, y), 0.3)
	var got: Array[PackedVector2Array] = []
	for e in _pairs(_nodes(S)):
		var a := _open(g, e[0])
		var b := _open(g, e[1])
		if a.x < 0 or b.x < 0: continue
		var p := g.get_id_path(a, b)
		if p.size() < 5: continue
		var line := PackedVector2Array()
		for c in p:
			line.append(Vector2(c))
			g.set_point_weight_scale(c, 0.45)   # keyingi yo'llar borini ishlatadi: tarmoq qo'shilib ketadi
		got.append(line)
	return got

## Yo'l o'tmaydigan katak: suv, jarlik, o'rmon, qoya va jar labi (qiyalikdan tashqari)
static func _shut(S: Sim, x: int, y: int) -> bool:
	var i := y * S.W + x
	if S.brg[i] or S.ramp[i]: return false
	if S.terrain[i] != U.Ter.GRASS and S.terrain[i] != U.Ter.SAND: return true
	for yy in range(maxi(0, y - 1), mini(S.H, y + 2)):
		for xx in range(maxi(0, x - 1), mini(S.W, x + 2)):
			var k := yy * S.W + xx
			if not S.ramp[k] and S.height[k] != S.height[i] and S.terrain[k] != U.Ter.WATER and S.terrain[k] != U.Ter.CHASM: return true
	return false

static func _nodes(S: Sim) -> Array[Vector2i]:
	var got: Array[Vector2i] = []
	for s in S.starts: got.append(Vector2i(s))
	for s in S.starts:   # uy koni
		var best := -1
		for w in S.wells:
			if best < 0 or Vector2(w % S.W, w / S.W).distance_squared_to(Vector2(s)) < Vector2(best % S.W, best / S.W).distance_squared_to(Vector2(s)): best = w
		if best >= 0: got.append(Vector2i(best % S.W, best / S.W))
	if not S.sites.is_empty():
		for q: Array in S.sites:
			if q[0] == "street": got.append(Vector2i(q[1] + q[3] / 2, q[2] + q[4] / 2))
			elif q[0] == "node": got.append(Vector2i(q[1] + q[3] / 2, q[2] + q[4]))
		return got
	for e in S.entities:   # eski saqlash
		if e.is_unit or e.owner != 2: continue
		if e.kind == "bridge" or e.def.has("point") or e.kind.begins_with("house"):
			got.append(Vector2i(e.tx + e.w / 2, e.ty + (e.h / 2 if e.kind == "bridge" else e.h)))
	return got

## Ko'chaning o'qi (dunyo nuqtalari)
static func _middle(q: Array) -> PackedVector2Array:
	var a := Vector2(q[1], q[2]) * T
	var b := a + Vector2(q[3], q[4]) * T
	var m := (a + b) / 2
	return PackedVector2Array([Vector2(a.x + T, m.y), Vector2(b.x - T, m.y)]) if q[3] > q[4] else PackedVector2Array([Vector2(m.x, a.y + T), Vector2(m.x, b.y - T)])

## Maydon: hammasi bosilgan tuproq (qiymati yo'l o'rtasidan sal chetda: g'ildirak izi chiqmaydi)
static func _fill(S: Sim, out: PackedByteArray, r: Rect2) -> void:
	for y in range(maxi(0, int(r.position.y - 1) * K), mini(S.H * K, int(r.end.y + 1) * K)):
		for x in range(maxi(0, int(r.position.x - 1) * K), mini(S.W * K, int(r.end.x + 1) * K)):
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * T / K
			var k := y * S.W * K + x
			out[k] = maxi(mini(out[k], int((9.0 + p.distance_to(p.clamp(r.position * T, r.end * T))) * 255 / FAR)), int(9.0 * 255 / FAR) if r.has_point(p / T) else 0)

## Eng kalta tarmoq (hamma tugun ulangan daraxt)
static func _pairs(n: Array[Vector2i]) -> Array:
	var got := []
	if n.size() < 2: return got
	var near := PackedInt32Array()
	var dist := PackedInt32Array()
	for q in n:
		near.append(0)
		dist.append((q - n[0]).length_squared())
	dist[0] = -1
	for k in n.size() - 1:
		var b := -1
		for i in n.size(): if dist[i] >= 0 and (b < 0 or dist[i] < dist[b]): b = i
		got.append([n[near[b]], n[b]])
		dist[b] = -1
		for i in n.size():
			var d := (n[i] - n[b]).length_squared()
			if dist[i] >= 0 and d < dist[i]:
				dist[i] = d
				near[i] = b
	return got

## Tugun yaqinidagi ochiq katak
static func _open(g: AStarGrid2D, c: Vector2i) -> Vector2i:
	for r in 5:
		for y in range(-r, r + 1): for x in range(-r, r + 1):
			var q := c + Vector2i(x, y)
			if maxi(absi(x), absi(y)) == r and g.region.has_point(q) and not g.is_point_solid(q): return q
	return Vector2i(-1, -1)

## Katak markazlaridan silliq egri chiziq (dunyo nuqtalari). Qiyalik va ko'prikda o'qi siljimaydi
static func _smooth(S: Sim, r: PackedVector2Array) -> PackedVector2Array:
	var got := PackedVector2Array()
	for i in r.size():
		var c := r[i]
		var k := int(c.y) * S.W + int(c.x)
		var sum := Vector2.ZERO
		var n := 0
		for j in range(maxi(0, i - 2), mini(r.size(), i + 3)):
			sum += r[j]
			n += 1
		got.append(((c if S.brg[k] or S.ramp[k] else sum / n) + Vector2(0.5, 0.5)) * T)
	return got

static func _stamp(S: Sim, out: PackedByteArray, line: PackedVector2Array) -> void:
	const CELL := float(T) / K
	const R := int(FAR / CELL)
	var W := S.W * K
	var H := S.H * K
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var lo := ((a.min(b) / CELL).floor() as Vector2) - Vector2(R, R)
		var hi := ((a.max(b) / CELL).ceil() as Vector2) + Vector2(R, R)
		for y in range(maxi(0, int(lo.y)), mini(H, int(hi.y))):
			for x in range(maxi(0, int(lo.x)), mini(W, int(hi.x))):
				var p := Vector2(x + 0.5, y + 0.5) * CELL
				var d := int(p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) * 255 / FAR)
				var k := y * W + x
				if d < out[k]: out[k] = d
