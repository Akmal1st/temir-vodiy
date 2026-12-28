class_name MapGen4
extends MapGen2
## "Marjon orollar" (Sim.gen = 7). Ochiq dengizdagi orollar, 180° simmetrik:
##  - har baza o'z orolida, ikkita oddiy kon bilan; o'rtada katta orol (kengida lagunasi bor), qolganlarida boy konlar;
##  - hamma orol qum yo'laklar bilan bog'langan (yopiq halqa yo'q: dengiz bitta bo'lib qoladi, kemalar hamma bazaga yetadi);
##  - bazaning ikkinchi yo'li ko'prikli: qum yo'lak o'rtasidan kesilgan. Ko'prik buzilsa, u yerdan kemalar o'tadi.
## Marjonlar faqat ko'rinish (terrain.gdshader `coral`).

const SEATS := {
	2: [[-1, 0.75]], 4: [[-1, 1], [-1, -1]], 6: [[-1, 0], [-0.62, -1], [0.62, -1]], 8: [[-1, 0], [-1, -1], [0, -1], [1, -1]]}
const BAR := 2.7        # qum yo'lakning yarim eni
const SPAN := 4         # ko'prik uzunligi: o'rtasi chuqur suv, yirik kema ham sig'adi
var isles: Array[Array] = []   # [x, y, radius]; juftining raqami `pair` da
var pair := PackedInt32Array()
var links: Array[Array] = []   # [i, j, ko'prikmi, egri chiziq nuqtalari]
var _d := PackedFloat32Array() # qirg'oqqacha masofa: manfiysi quruqlik
var _bar := PackedByteArray()
var peaks: Array[Vector2i] = []   # tepalikli orollar markazi (birinchi yarmi)

var home_n := 0

## Nosimmetrik xaritada baza orolining siljishi
func _drift(q: Vector2, r: float, far: float) -> Vector2:
	var best := q
	var bs := -INF
	for tries in 60:   # birinchisi — siljimagan joy
		var p := q + (Vector2(R.next() * 2 - 1, R.next() * 2 - 1) * clampf(size * 0.09, 4.0, 13.0) if tries else Vector2.ZERO)
		if maxf(absf(p.x), absf(p.y)) > far: continue
		var c := _pt(p.x / (size / 2.0), p.y / (size / 2.0))
		var gap := INF   # orollar orasidagi suv va bazalar orasidagi masofadan ortgani
		for o in isles: gap = minf(gap, minf(U.hyp(o[0] - c[0], o[1] - c[1]) - o[2] - r - 8.5, U.hyp(o[0] - c[0], o[1] - c[1]) - 31))
		if gap >= 0 and tries: return p
		if gap > bs:
			bs = gap
			best = p
	return best

## Hamma baza orolining markazi (nosimmetrik): bittasi yomon tushsa, hammasi qayta tanlanadi, bo'lmasa siljimagan joylar olinadi
func _scatter(r: float, far: float) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for q: Array in _all_spots(SEATS[slots]): spots.append(Vector2(q[0], q[1]) * far)
	for tries in 12:
		var got: Array[Vector2] = []
		var near := INF
		for q in spots:
			var p := _drift(q, r, far)
			var c := _pt(p.x / (size / 2.0), p.y / (size / 2.0))
			for o in isles: near = minf(near, U.hyp(o[0] - c[0], o[1] - c[1]))
			isles.append([c[0], c[1], r])
			got.append(p)
		isles.clear()
		if near >= 30: return got
	return spots

const MARGIN := 5.5     # orol bilan xarita cheti orasida kema o'tadi

## Baza orolining radiusi: qo'shni bazalar orasida ham dengiz qolsin
static func reach_of(n: int, seats_: int) -> float:
	var r := clampf(n * 0.17, 12.5, 16.0)
	while r > 11.0:
		var far := n / 2.0 - r - MARGIN
		var near := INF
		var all: Array[Vector2] = []
		for q: Array in SEATS[seats_]: all.append_array([Vector2(q[0], q[1]) * far, Vector2(q[0], q[1]) * -far])
		for i in all.size(): for j in i: near = minf(near, all[i].distance_to(all[j]))
		if near - 2 * r >= 9: break
		r -= 0.5
	return r

