extends "res://tests/suite.gd"
## Generatorlar: etalon (kampaniya), qoidalar, muz, nuqtalar, katta xaritalar

const TESTS := {
	etalon = KERAK,
	izlar = KERAK,
	shaharcha = KERAK,
	nosimmetrik = KERAK,
	yoriqlar = KERAK,
	kolmaklar = KERAK,
	jar_labi = KERAK,
	qoidalar = KERAK,
	muz = KERAK,
	tayyor = KERAK,
	nuqtalar_joyi = KERAK,
	olchamlar = KERAK,
	katta = KERAK,
	qoidalar_toliq = CHUQUR,
	yaroqli = KERAK,
	kon_shakli = KERAK,
	katta_toliq = CHUQUR,
}

## Chiqarilgan generatorlar (gen 2-6) natijasi o'zgarmaydi: saqlashda xarita urug'dan qayta yaratiladi.
## Farq chiqsa, maps.json ni yangilamang: yangi raqamli generator oching. Yangi gen qo'shilganda etalonga yozing
func izlar() -> void:
	var marks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/maps.json"))
	for id: String in marks: ok(_mark(id) == marks[id], "chiqarilgan xarita o'zgardi, eski saqlashlar buziladi: gen-o'lcham-bazalar-urug' " + id)
	ok(marks.size() >= 20, "etalon to'liq emas")

func _mark(id: String) -> String:
	var q := id.split("-")
	var n := int(q[2])
	# saqlash yuklangandagidek (`Sim.restore`): faqat yer. Neytral binolar saqlashning o'zida, ularning joyi o'zgarsa bo'ladi
	var S := Sim.new(int(q[3]), int(q[1]), 0, "normal", "", "", false, true, int(q[0]), _lobby(n, range(n)) if n > 2 else [])
	var land := [S.terrain, S.height, S.ramp, S.ore, S.ice, S.wells, S.starts]
	S.close()
	return str(land).md5_text()

## gen 1 xaritasi, tasodifiy sonlar va yo'l topish golden.json bilan aynan bir xil: kampaniya va eski saqlashlar shunga tayanadi
func etalon() -> void:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/golden.json"))
	var R := U.Rng.new(42)
	for v: float in g.rng: ok(absf(R.next() - v) < 1e-12, "rng")
	for v: Array in g.hash: ok(absf(U.hash2(int(v[0]), int(v[1]), int(v[2])) - v[3]) < 1e-12, "hash")
	for m: Dictionary in g.maps: _golden(m)

func _golden(m: Dictionary) -> void:
	var t0 := Time.get_ticks_msec()
	DB.load_data(false)   # etalonda faqat JS obyektlari bor (Neft va Kuzatuv minoralarisiz)
	var S := Sim.new(int(m.seed), int(m.size), 0, "normal", "", "", true, true, 1)
	DB.load_data(true)
	var t1 := Time.get_ticks_msec()
	var name_ := "seed %d, %d: " % [m.seed, m.size]
	ok(S.W == int(m.W), name_ + "o'lcham")
	for k: String in ["terrain", "ore", "height", "ramp"]: ok(h(S.get(k)) == int(m[k]), name_ + k)
	ok(Array(S.wells) == m.wells.map(func(v: float) -> int: return int(v)), name_ + "quduqlar")
	ok(S.bridge_spots.size() == m.bridges.size(), name_ + "ko'priklar soni")
	ok(S.entities.size() == m.ents.size(), name_ + "obyektlar soni %d / %d" % [S.entities.size(), m.ents.size()])
	for i in mini(S.entities.size(), m.ents.size()):
		var e := S.entities[i]
		var q: Array = m.ents[i]
		ok(e.kind == q[0] and e.owner == int(q[1]) and is_equal_approx(e.x, q[2]) and is_equal_approx(e.y, q[3]) and e.floors == int(q[4]), name_ + "obyekt " + str(q))
	var bad := 0
	var t2 := Time.get_ticks_msec()
	for k in m.paths.size():
		var q: Array = m.paths[k]
		var a := int(q[0])
		var b := int(q[1])
		var f: Variant = S.path.find(a % S.W, a / S.W, b % S.W, b / S.W, Pathfinder.LAND, k % 2 == 1)
		if (f.size() if f != null else -1) != int(q[2]) or (h(f) if f != null else 0) != int(q[3]): bad += 1
	ok(bad == 0, name_ + "%d / %d yo'l JS dan farq qiladi" % [bad, m.paths.size()])
	S.close()
	print(name_, "yaratish %d ms, yo'l o'rtacha %.1f ms" % [t1 - t0, float(Time.get_ticks_msec() - t2) / m.paths.size()])

## Har turdan bir nechta xarita: bog'langanlik, simmetriya, relyef qoidalari
func qoidalar() -> void:
	_rules(4)
	ok(MapGen2.new(5, 48, true, 2).height != MapGen2.new(5, 48).height and MapGen2.new(5, 64, true, 2).height == MapGen2.new(5, 64).height, "gen 3 faqat kichik xaritani o'zgartiradi")

