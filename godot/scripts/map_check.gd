class_name MapCheck
## Tasodifiy xarita jangga yaroqlimi. Generatorlar o'zgarmaydi (saqlashlar xaritani urug'dan qayta yaratadi):
## nuqsonli chiqqan urug' o'rniga boshqasi olinadi (`pick`), faqat o'yinchi urug'ni o'zi yozmagan bo'lsa.

const TRIES := 8
const FAIR := 0.75    # eng kambag'al bazaning rudasi eng boyinikidan shuncha ulushdan kam bo'lmasin
const NEAR := 16.0
const REACH := 0.7    # konlarga yo'l bo'yicha yaqinlik (nosimmetrik xarita)

## Jiddiy nuqson nomi: yetib bo'lmaydigan yer, kon, ruda, bino yoki ko'prik; bo'sh — yaroqli
static func flaw(S: Sim) -> String:
	var W := S.W
	var lab := S.path.regions(0)
	var s := S.starts[0]
	var h := S.path.nearest_free(s.x, s.y + 3, s.x, s.y + 3, 6)
	if h.x < 0: return "baza"
	var home := lab[h.y * W + h.x]
	for o in S.sides:
		var c := S.starts[o]
		var f := S.path.nearest_free(c.x, c.y + 3, c.x, c.y + 3, 6)
		if f.x < 0 or lab[f.y * W + f.x] != home: return "baza"
	for w in S.wells: if not _by(lab, W, [w], home): return "kon"
	for e in S.entities:
		if e.is_unit: continue
		var at: Array = []
		if e.kind == "bridge": at = Array(e.tiles)
		else: for y in e.h: for x in e.w: at.append((e.ty + y) * W + e.tx + x)
		if not _by(lab, W, at, home): return "ko'prik" if e.kind == "bridge" else "bino"
	var open := 0
	var lost := 0
	for i in lab.size():
		if S.terrain[i] >= 2 or S.bld[i] or S.wells.has(i): continue   # bino va kon tagi yo'qolgan yer emas
		open += 1
		if lab[i] == home: continue
		lost += 1
		if S.ore[i] > 0 and not S.wells.has(i): return "ruda"
	return "yer" if lost > open * 0.05 else ""

static func _by(lab: PackedInt32Array, W: int, at: Array, home: int) -> bool:
	for i: int in at:
		for d: int in [1, -1, W, -W]:
			if i + d >= 0 and i + d < lab.size() and lab[i + d] == home: return true
	return false

## Bazalar atrofidagi ruda tengligi: eng kami / eng ko'pi
static func fairness(S: Sim) -> float:
	var got: Array[float] = []
	for o in S.sides:
		var c := S.starts[o]
		var sum := 0.0
		var r := int(NEAR)
		for y in range(maxi(0, c.y - r), mini(S.H, c.y + r + 1)):
			for x in range(maxi(0, c.x - r), mini(S.W, c.x + r + 1)):
				if Vector2(x - c.x, y - c.y).length() < NEAR: sum += S.ore[y * S.W + x]
		got.append(sum)
	return got.min() / maxf(1, got.max())

## Nosimmetrik xaritada konlarga yo'l bo'yicha yaqinlik tengligi: har baza uchun konlar qiymati (rudasi / yo'l), eng kami / eng ko'pi
static func reach(S: Sim) -> float:
	var W := S.W
	var worth := {}   # kon -> atrofidagi ruda
	for w in S.wells:
		var sum := 0.0
		for y in range(-4, 5): for x in range(-4, 5):
			var i := w + y * W + x
			if i >= 0 and i < S.ore.size(): sum += S.ore[i] * (1.5 if S.is_rich(i) else 1.0)
		worth[w] = sum
	var got: Array[float] = []
	for o in S.sides:
		var c := S.path.nearest_free(S.starts[o].x, S.starts[o].y + 3, S.starts[o].x, S.starts[o].y + 3, 6)
		var dist := PackedInt32Array()
		dist.resize(W * S.H)
		dist.fill(-1)
		var q := PackedInt32Array([c.y * W + c.x])
		dist[q[0]] = 0
		var k := 0
		var nb: Array[int] = [1, -1, W, -W]
		while k < q.size():
			var i := q[k]
			k += 1
			for d in nb:
				var j := i + d
				if j < 0 or j >= dist.size() or dist[j] >= 0 or S.terrain[j] >= 2 and not S.brg[j]: continue
				if S.height[j] != S.height[i] and not (S.ramp[i] and S.ramp[j]) and not S.brg[i] and not S.brg[j]: continue
				dist[j] = dist[i] + 1
				q.append(j)
		var sum := 0.0
		for w: int in worth:
			var near := -1
			for d in nb: if w + d >= 0 and w + d < dist.size() and dist[w + d] >= 0 and (near < 0 or dist[w + d] < near): near = dist[w + d]
			if near >= 0: sum += worth[w] / (near + 12.0)
		got.append(sum)
	return got.min() / maxf(0.001, got.max())

## make(urug') -> Sim. Yaroqli va bazalari teng birinchi xaritani beradi, topilmasa eng yaxshisini
static func pick(make: Callable, first := 0) -> Sim:
	var best: Sim = null
	var score := -1.0
	for n in TRIES:
		var S: Sim = make.call(first if first and n == 0 else randi_range(1, 999999))
		var fair := fairness(S)
		if S.skew(): fair = minf(fair, reach(S) + FAIR - (REACH if S.sides.size() < 7 else 0.62))
		var mark := fair + (1.0 if flaw(S) == "" else 0.0)
		if mark > score:
			if best: best.close()
			best = S
			score = mark
		else: S.close()
		if score >= 1.0 + FAIR: break
	return best