## Dengiz bitta bo'lakmi (o'rtadagi laguna hisobga olinmaydi)
func one_sea() -> bool:
	var seen := PackedByteArray()
	seen.resize(N)
	var big := 0
	for s in N:
		if seen[s] or terrain[s] != WATER: continue
		var q := PackedInt32Array([s])
		seen[s] = 1
		var k := 0
		while k < q.size():
			for d: int in [1, -1, W, -W]:
				var j := _near(q[k], d)
				if j < 0 or seen[j] or terrain[j] != WATER: continue
				seen[j] = 1
				q.append(j)
			k += 1
		big += int(U.hyp(s % W - isles[slots][0], s / W - isles[slots][1]) > float(isles[slots][2]) * 0.5)
	return big == 1

func _blank() -> void:
	terrain.fill(GRASS); height.fill(0); ramp.fill(0); ore.fill(0); ice.fill(0)
	bridges = []
	for y in H: for x in W: if absi(x - y) > a or absi(x + y - (W - 1)) > a: terrain[y * W + x] = EDGE

func _put(q: Vector2, r: float) -> int:
	var c := _pt(q.x / (size / 2.0), q.y / (size / 2.0))
	var p := Vector2i(U.jround(c[0]), U.jround(c[1]))
	var m := _twin(p)
	isles.append([p.x, p.y, r])
	if p == m:
		pair.append(isles.size() - 1)
		return isles.size() - 1
	isles.append([m.x, m.y, r])
	pair.append(isles.size() - 1)
	pair.append(isles.size() - 2)
	return isles.size() - 2

func _gap(i: int, j: int) -> float:
	return U.hyp(isles[i][0] - isles[j][0], isles[i][1] - isles[j][1]) - isles[i][2] - isles[j][2]

func _generate(relief: bool) -> void:
	land = 4
	var half := size / 2.0
	var r := reach_of(size, slots)
	var far := half - r - MARGIN
	var fields: Array[Array] = []
	for attempt in 12:
		isles.clear(); pair.clear(); links.clear(); fields.clear(); peaks.clear()
		starts = []
		var second: Array[Vector2i] = []
		var spots: Array[Vector2] = []
		if lop: spots = _scatter(r, far)
		else: for q: Array in SEATS[slots]: spots.append(Vector2(q[0], q[1]) * far)
		for q in spots:
			var k := _put(q, r)
			var s := Vector2i(isles[k][0], isles[k][1])
			starts.append(s)
			second.append(_twin(s))
			# konlar bazaning markazga qaragan yonida, hamma bazada bir xil
			var turn := (Vector2(a, a) - Vector2(s)).angle()
			var side := -1.0 if lop and R.next() < 0.5 else 1.0
			if lop: turn += (R.next() - 0.5) * 0.5
			for f: Array in [[8.5, 0.55, 3.0], [9.0, -0.75, 2.5]]:
				var at := s + Vector2i((Vector2.from_angle(turn + f[1] * side) * f[0]).round())
				fields.append([at.x, at.y, f[2], false])
		if not lop: starts.append_array(second)
		var homes := fields.size()
		_islands(fields, half)
		_connect()
		# ko'prik sig'magan yo'lak olib tashlanadi va yer qayta chiziladi: kesilmay qolsa, dengizni bo'lib qo'yadi
		for again in 6:
			_blank()
			_shape(relief, fields)
			if relief:
				_ramps()
				_join()
			if _spans(): break
		var seen: PackedByteArray = _reach(_at(starts[0]))[1]
		home_n = homes
		if starts.all(func(s: Vector2i) -> bool: return seen[_at(s)] == 1) and fields.all(func(f: Array) -> bool: return seen[f[1] * W + f[0]] == 1) and one_sea(): break
	wells = PackedInt32Array()
	for f in fields:
		var w: int = f[1] * W + f[0]
		wells.append(w)
		if _mir(w) != w: wells.append(_mir(w))
		_field_ore(f)
	if lop: _even(fields.slice(0, home_n))
	_plants(fields)
	_grove(fields)
	for i in N: if _bar[i] and terrain[i] != WATER and terrain[i] != EDGE: terrain[i] = SAND
	_open_ways()
	_trim()
	_untouch()
	var T := U.TILE
	rect = Rect2(-a * T, (W - a) * T / 2.0, 2 * a * T, a * T)