func qoidalar_toliq() -> void:
	_rules(20, 5)   # oldingilari `qoidalar` da

func _make(seed_: int, size: int, gen: int, slots := 2) -> MapGen2:
	return MapGen3.new(seed_, size, true, gen, slots) if gen == 6 else MapGen4.new(seed_, size, true, gen, slots) if gen % 10 == 7 else MapGen2.new(seed_, size, true, gen, slots)

func _rules(last: int, first := 1) -> void:
	for kind: Array in [[48, 3], [64, 3], [80, 3], [48, 4], [64, 4], [48, 5], [64, 5], [48, 6], [64, 6], [74, 7], [112, 7], [74, 23], [96, 23], [74, 13], [74, 14], [74, 15], [74, 17], [112, 17], [74, 33], [74, 34], [74, 35]]:
		var size: int = kind[0]
		var gen: int = kind[1]   # 3 — vodiy, 4 — cho'l, 5 — qish, 6 — yarim orol, 7 — marjon orollar (eski saqlashlar); 13-17 — shularning nosimmetrigi
		var sum := [0, 0, 0, 0, 0]
		var slow := 0
		for seed_ in range(first, last + 1):
			var t0 := Time.get_ticks_msec()
			var m := _make(seed_ * 37, size, gen)
			slow = maxi(slow, Time.get_ticks_msec() - t0)
			var n := "xarita %d/%s: " % [seed_ * 37, kind]
			var wet := 0
			var seen: PackedByteArray = m._reach(m._at(m.starts[0]))[1]
			ok(seen[m._at(m.starts[1])] == 1, n + "bazalar bog'lanmagan")
			for w in m.wells: ok(seen[w] == 1 and m.ore[w] > 0, n + "konga yo'l yo'q")
			gen %= 10   # qolgan qoidalar bir xil
			var bad := {}
			var open := 0
			var got := 0
			for i in m.N:
				var j := m._mir(i)
				if m.terrain[i] != m.terrain[j] or m.height[i] != m.height[j] or m.ramp[i] != m.ramp[j] or m.ore[i] != m.ore[j]: bad["simmetriya"] = i
				if m.terrain[i] == U.Ter.EDGE: continue
				var x := i % m.W
				var y := i / m.W
				if m.ice[i] and (m.terrain[i] != U.Ter.GRASS or m.ore[i] > 0 or m.ice[j] != 1): bad["muz"] = i
				wet += int(m.ice[i] == 1 or (gen in [4, 6, 7] and m.terrain[i] == U.Ter.WATER))
				if m.terrain[i] < 2:
					open += 1
					got += seen[i]
				if m.ramp[i]: sum[3] += 1
				sum[0 if m.terrain[i] == U.Ter.WATER else 1 if m.height[i] > 0 else 2 if m.height[i] < 0 else 4] += 1
				for d in [1, m.W]:
					var k: int = i + d
					if k >= m.N or (d == 1 and x == m.W - 1) or m.terrain[k] == U.Ter.EDGE: continue
					if absi(m.height[i] - m.height[k]) > 1: bad["balandlik farqi"] = i
					if (m.terrain[i] == U.Ter.WATER or m.terrain[k] == U.Ter.WATER) and m.height[i] != m.height[k]: bad["suv chetida jarlik"] = i
				# faqat burchagi tegib turgan maydonlar
				if x + 1 < m.W and y + 1 < m.H:
					var q := [m.height[i], m.height[i + 1], m.height[i + m.W], m.height[i + m.W + 1]]
					if q[0] == q[3] and q[1] == q[2] and q[0] != q[1] and m.terrain[i + 1] != U.Ter.EDGE and m.terrain[i + m.W] != U.Ter.EDGE and m.terrain[i + m.W + 1] != U.Ter.EDGE: bad["burchak"] = i
			ok(bad.is_empty(), n + str(bad))
			if gen > 3: ok(wet > size * size / 100, n + ("voha yo'q" if gen == 4 else "muz yo'q" if gen == 5 else "dengiz yo'q"))
			if gen == 6: _peninsula(m, n)
			if gen == 7: _isles(m, n)
			ok(got > open * 0.93, n + "yetib bo'lmaydigan yer %d%%" % (100 - got * 100 / open))
			ok(m.bridges.size() > 0 or size == 48 or gen > 3 or m.rift, n + "ko'prik yo'q")
		var all: int = sum[0] + sum[1] + sum[2] + sum[4]
		print("xarita %s: suv %d%%, tepalik %d%%, pastlik %d%%, qiyalik kataklari o'rtacha %d, eng sekin %d ms" % [kind, sum[0] * 100 / all, sum[1] * 100 / all, sum[2] * 100 / all, sum[3] / (last - first + 1), slow])