## O'rtadagi orol va boy konli orolchalar: bo'sh joyga, bir-biridan kema o'tadigan oraliqda
func _islands(fields: Array[Array], half: float) -> void:
	var mid := clampf(size * 0.13, 8.0, 17.0)
	for s in starts: mid = minf(mid, U.hyp(s.x - a, s.y - a) - reach_of(size, slots) - 5.0)
	var core := Vector2(a, a)
	if lop:   # o'rtadagi orol ham markazdan chetda
		mid -= 1.5
		_put(Vector2(R.next() - 0.5, R.next() - 0.5) * size * 0.1, mid)
		core = Vector2(isles[-1][0], isles[-1][1])
	else: _put(Vector2.ZERO, mid)
	var turn := (Vector2(a, a) - Vector2(starts[0])).angle() + PI / 2
	var off := Vector2i((Vector2.from_angle(turn) * mid * (0.64 if mid >= 14 else 0.5)).round())
	fields.append([int(core.x) + off.x, int(core.y) + off.y, 3.0 if mid < 11 else 3.5, true])
	var want := clampi(size * size / 3400, 2, 9)
	var high := 0 if size < 112 else 1 if size < 150 else 2   # tepalikli kattaroq orollar
	var near := PackedInt32Array()   # har bazaning yonidagi orolchalar: nosimmetrik xaritada navbat bilan
	near.resize(slots)
	if lop:
		want = maxi(want * 2, slots)
		high *= 2
	for tries in (1100 if lop else 500):
		if want <= 0: return
		var r := 12.0 if high > 0 and tries < 250 else (5.5 if tries > 600 else 6.5) + R.next() * (1.5 if tries > 600 else 3.0)
		var lim := half - r - 4.0
		var q := Vector2((R.next() * 2 - 1) * lim, (R.next() * 2 - 1) * lim)
		var c := _pt(q.x / half, q.y / half)
		var m := _twin(Vector2i(U.jround(c[0]), U.jround(c[1])))
		if not lop and U.hyp(c[0] - m.x, c[1] - m.y) < r * 2 + 7: continue
		var own := _nearest(Vector2i(m)) if lop else 0
		if lop and tries < 850 and near[own] > Array(near).min(): continue
		var gap := 6.0 if tries < 300 else 4.0
		if isles.any(func(o: Array) -> bool: return U.hyp(o[0] - c[0], o[1] - c[1]) < o[2] + r + gap): continue
		var k := _put(q, r)
		near[own] += 1
		if r == 12.0:
			# tepalik blok o'rtasida, kon uning markazga qaragan tomonida
			peaks.append(Vector2i(isles[k][0], isles[k][1]))
			var to := (Vector2(a, a) - Vector2(isles[k][0], isles[k][1])).normalized() * 9.5
			fields.append([U.jround(isles[k][0] + to.x), U.jround(isles[k][1] + to.y), 2.5, true])
			high -= 1
		else: fields.append([isles[k][0], isles[k][1], 3.0, true])
		want -= 1

# ---------- Yo'laklar ----------
## Yo'lak boshqa orol yoki yo'lakni kesib o'tmasin
func _clear(i: int, j: int) -> bool:
	var p := Vector2(isles[i][0], isles[i][1])
	var q := Vector2(isles[j][0], isles[j][1])
	for k in isles.size():
		if k == i or k == j: continue
		var c := Vector2(isles[k][0], isles[k][1])
		if Geometry2D.get_closest_point_to_segment(c, p, q).distance_to(c) < isles[k][2] + 4.5: return false
	for l in links:
		if l[0] in [i, j] or l[1] in [i, j]: continue
		if Geometry2D.segment_intersects_segment(p, q, Vector2(isles[l[0]][0], isles[l[0]][1]), Vector2(isles[l[1]][0], isles[l[1]][1])) != null: return false
	return true