## Mayda ko'lmak yo'q: har suv havzasi PUDDLE dan katta, baza ko'li joyida
func kolmaklar() -> void:
	for q: Array in [[43, 74, 2], [43, 96, 4], [44, 96, 4], [45, 96, 4]]:
		for seed_ in 3:
			var m := MapGen2.new(seed_ * 37 + 5, q[1], true, q[0], q[2])
			var n := "ko'lmak %s/%d: " % [q, seed_]
			ok(m.tidy and m.rift and m.land == q[0] - 43, n + "turi")
			var done := {}
			for at in m.N:
				if done.has(at) or not (m.terrain[at] == U.Ter.WATER or m.ice[at]): continue
				var part := [at]
				done[at] = true
				var k := 0
				while k < part.size():
					for d in MapGen.NB4:
						var x: int = part[k] % m.W + d.x
						var y: int = part[k] / m.W + d.y
						if x < 0 or y < 0 or x >= m.W or y >= m.H: continue
						var j := y * m.W + x
						if not done.has(j) and (m.terrain[j] == U.Ter.WATER or m.ice[j]):
							done[j] = true
							part.append(j)
					k += 1
				ok(part.size() >= MapGen2.PUDDLE, n + "%d katakli ko'lmak" % part.size())

## Yer yoriqlari: to'g'ri quti emas, ko'priksiz, hech bir joyni o'rab qo'ymaydi
func yoriqlar() -> void:
	for q: Array in [[33, 74, 2], [33, 96, 4], [34, 96, 4], [35, 96, 4]]:
		for seed_ in 3:
			var m := MapGen2.new(seed_ * 37 + 5, q[1], true, q[0], q[2])
			var n := "yoriq %s/%d: " % [q, seed_]
			ok(m.lop and m.rift and m.land == q[0] - 33, n + "turi")
			ok(m.bridges.is_empty(), n + "ko'prik bor")
			var seen: PackedByteArray = m._reach(m._at(m.starts[0]))[1]
			for s in m.starts: ok(seen[m._at(s)] == 1, n + "bazaga yo'l yo'q")
			# har yoriq o'z qutisini to'ldirmaydi: egri
			var done := {}
			for at in m.N:
				if m.terrain[at] != U.Ter.CHASM or done.has(at): continue
				var part := [at]
				done[at] = true
				var box := Rect2i(at % m.W, at / m.W, 1, 1)
				var k := 0
				while k < part.size():
					box = box.merge(Rect2i(part[k] % m.W, part[k] / m.W, 1, 1))
					for d: int in [1, -1, m.W, -m.W]:
						if m.terrain[part[k] + d] == U.Ter.CHASM and not done.has(part[k] + d):
							done[part[k] + d] = true
							part.append(part[k] + d)
					k += 1
				ok(part.size() >= 10 and part.size() < box.get_area() * 0.85, n + "to'g'ri quti: %d / %s" % [part.size(), box])
			ok(not done.is_empty(), n + "yo'q")

## Muzdan yuriladi, lekin qurib bo'lmaydi; saqlashdan keyin ham
func muz() -> void:
	# muz: yuriladi, lekin qurib bo'lmaydi; saqlashdan keyin ham shunday
	var S := Sim.new(37, 64, 0, "normal", "", "", true, true, 5)
	var S2 := _copy(S)
	ok(S2.gen == 5 and S2.ice == S.ice and S2.terrain == S.terrain, "qishki xarita saqlanadi")
	var at := -1
	for i in S.W * S.H:
		if at < 0 and S.ice[i] and S.ice[i + 1] and S.ice[i + S.W] and S.ice[i + S.W + 1]: at = i
	ok(S2.why_not("power", at % S.W, at / S.W) == "Muz ustiga qurib bölmaydi", "muzga qurilmaydi")
	ok(S2.path.nearest_free(at % S.W, at / S.W, at % S.W, at / S.W, 1) == Vector2i(at % S.W, at / S.W), "muzdan yuriladi")
	for q: Sim in [S, S2]: q.close()

## Yarim orol: dengiz bitta, konlarning ko'pi bazalardan uzoqda
func _peninsula(m: MapGen3, n: String) -> void:
	var seen := {}
	var parts := []
	for s in m.N:
		if m.terrain[s] != U.Ter.WATER or seen.has(s): continue
		var q := [s]
		seen[s] = true
		while not q.is_empty():
			var i: int = q.pop_back()
			for d: int in [1, -1, m.W, -m.W]:
				var j := m._near(i, d)
				if j < 0 or seen.has(j) or m.terrain[j] != U.Ter.WATER: continue
				seen[j] = true
				q.append(j)
		parts.append(s)
	ok(parts.size() == 1, n + "dengiz %d bo'lak" % parts.size())
	var far := Array(m.wells).filter(func(w: int) -> bool: return m.starts.all(func(s: Vector2i) -> bool: return U.hyp(w % m.W - s.x, w / m.W - s.y) > 14)).size()
	ok(far >= (2 if m.size < 64 else 4), n + "yarim orolda kon kam: %d" % far)
	for s in m.starts:
		var sea := false
		for i in m.N: if m.terrain[i] == U.Ter.WATER and U.hyp(i % m.W - s.x, i / m.W - s.y) < 14: sea = true
		ok(sea, n + "bazadan dengiz uzoq")

## Marjon orollar: dengiz bitta (kemalar hamma bazaga yetadi), boy konlar boshqa orollarda, ko'priklar suv ustida va quruqlikka tegib turadi
func _isles(m: MapGen4, n: String) -> void:
	ok(m.one_sea(), n + "dengiz bo'lingan")
	ok(Array(m.wells).filter(func(w: int) -> bool: return m.starts.all(func(s: Vector2i) -> bool: return U.hyp(w % m.W - s.x, w / m.W - s.y) > 14)).size() >= (2 if m.lop and m.size < 96 else 4), n + "boy konlar kam")
	for b in m.bridges:
		ok(b.size() == 12 and Array(b).all(func(i: int) -> bool: return m.terrain[i] == U.Ter.WATER), n + "ko'prik suvda emas")
		ok(Array(b).filter(func(i: int) -> bool: return [1, -1, m.W, -m.W].any(func(d: int) -> bool: return m.terrain[i + d] < 2)).size() >= 6, n + "ko'prik osilib qolgan")
	for i in m.N: if m.terrain[i] < 2 and (absi(i % m.W - i / m.W) >= m.a - 2 or absi(i % m.W + i / m.W - m.W + 1) >= m.a - 2):
		ok(false, n + "orol xarita chetiga tegib qolgan")
		break
	for s in m.starts: ok(range(m.N).any(func(i: int) -> bool: return m.terrain[i] == U.Ter.WATER and U.hyp(i % m.W - s.x, i / m.W - s.y) < 16), n + "bazadan dengiz uzoq")

## Neft va minoralar soni, simmetriyasi, yo'li; boy konlar uzoqda
func nuqtalar_joyi() -> void:
	for q in [[1, 48], [2, 48], [11, 64], [12345, 64], [777, 64], [5, 80], [99999, 80]]:
		var S := Sim.new(q[0], q[1])
		var n := {derrick = 0, watchtower = 0}
		var high := 0
		for e in S.entities:
			if not e.def.has("point"): continue
			n[e.kind] += 1
			if e.kind == "watchtower" and S.level(e) > 0: high += 1
			ok(S.entities.any(func(o: Ent) -> bool: return o.kind == e.kind and o.tx == S.W - e.w - e.tx and o.ty == S.H - e.h - e.ty), "nuqta simmetriyasi")
			for s in S.starts:
				var pt = S.path.find(s.x, s.y + 3, e.tx, e.ty + e.h)
				ok(pt != null and not pt.is_empty() and Vector2(pt[-1] % S.W, pt[-1] / S.W).distance_to(Vector2(e.tx, e.ty + e.h)) < 1.5, "%s ga yo'l yo'q (%d)" % [e.kind, q[0]])
		# baza yonidagi konlar oddiy, uzoqdagilar boy
		var rich := 0
		for w in S.wells:
			var near: float = S.starts.map(func(s: Vector2i) -> float: return Vector2(s.x - w % S.W, s.y - w / S.W).length()).min()
			ok(S.is_rich(w) == (near >= 14), "boy kon (baza %.0f)" % near)
			rich += 1 if S.is_rich(w) else 0
		var want := 4 if q[1] >= 64 else 2
		ok(n.derrick == want and n.watchtower == want, "nuqtalar soni %s (%s)" % [n, q])
		ok(rich >= 2 and rich < S.wells.size(), "boy konlar soni")
		print("nuqta %d/%d: neft %d, minora %d (tepalikda %d), boy kon %d / %d" % [q[0], q[1], n.derrick, n.watchtower, high, rich, S.wells.size()])
		S.close()

## 4-8 bazali va 160 gacha xaritalar
func katta() -> void:
	_big(1)

func katta_toliq() -> void:
	_big(5, 2)   # birinchisi `katta` da

## Lobbi ruxsat bergan eng kichik o'lchamda xarita yaroqli; eski (tartib raqamli) tanlov ham o'qiladi
func olchamlar() -> void:
	for kind in 4: for n in range(2, 9):
		var size: int = Lobby.SIZES[Lobby.min_size(n, kind)]
		var slots: int = Sim.slots_for(n)
		var m := _make(77, size, Look.gen_of(kind), slots)
		var seen: PackedByteArray = m._reach(m._at(m.starts[0]))[1]
		ok(m.starts.size() == slots and Array(m.starts).all(func(s: Vector2i) -> bool: return seen[m._at(s)] == 1), "%d o'yinchi, tur %d, o'lcham %d" % [n, kind, size])
	for q: Array in [[1, 74], [2, 96], [3, 124], [4, 156], [112, 112], [196, 196], [55, 74]]:
		var got: int = Lobby.SIZES[Lobby.saved_size(q[0])]
		ok(got == q[1], "tanlangan o'lcham %s -> %d" % [q, got])