func _connect() -> void:
	var n := isles.size()
	var all: Array[Array] = []
	for i in n: for j in range(i + 1, n): all.append([_gap(i, j), i, j])
	all.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0] or p[0] == q[0] and p[1] * n + p[2] < q[1] * n + q[2])
	var comp: Array = range(n)
	var join := func(i: int, j: int) -> void:
		var x: int = comp[i]
		var y: int = comp[j]
		for k in n: if comp[k] == y: comp[k] = x
	for strict: bool in [true, false]:
		for e in all:
			var i: int = e[1]
			var j: int = e[2]
			# aksi bilan birga halqa hosil qiladigan yo'l olinmaydi: ikkala yarmi markaziy orol orqali tutashadi
			if comp[i] == comp[j] or comp[pair[i]] == comp[j] and pair[i] != i and pair[j] != j or strict and not _clear(i, j): continue
			_link(i, j, false)
			join.call(i, j)
			if pair[i] != i or pair[j] != j:
				_link(pair[i], pair[j], false)
				join.call(pair[i], pair[j])
	# bazaning ikkinchi yo'li: ko'prikli
	for b in slots:
		if links.filter(func(l: Array) -> bool: return l[0] == b or l[1] == b).size() > 1: continue
		for e in all:
			if e[1] != b and e[2] != b or e[0] < 9.5: continue
			if links.any(func(l: Array) -> bool: return l[0] == e[1] and l[1] == e[2] or l[0] == e[2] and l[1] == e[1]) or not _clear(e[1], e[2]): continue
			_link(e[1], e[2], true)
			if pair[e[1]] != e[2]: _link(pair[e[1]], pair[e[2]], true)
			break

## Egri qum yo'lak. Ko'prikligi o'rtada xarita o'qi bo'ylab to'g'ri: ko'prik qiya turmaydi
func _link(i: int, j: int, span: bool) -> void:
	var p := Vector2(isles[i][0], isles[i][1])
	var q := Vector2(isles[j][0], isles[j][1])
	var dir := (q - p).normalized()
	p += dir * (isles[i][2] - 3)
	q -= dir * (isles[j][2] - 3)
	var pts := PackedVector2Array()
	if span:
		var c := ((p + q) / 2).round()
		var ax := Vector2(signf(dir.x), 0) if absf(dir.x) >= absf(dir.y) else Vector2(0, signf(dir.y))
		pts = [p, c - ax * 3.5, c + ax * 3.5, q]
	else:
		# aksi ham xuddi shu shaklda chiqsin: egilish tomoni kattaroq raqamli uchdan emas, yo'nalishdan olinadi
		var bend := (U.hash2(mini(i, pair[i]), mini(j, pair[j]), size) - 0.5) * minf(9, p.distance_to(q) * 0.5)
		var c := (p + q) / 2 + dir.orthogonal() * bend
		for k in 7: pts.append(p.lerp(c, k / 6.0).lerp(c.lerp(q, k / 6.0), k / 6.0))
	links.append([i, j, span, pts])

## Ko'prikli yo'laklarning o'rtasi kesiladi, ustiga ko'prik qo'yiladi
func _spans() -> bool:
	for l in links:
		if not l[2]: continue
		var u: Vector2 = l[3][1]
		var v: Vector2 = l[3][2]
		var flat := absf(v.x - u.x) > absf(v.y - u.y)
		var o := Vector2i(((u + v) / 2).round())
		if bridges.any(func(b: PackedInt32Array) -> bool: return U.hyp(b[0] % W - o.x, b[0] / W - o.y) < 6): continue
		var s1 := Vector2i(1, 0) if flat else Vector2i(0, 1)
		var t1 := Vector2i(s1.y, s1.x)
		var good := true
		var cut: Array[int] = []
		var deck := PackedInt32Array()
		for s in range(-1, SPAN - 1):
			for side: int in [-1, 1]:
				var t := 0 if side == 1 else -1
				while terrain[_at(o + s1 * s + t1 * t)] < 2:
					cut.append(_at(o + s1 * s + t1 * t))
					t += side
					if absi(t) > 6:
						good = false
						break
			for t in range(-1, 2): deck.append(_at(o + s1 * s + t1 * t))
		for t in range(-1, 2):
			for s: int in [-2, SPAN - 1]:
				var i := _at(o + s1 * s + t1 * t)
				if terrain[i] >= 2 or height[i] != 0 or ramp[i]: good = false
		for i in cut: if height[i] != 0 or ramp[i]: good = false
		if not good or cut.size() < SPAN * 3:
			links = links.filter(func(q: Array) -> bool: return q != l and not (q[2] and pair[q[0]] in [l[0], l[1]] and pair[q[1]] in [l[0], l[1]]))
			return false
		for i in cut: _set_t(i, WATER)
		for i in deck: _set_t(i, WATER)
		if lop:
			deck.sort()
			bridges.append(deck)
			continue
		var twin := PackedInt32Array()
		for i in deck: twin.append(_mir(i))
		deck.sort()
		twin.sort()
		bridges.append(deck)
		bridges.append(twin)
	return true