func _big(last: int, first := 1) -> void:
	for q: Array in [[64, 4, 3], [96, 2, 3], [96, 6, 3], [128, 8, 3], [160, 8, 3], [64, 4, 4], [96, 6, 4], [160, 8, 4], [64, 4, 5], [96, 6, 5], [160, 8, 5], [96, 4, 6], [96, 6, 6], [128, 8, 6], [160, 8, 6], [128, 2, 6], [74, 4, 3], [124, 8, 3], [196, 8, 3], [74, 4, 4], [124, 8, 5], [74, 2, 6], [124, 8, 6], [196, 8, 6], [74, 2, 7], [74, 4, 7], [96, 6, 7], [124, 8, 7], [196, 8, 7], [74, 4, 13], [124, 8, 13], [196, 8, 13], [96, 6, 14], [124, 8, 15], [74, 4, 17], [96, 6, 17], [124, 8, 17], [196, 8, 17]]:
		var slow := 0
		for seed_ in range(first, last + 1):
			var t0 := Time.get_ticks_msec()
			var m := _make(seed_ * 41, q[0], q[2], q[1])
			slow = maxi(slow, Time.get_ticks_msec() - t0)
			var n := "xarita %d/%s: " % [seed_ * 41, q]
			var seen: PackedByteArray = m._reach(m._at(m.starts[0]))[1]
			ok(m.starts.size() == q[1], n + "bazalar soni")
			for i in m.starts.size():
				var s := m.starts[i]
				ok(seen[m._at(s)] == 1, n + "baza %d uzilgan" % i)
				ok(Array(m.wells).filter(func(w: int) -> bool: return U.hyp(w % m.W - s.x, w / m.W - s.y) < 14).size() >= 2, n + "baza %d yonida kon kam" % i)
				for j in i: ok(U.hyp(s.x - m.starts[j].x, s.y - m.starts[j].y) > 28, n + "bazalar yaqin")
				for y in range(-5, 6): for x in range(-5, 6): ok(m.terrain[m._at(s + Vector2i(x, y))] < 2 and m.height[m._at(s + Vector2i(x, y))] == 0, n + "baza %d joyi tekis emas" % i)
			for w in m.wells: ok(seen[w] == 1 and m.ore[w] > 0, n + "konga yo'l yo'q")
			for i in m.N / 2: if m.terrain[i] != m.terrain[m._mir(i)] or m.height[i] != m.height[m._mir(i)]:
				ok(false, n + "simmetriya")
				break
		print("xarita %s: eng sekin %d ms" % [q, slow])

## Tayyor xaritalar: tomonlar tengligi, bog'langanlik, relyef qoidalari, chizilgan binolar va saqlash
func tayyor() -> void:
	for id: int in MapBook.LIST:
		var d := MapBook.info(id)
		var n: String = d.name + ": "
		ok(d.name != "" and d.desc != "" and MapBook.seats_of(id, d.slots).size() == d.slots and d.seats.size() == d.slots, n + "sarlavha yoki bazalar")
		var m := MapBook.new(id)
		var seen: PackedByteArray = m._reach(m._at(m.starts[0]))[1]
		for s in m.starts: ok(seen[m._at(s)] == 1, n + "baza ajralib qolgan")
		for w in m.wells: ok(seen[w] == 1 and m.ore[w] > 0, n + "konga yo'l yo'q")
		var bad := {}
		var lost := 0
		for i in m.N:
			if m.terrain[i] == U.Ter.EDGE: continue
			if i % m.W + 1 < m.W and i / m.W + 1 < m.H and m.terrain[i + 1] != U.Ter.EDGE and m.terrain[i + m.W] != U.Ter.EDGE and m.terrain[i + m.W + 1] != U.Ter.EDGE:
				if m.height[i] == m.height[i + m.W + 1] and m.height[i + 1] == m.height[i + m.W] and m.height[i] != m.height[i + 1]: bad["burchak"] = [i % m.W, i / m.W]
			if m.terrain[i] < 2 and not seen[i]: lost += 1
			for k: int in [i + 1, i + m.W]:
				if k >= m.N or m.terrain[k] == U.Ter.EDGE: continue
				if absi(m.height[i] - m.height[k]) > 1: bad["balandlik farqi"] = i
				if (m.terrain[i] == U.Ter.WATER) != (m.terrain[k] == U.Ter.WATER) and m.height[i] != m.height[k]: bad["suv chetida jarlik"] = i
			if m.ramp[i] and not [1, -1, m.W, -m.W].any(func(q: int) -> bool: return m.ramp[i + q] == 1 and m.height[i + q] != m.height[i]): bad["qiyalik hech qayerga chiqmaydi"] = [i % m.W, i / m.W]
		ok(bad.is_empty(), n + str(bad))
		ok(lost < m.N * 0.01, n + "yetib bo'lmaydigan %d katak" % lost)
		var S := Sim.new(5, 50, 0, "normal", "", "", true, true, id)
		ok(S.size == d.size and S.relief, n + "o'lchami")
		var want := {}
		for q in m.marks: want[q[0]] = want.get(q[0], 0) + 1
		for k: String in want: ok(S.entities.filter(func(e: Ent) -> bool: return e.kind == k and e.owner == 2).size() == want[k], n + k + " soni")
		for e in S.entities:
			if e.is_unit: continue
			for y in e.h: for x in e.w:
				var i := (e.ty + y) * S.W + e.tx + x
				if e.kind != "bridge": ok(S.terrain[i] < 2 and not S.ramp[i] and S.height[i] == S.height[e.ty * S.W + e.tx], n + "%s yomon joyda" % e.kind)
		for w in S.wells: ok(S.is_rich(w) == m.rich.has(w), n + "boy kon chizmadagidek emas")
		_fair(S, n)
		var S2 := _copy(S)
		ok(S2.terrain == S.terrain and S2.height == S.height and S2.size == S.size, n + "saqlash")
		S2.close()
		S.close()
		var other := Sim.new(99, 74, 1, "normal", "", "", true, true, id)
		ok(other.terrain == m.terrain and other.height == m.height, n + "urug'ga qarab o'zgardi")
		# ko'p o'yinchi: har bazaga yo'l bor, joyi ochiq, yonida kamida ikki kon
		for k: int in [4, 6, 8]:
			if k > d.slots: continue
			var B := Sim.new(5, 50, 0, "normal", "", "", true, true, id, _lobby(k, range(k)))
			ok(B.sides.size() == k and B.starts[0] == d.seats[0], n + "%d o'yinchi" % k)
			for o in B.sides:
				var s := B.starts[o]
				var open := 0
				for y in range(s.y - 10, s.y + 11): for x in range(s.x - 10, s.x + 11): open += int(x >= 0 and y >= 0 and x < B.W and y < B.H and B.terrain[y * B.W + x] < 2 and B.height[y * B.W + x] == B.height[s.y * B.W + s.x])
				ok(open > 200, n + "%d o'yinchi, baza %s tor: %d" % [k, s, open])
				ok(o == 0 or _way(B, B.starts[0] + Vector2i(3, 3), s + Vector2i(3, 3)) > 0, n + "%d o'yinchi, baza %s ajralib qolgan" % [k, s])
				ok(Array(B.wells).filter(func(w: int) -> bool: return U.hyp(w % B.W - s.x, w / B.W - s.y) < 24).size() >= 2, n + "%d o'yinchi, baza %s yonida kon kam" % [k, s])
			B.close()
		print(n, "omonat qoya %d, konlar %d" % [other.loose.size(), m.wells.size()])
		other.close()

## Simmetriyasiz xaritada tomonlar tengligi: har bazaning eng yaqin 2, 4 va hamma konigacha yo'li, oddiy ruda miqdori, suvi
func _fair(S: Sim, n: String) -> void:
	var sums: Array[Array] = []
	for s in S.starts:
		var ways: Array[float] = []
		for w in S.wells:
			var l := _way(S, s + Vector2i(3, 3), Vector2i(w % S.W, w / S.W))
			ok(l > 0, n + "konga yo'l topilmadi")
			ways.append(l)
		var by := ways.duplicate()
		by.sort()
		var near := 0
		for i in S.W * S.H: if S.ore[i] > 0 and not S.is_rich(i) and U.hyp(i % S.W - s.x, i / S.W - s.y) < 26: near += S.ore[i]
		var pts := 0.0
		for e in S.entities: if e.def.has("point"): pts += _way(S, s + Vector2i(3, 3), Vector2i(e.tx - 1, e.ty - 1))
		sums.append([by[0] + by[1], by[0] + by[1] + by[2] + by[3], by.reduce(func(a: float, b: float) -> float: return a + b), near, pts])
		print(n, "baza %s: konlargacha %s, yaqin ruda %d, nuqtalargacha %.0f, suv %s" % [s, str(ways.map(func(v: float) -> int: return int(v))), near, pts, S.possible("shipyard", sums.size() - 1)])
	for k in 5:
		var q := sums.map(func(v: Array) -> float: return float(v[k]))
		ok(q.max() <= q.min() * 1.15, n + "tomonlar teng emas: %s %s" % [["2 kon", "4 kon", "hamma kon", "yaqin ruda", "nuqtalar"][k], str(q)])

## Yo'l uzunligi, katak (-1 — yo'q)
func _way(S: Sim, a: Vector2i, b: Vector2i) -> float:
	var q: Variant = S.path.find(a.x, a.y, b.x, b.y, Pathfinder.LAND, false)
	if q == null: return -1.0
	var s := 0.0
	var w := Vector2(a)
	for v: int in q:
		s += w.distance_to(Vector2(v % S.W, v / S.W))
		w = Vector2(v % S.W, v / S.W)
	return s