# ---------- Relyef ----------
func _shape(relief: bool, fields: Array[Array]) -> void:
	_d.resize(N)
	_d.fill(99.0)
	_bar.resize(N)
	_bar.fill(0)
	var blob := func(c: Vector2, r: float) -> void:
		for y in range(maxi(0, int(c.y - r - 5)), mini(H, int(c.y + r + 6))):
			for x in range(maxi(0, int(c.x - r - 5)), mini(W, int(c.x + r + 6))): _d[y * W + x] = minf(_d[y * W + x], U.hyp(x - c.x, y - c.y) - r)
	for i in isles: blob.call(Vector2(i[0], i[1]), i[2])
	for f in fields: for c: Vector2i in [Vector2i(f[0], f[1]), _twin(Vector2i(f[0], f[1]))]: blob.call(Vector2(c), f[2] + 2.5)
	# qirg'oq notekis: shovqin ham o'z aksiga teng
	var n1 := _fbm(9)
	var n2 := _fbm(5)
	for i in N: if _d[i] < 90: _d[i] += ((n1[i] + n1[_mir(i)]) / 2 - 0.5) * (6.5 if lop else 9.0) + ((n2[i] + n2[_mir(i)]) / 2 - 0.5) * 3.0
	for l in links:
		var pts: PackedVector2Array = l[3]
		var lo := pts[0]
		var hi := pts[0]
		for p in pts:
			lo = lo.min(p)
			hi = hi.max(p)
		for y in range(maxi(0, int(lo.y) - 4), mini(H, int(hi.y) + 5)):
			for x in range(maxi(0, int(lo.x) - 4), mini(W, int(hi.x) + 5)):
				var p := Vector2(x, y)
				var best := INF
				for k in pts.size() - 1: best = minf(best, Geometry2D.get_closest_point_to_segment(p, pts[k], pts[k + 1]).distance_to(p))
				if best > BAR: continue
				for i: int in [y * W + x, _mir(y * W + x)]:
					if _d[i] > -1.0: _bar[i] = 1
					_d[i] = minf(_d[i], best - BAR)
	# o'rtadagi katta orolning lagunasi
	var core: float = isles[slots][2]
	var hole := core * 0.3 if core >= 14 else 0.0
	for s in starts: for y in range(-7, 8): for x in range(-7, 8): _d[_at(s + Vector2i(x, y))] = -5.0
	for i in N:
		if terrain[i] == EDGE: continue
		if _d[i] > 0 or absf(i % W - i / W) > a - 2 or absi(i % W + i / W - W + 1) > a - 2 or hole and U.hyp(i % W - isles[slots][0], i / W - isles[slots][1]) < hole: terrain[i] = WATER
	_clean()
	if relief: _hills(fields)
	for i in N:
		if terrain[i] != GRASS: continue
		if _shore(i): terrain[i] = SAND
		elif _d[i] > -2.6 and height[i] == 0: terrain[i] = SAND