## Tasodifiy jang xaritasi: nuqsonli urug' o'rniga boshqasi olinadi, yaroqlisi o'zgarmaydi (MapCheck)
func yaroqli() -> void:
	var make := func(n: int, k: int, size: int, land: int) -> Sim:
		return Sim.new(n, size, 0, "normal", DB.colonies_of(0)[0], "", true, true, 3 + land, _lobby(k, range(k)))
	for q: Array in [[23784, 8, 124, 3], [444803, 4, 156, 0]]:
		var S: Sim = make.call(q[0], q[1], q[2], q[3])
		ok(MapCheck.flaw(S) != "", "nuqsonli xarita bilinmadi: %s" % str(q))
		S.close()
	for k in [2, 4, 6, 8]:   # tayyor xarita qayta yasalmaydi, o'zi yaroqli bo'lsin
		var B := Sim.new(1, 112, 0, "normal", DB.colonies_of(0)[0], "", true, true, 101, _lobby(k, range(k)))
		ok(MapCheck.flaw(B) == "", "tayyor xarita, %d o'yinchi: %s" % [k, MapCheck.flaw(B)])
		print("  qosh dara %d o'yinchi, ruda tengligi %.2f" % [k, MapCheck.fairness(B)])
		B.close()
	seed(7)
	var S := MapCheck.pick(func(n: int) -> Sim: return make.call(n, 8, 124, 3), 23784)
	ok(S.seed_ != 23784 and MapCheck.flaw(S) == "" and MapCheck.fairness(S) >= MapCheck.FAIR, "nuqsonli xarita almashmadi: %d '%s' %.2f" % [S.seed_, MapCheck.flaw(S), MapCheck.fairness(S)])
	S.close()
	var made := [0]
	S = MapCheck.pick(func(n: int) -> Sim:
		made[0] += 1
		return make.call(n, 2, 74, 0), 77)
	ok(made[0] == 1 and S.seed_ == 77, "yaroqli xarita bekorga qayta yasaldi")
	S.close()

## Konlarning tabiiy shakli: jami ruda va simmetriya saqlanadi, kataklar ko'payadi, cheti markazidan siyrak, taqiqlangan joyga chiqmaydi
func kon_shakli() -> void:
	for gen: int in [3, 4, 5, 6, 7, 101]:
		for seed_: int in [11, 37]:
			var S := Sim.new(seed_, 96, 0, "normal", "", "", true, true, gen)
			var n := "%d/%d: " % [gen, seed_]
			var was := S.ore.duplicate()
			S.shape_ore()
			var a := 0
			var b := 0
			var na := 0
			var nb := 0
			for i in was.size():
				a += was[i]
				b += S.ore[i]
				na += int(was[i] > 0)
				nb += int(S.ore[i] > 0)
				if S.ore[i] > 0: ok(S.terrain[i] < 2 and S.ramp[i] == 0 and (S.bld[i] == 0 or was[i] > 0) and S.ore[i] <= 450, n + "ruda noto'g'ri joyda")
				if gen < 100: ok((S.ore[i] > 0) == (S.ore[S._mir(i)] > 0) and absi(S.ore[i] - S.ore[S._mir(i)]) <= absi(was[i] - was[S._mir(i)]), n + "simmetriya buzildi")
			ok(absf(float(b) / a - 1) < 0.02, n + "jami ruda o'zgardi: %d -> %d" % [a, b])
			ok(nb > na * 1.15, n + "kon yoyilmadi: %d -> %d katak" % [na, nb])
			for w in S.wells: ok(S.ore[w] > 0 or was[w] <= 0, n + "kon ustida ruda yo'q")
			S.close()

## Shaharsozlik qoidalari: uy yakka turmaydi, maydon va ko'cha ochiq, eng baland uy o'rtada, tomonlar teng
func shaharcha() -> void:
	var made := 0
	for q: Array in [[3, 74, 5], [3, 96, 37], [4, 96, 8], [5, 112, 12], [7, 112, 46], [13, 74, 5], [14, 96, 6], [17, 112, 8]]:
		var S := Sim.new(q[2], q[1], 0, "normal", "", "", true, true, q[0])
		var hs := S.entities.filter(func(e: Ent) -> bool: return e.kind == "house")
		var sq := S.sites.filter(func(z: Array) -> bool: return z[0] == "square")
		made += sq.size()
		ok(hs.is_empty() == sq.is_empty() and (S.skew() or hs.size() % 2 == 0 and sq.size() % 2 == 0), "%s: uylar %d, maydonlar %d" % [q, hs.size(), sq.size()])
		for z: Array in sq:
			var mid := Vector2(z[1] + z[3] / 2.0, z[2] + z[4] / 2.0)
			var own := hs.filter(func(e: Ent) -> bool: return Vector2(e.tx + 1, e.ty + 1).distance_to(mid) < 8)
			ok(own.size() >= 3, "%s: shaharchada %d uy" % [q, own.size()])
			ok(own.filter(func(e: Ent) -> bool: return e.floors == 3).size() == 1, "%s: bitta baland uy bo'lsin" % [q])
			for e: Ent in own: if e.floors == 3: ok(own.all(func(o: Ent) -> bool: return Vector2(o.tx + 1, o.ty + 1).distance_to(mid) > Vector2(e.tx + 1, e.ty + 1).distance_to(mid) - 1.1), "%s: baland uy maydonda emas" % [q])
			for y in range(z[2], z[2] + z[4]): for x in range(z[1], z[1] + z[3]): ok(S.bld[y * S.W + x] == 0 and S.terrain[y * S.W + x] < 2, "%s: maydon band" % [q])
		for e: Ent in hs: ok(sq.any(func(z: Array) -> bool: return Vector2(e.tx - z[1], e.ty - z[2]).length() < 10), "%s: yakka uy %d, %d" % [q, e.tx, e.ty])
		S.shape_ore()
		for z: Array in S.sites:
			if z[0] != "bed": continue
			for y in range(z[2], z[2] + z[4]): for x in range(z[1], z[1] + z[3]): ok(S.bld[y * S.W + x] == 0 and S.ore[y * S.W + x] == 0, "%s: tomorqa ustida bino yoki ruda" % [q])
			ok(S._level_ring(Rect2i(z[1], z[2], z[3], z[4])), "%s: tomorqa jar yonida" % [q])
		for e: Ent in hs: ok(not S._by_bridge(Vector2i(e.tx, e.ty), 2), "%s: uy ko'prik og'zida" % [q])
		var T2 := Sim.restore(S.serialize())
		ok(T2.sites == S.sites, "shaharcha saqlanmadi")
		T2.close()
		S.close()
	ok(made >= 8, "shaharchalar soni: %d" % made)