## Ingichka tishlar, uzilgan parchalar va mayda ko'lmaklar yo'qotiladi
func _clean() -> void:
	for pass_ in 3:
		var flip := PackedInt32Array()
		for i in N:
			if terrain[i] == EDGE or i < W or i >= N - W: continue
			var wet := 0
			for d: int in [1, -1, W, -W]: wet += int(terrain[i + d] == WATER or terrain[i + d] == EDGE)
			if terrain[i] == WATER and wet <= 1 or terrain[i] != WATER and wet >= 3: flip.append(i)
		if flip.is_empty(): break
		for i in flip: terrain[i] = GRASS if terrain[i] == WATER else WATER
	var seen := PackedByteArray()
	seen.resize(N)
	var home: PackedByteArray = _reach(_at(starts[0]))[1]
	for s in N:
		if seen[s] or terrain[s] == EDGE: continue
		var t := terrain[s]
		var q := PackedInt32Array([s])
		seen[s] = 1
		var k := 0
		while k < q.size():
			for d: int in [1, -1, W, -W]:
				var j := _near(q[k], d)
				if j < 0 or seen[j] or terrain[j] != t: continue
				seen[j] = 1
				q.append(j)
			k += 1
		if t == WATER and q.size() < 20: for i in q: terrain[i] = GRASS
		elif t != WATER and not home[s] and not home[_mir(s)]: for i in q: terrain[i] = WATER

## Tepaliklar faqat orol ichida: suv, baza va konlardan nari
func _hills(fields: Array[Array]) -> void:
	var k := _k(B)
	var m := 2 * k + 1
	var lock := PackedInt32Array()
	lock.resize(m * m)
	for i in m * m:
		var c := Vector2i(a + (i % m - k) * B, a + (i / m - k) * B)
		for y in range(-4, 5):
			for x in range(-4, 5):
				var p := c + Vector2i(x, y)
				if p.x < 0 or p.y < 0 or p.x >= W or p.y >= H or terrain[_at(p)] >= 2 or _bar[_at(p)]: lock[i] = 1
		for s in starts: if U.hyp(c.x - s.x, c.y - s.y) < 10.5: lock[i] = 1
		for f in fields: for o: Vector2i in [Vector2i(f[0], f[1]), _twin(Vector2i(f[0], f[1]))]:
			if U.hyp(maxf(0, absf(c.x - o.x) - 2), maxf(0, absf(c.y - o.y) - 2)) <= f[2] + 0.5: lock[i] = 1
	var en := _coarse(B, 12)
	var lv := PackedInt32Array()
	lv.resize(m * m)
	var cut := _cut(en, B, 0.7)
	for i in m * m: lv[i] = int(lock[i] == 0 and en[i] >= cut)
	for p in peaks:   # tepalikli orolda 2x2 blok
		var o := Vector2i(roundi((p.x - a) / float(B)), roundi((p.y - a) / float(B))) + Vector2i(k, k)
		for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var c := o + d - Vector2i(int(p.x - a < (o.x - k) * B), int(p.y - a < (o.y - k) * B))
			var i := c.y * m + c.x
			lv[i] = 1
			lv[_mirb(i, m)] = 1
	lv = _solid(lv, m)
	_no_touch(lv, m, lock)
	for i in N: if terrain[i] < 2 and not _shore(i): height[i] = _smooth(lv, B, i % W, i / W, 1)

## Palmazorlar: qirg'oqdan sal ichkarida to'p-to'p, baza va konlar atrofi ochiq
func _grove(fields: Array[Array]) -> void:
	var g := _fbm(6)
	for i in (N if lop else N / 2 + 1):
		if terrain[i] >= 2 or _bar[i] or ore[i] > 0 or _shore(i) or _edge_near(i): continue
		var p := Vector2i(i % W, i / W)
		if (g[i] + g[_mir(i)]) / 2 < (0.56 if lop else 0.52) or U.hash2(p.x, p.y, size + 5) > 0.72: continue
		if starts.any(func(s: Vector2i) -> bool: return U.hyp(s.x - p.x, s.y - p.y) < 9): continue
		if fields.any(func(f: Array) -> bool: return U.hyp(f[0] - p.x, f[1] - p.y) < f[2] + 2 or U.hyp(_twin(p).x - f[0], _twin(p).y - f[1]) < f[2] + 2): continue
		_set_t(i, TREE)