## Jar labiga taqab qurilmaydi (bino uchi osilib qolmasin), devor bundan mustasno; bir katak ichkarida mumkin
func jar_labi() -> void:
	var S := Sim.new(37, 96, 0, "normal", "", "", true, true, 3)
	var no := 0
	var wall := 0
	for y in range(4, S.H - 4): for x in range(4, S.W - 4):
		var i := y * S.W + x
		if S.ramp[i] or S.terrain[i] >= 2: continue
		var low := false
		for yy in range(y - 1, y + 2): for xx in range(x - 1, x + 2):
			var k := yy * S.W + xx
			if not S.ramp[k] and not S.brg[k] and (S.height[k] < S.height[i] or S.terrain[k] == U.Ter.CHASM): low = true
		var why := S.why_not("cannon", x, y)
		if low:
			ok(why != "", "jar labiga qurildi: %d, %d" % [x, y])
			no += int(why == "Jar labiga juda yaqin")
			wall += int(S.can_place("wall", x, y))
		else: ok(why != "Jar labiga juda yaqin", "tekis yerda ham taqiqlandi: %d, %d" % [x, y])
	ok(no > 50 and wall > 50, "jar labi: taqiq %d, devor %d" % [no, wall])
	for e in S.entities: if not e.is_unit and e.kind != "bridge": ok(not S._on_lip(e.tx, e.ty, e.w, e.h, S.height[e.ty * S.W + e.tx]), "neytral bino jar labida: " + e.kind)
	S.close()

## Yangi janglar xaritasi umuman simmetrik emas (foydalanuvchi qarori), lekin tomonlar teng: uy rudasi, konlarga yo'l, neytral binolar
func nosimmetrik() -> void:
	for kind in 4: ok(Look.gen_of(kind) > 10, "tur %d hali simmetrik" % kind)
	for q: Array in [[13, 74, 2, 3], [14, 96, 4, 4], [15, 96, 2, 5], [17, 96, 4, 6]]:
		var n := str(q) + ": "
		var S := MapCheck.pick(func(seed_: int) -> Sim: return Sim.new(seed_, q[1], 0, "normal", "", "", true, true, q[0], _lobby(q[2], range(q[2])) if q[2] > 2 else []), q[3])
		ok(MapCheck.flaw(S) == "", n + "nuqson: " + MapCheck.flaw(S))
		ok(MapCheck.fairness(S) >= MapCheck.FAIR and MapCheck.reach(S) >= MapCheck.REACH, n + "tomonlar teng emas: ruda %.2f, yo'l %.2f" % [MapCheck.fairness(S), MapCheck.reach(S)])
		# markaz bo'yicha burilgan va ikki o'q bo'yicha aks: hech biri o'ziga o'xshamasin
		for way in 3:
			var all := 0
			var diff := 0
			for i in S.W * S.H:
				if S.terrain[i] == U.Ter.EDGE: continue
				var x := i % S.W
				var y := i / S.W
				var j := S.W * S.H - 1 - i if way == 0 else x * S.W + y if way == 1 else (S.W - 1 - x) * S.W + S.W - 1 - y
				if S.terrain[i] == U.Ter.WATER and S.terrain[j] == U.Ter.WATER: continue
				all += 1
				diff += int(S.terrain[i] != S.terrain[j] or S.height[i] != S.height[j])
			ok(diff > all * 0.25, n + "xarita simmetrik ko'rinadi (%d): %d / %d" % [way, diff, all])
		var used := {}
		for e in S.entities:
			if e.is_unit: continue
			for y in e.h: for x in e.w:
				var k := (e.ty + y) * S.W + e.tx + x
				ok(not used.has(k), n + "binolar ustma-ust: " + e.kind)
				used[k] = true
		for k: String in ["derrick", "watchtower"]: ok(S.entities.any(func(e: Ent) -> bool: return e.kind == k), n + k + " yo'q")
		var S2 := _copy(S)
		ok(S2.terrain == S.terrain and S2.starts == S.starts and S2.wells == S.wells, n + "saqlash")
		S2.close()
		S.close()
