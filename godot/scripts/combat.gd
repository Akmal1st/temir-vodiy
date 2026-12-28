class_name Combat
## Jang, maxsus mexanikalar, samolyotlar, garnizon, superqurollar

const T := U.TILE

static func can_hit(w: Dictionary, e: Ent) -> bool:
	if e.is_air(): return w.get("canAir", false)
	if w.get("airOnly", false): return false
	if w.get("torpedo", false): return e.naval if e.is_unit else e.coast
	return true

## Minora vazifasi: "air" — faqat havoga, "ground" — faqat yer va suvdagilarga, "" — minora emas. Hammasi 360° otadi
static func role(d: Dictionary) -> String:
	if not d.get("defense", false) or not (d.has("weapon") or d.has("pulse")): return ""
	return "air" if d.get("weapon", {}).get("airOnly", false) else "ground"

## Nuqtadan obyektgacha masofa (bino uchun chetigacha)
static func dist_pt(x: float, y: float, e: Ent) -> float:
	if not e.is_unit:
		return U.hyp(x - clampf(x, e.tx * T, (e.tx + e.w) * T), y - clampf(y, e.ty * T, (e.ty + e.h) * T))
	return maxf(0, U.hyp(x - e.x, y - e.y) - e.radius * 0.5)

static func dist_to(u: Ent, e: Ent) -> float:
	return dist_pt(u.x, u.y, e)

## Portlash hisobi: bino chetigacha yoki birlik markazigacha
static func _blast_dist(x: float, y: float, e: Ent) -> float:
	return U.hyp(x - e.x, y - e.y) if e.is_unit else dist_pt(x, y, e)

static func find_enemy(S: Sim, src: Ent, range_tiles: float, units_first: bool, w: Dictionary, strict := false) -> Ent:
	var best: Ent = null
	var bd := 1e9
	# strict: aniq otish masofasi (tepadan uzoqroq), aks holda ko'rish doirasi
	var r := (range_tiles + (Sim.HIGH_RANGE if strict else 0.0)) * T
	var reach := r + 100
	var min_r: float = w.get("minRange", 0.0) * T if not src.is_unit else 0.0
	if src.owner == 2: return null
	var tm := S.team
	var mine := tm[src.owner]
	var lurk := src.order == "idle" and ambusher(S, src)
	for cell in S.near(src.x, src.y, reach):
		for e: Ent in cell:
			if tm[e.owner] == mine or e.owner == 2 or e.dead: continue
			if absf(e.x - src.x) > reach or absf(e.y - src.y) > reach or e.kind == "wall" or e.def.has("hold"): continue
			if not w.is_empty() and not can_hit(w, e): continue
			var d := dist_to(src, e)
			if strict and not _in_range(S, src, e, w, d): continue
			if not S.spots(src.owner, e): continue
			if d > r or d < min_r: continue
			if not e.is_unit: d += 2000.0 if units_first else 120.0
			elif e.kind == "harvester": d += 40
			if lurk and not e.infantry: continue   # pistirmadan texnika va binoga otib o'zini oshkor qilmaydi (urilsa, javob beradi)
			if d < bd:
				bd = d
				best = e
	return best

static func _in_range(S: Sim, src: Ent, t: Ent, w: Dictionary, d := -1.0) -> bool:
	if d < 0: d = dist_to(src, t)
	return d >= w.get("minRange", 0.0) * T and (d <= w.range * T or (d <= (w.range + Sim.HIGH_RANGE) * T and S.above(src, t)))

static func _aim_and_fire(S: Sim, u: Ent, t: Ent, dt: float) -> void:
	var w := u.weapon
	var ang := atan2(t.y - u.y, t.x - u.x)
	if u.has_turret:
		u.tdir = U.turn(u.tdir, ang, (4.5 if u.is_unit else 3.5) * dt)
		# to'xtab otayotgan tank old zirhini sekin dushmanga buradi
		if u.is_unit and u.mode == Pathfinder.LAND and not u.moving(): u.dir = U.turn(u.dir, ang, 1.2 * dt)
	elif u.infantry: u.dir = ang
	else:
		u.dir = U.turn(u.dir, ang, 4 * dt)
		u.tdir = u.dir
	if w.proj == "rail":   # stvol aniq qaramaguncha otmaydi: nur stvoldan bukilib chiqmasin
		u.lock = u.lock + dt if absf(U.ang_diff(u.tdir, ang)) < 0.03 and u.cool <= CHARGE else 0.0
		if u.lock < CHARGE: return
	if u.cool > 0: return
	if not u.infantry and absf(U.ang_diff(u.tdir, ang)) >= 0.15: return
	u.lock = 0
	u.cool = w.rate * (0.9 + randf() * 0.2)
	fire(S, u, t, w)
	if w.has("salvo"):
		u.shots += 1
		if u.shots >= w.salvo:
			u.shots = 0
			u.cool = w.reload

# ---------- Relsli to'p ----------
const CHARGE := 0.35   # stvol nishonga aniq qaragach shuncha soniya zaryadlanadi (qayta zaryadlash bilan birga ketadi)

static func _rail_len(w: Dictionary) -> float:
	return (w.range + 1) * T

## Shu yo'nalishda otilgan o'q teshib o'tadigan hamma dushman
static func _rail_hits(S: Sim, src: Ent, p: Vector2, a: float, l: float) -> Array[Ent]:
	var out: Array[Ent] = []
	var f := Vector2.from_angle(a)
	for cell in S.near(p.x, p.y, l + 100):
		for e: Ent in cell:
			if e.dead or e.is_air() or not S.is_enemy(e.owner, src.owner) or not S.spots(src.owner, e): continue
			if e.is_unit:
				var d := Vector2(e.x, e.y) - p
				if (d - f * clampf(d.dot(f), 0, l)).length() < e.radius + 6: out.append(e)
			elif _crosses(p, f * l, Rect2(e.tx * T, e.ty * T, e.w * T, e.h * T).grow(4)): out.append(e)
	return out

## Kesma to'rtburchakdan o'tadimi
static func _crosses(p: Vector2, d: Vector2, r: Rect2) -> bool:
	var lo := 0.0
	var hi := 1.0
	for k in 2:
		if absf(d[k]) < 0.001:
			if p[k] < r.position[k] or p[k] > r.end[k]: return false
			continue
		var a := (r.position[k] - p[k]) / d[k]
		var b := (r.end[k] - p[k]) / d[k]
		lo = maxf(lo, minf(a, b))
		hi = minf(hi, maxf(a, b))
	return lo <= hi

## Relsli to'p nishoni: eng yaqini emas, bitta o'q eng ko'p zarar beradigan yo'nalish. Bino faqat yonida birlik bo'lmasa muhim
static func _rail_target(S: Sim, b: Ent) -> Ent:
	var w := b.weapon
	var near := find_enemy(S, b, w.range, true, w, true)
	if near == null or not near.is_unit: return near
	var list: Array[Ent] = []
	for cell in S.near(b.x, b.y, (w.range + Sim.HIGH_RANGE) * T + 100):
		for e: Ent in cell:
			if e.is_unit and not e.dead and S.is_enemy(e.owner, b.owner) and can_hit(w, e) and _in_range(S, b, e, w) and S.spots(b.owner, e): list.append(e)
	if list.size() > 14:   # gavjum jangda eng yaqinlari yetarli
		list.sort_custom(func(m: Ent, n: Ent) -> bool: return dist_to(b, m) < dist_to(b, n))
		list.resize(14)
	var best := near
	var top := 0.0
	var p := Vector2(b.x, b.y)
	for e in list:
		var sum := 0.0
		for q in _rail_hits(S, b, p, atan2(e.y - b.y, e.x - b.x), _rail_len(w)):
			sum += minf(q.hp, w.dmg) * (1.0 if q.is_unit else 0.1 if q.kind != "wall" else 0.0)
		sum *= 1.15 - 0.3 * dist_to(b, e) / (w.range * T)   # teng bo'lsa yaqinrog'i
		if sum > top:
			top = sum
			best = e
	return best

static func _rammable(e: Ent) -> bool:
	return e.is_unit and e.mode == Pathfinder.LAND and not e.infantry

static func _engage(S: Sim, u: Ent, t: Ent, dt: float) -> void:
	var w := u.weapon
	u.pace = 0   # jangda har kim o'z tezligida
	var dist := dist_to(u, t)
	var in_range := _in_range(S, u, t, w, dist)
	# Qo'chqor: taran tayyor bo'lsa, texnikaga urilguncha yaqinlashadi
	if u.def.has("ram") and _rammable(t) and S.time >= u.ram_t and dist > 4:
		if in_range: _aim_and_fire(S, u, t, dt)
		u.repath_t -= dt
		if u.repath_t <= 0 or not u.moving():
			u.repath_t = 0.5
			S.route(u, t.x, t.y)
		S.move_along(u, dt)
		return
	if in_range:
		u.clear_path()
		_aim_and_fire(S, u, t, dt)
		return
	u.repath_t -= dt
	if u.repath_t <= 0 or not u.moving():
		u.repath_t = 0.9 + randf() * 0.5
		if dist < w.get("minRange", 0.0) * T:
			var a := atan2(u.y - t.y, u.x - t.x)
			S.set_path(u, u.x + cos(a) * T * 3, u.y + sin(a) * T * 3)
		else: S.route(u, t.x, t.y)
	S.move_along(u, dt)

## Nishonchi tank: shuncha soniya qimirlamay turgan bo'lsa, o'qi kuchliroq (def.aim)
static func aimed_at(S: Sim, u: Ent) -> bool:
	return u.is_unit and u.def.has("aim") and S.time - u.still_t >= u.def.aim.time

## who — otayotgan obyekt turi (binodagi robot bo'lsa — o'sha robot): ovozi shunga qarab
static func fire(S: Sim, src: Ent, t: Ent, w: Dictionary, from := Vector2.INF, who := "") -> void:
	if who == "": who = src.kind
	var ang := src.tdir if src.has_turret or not src.is_unit else src.dir
	var r := src.radius + 2 if src.is_unit else 12.0
	var p := Vector2(src.x, src.y) if from == Vector2.INF else from
	var mx := p.x + cos(ang) * r
	var my := p.y + sin(ang) * r
	var dmg: float = w.dmg * (1 + 0.25 * src.rank())
	if src.is_unit: dmg *= S.players[src.owner].up("ammo")
	var aimed := aimed_at(S, src)
	if aimed: dmg *= src.def.aim.mult
	if src.cloaked and ambusher(S, src):
		dmg *= src.def.ambush.mult
		var bot := S.bot_of(t.owner)
		if bot: bot.search(t, src)
	var mz := src.alt() - 2 if src.is_air() else 7.0 if src.dig >= 1 and src.infantry else 10.0 if src.is_unit else 14.0
	var tz := t.alt() if t.is_air() else 6.0
	src.fired_t = S.time
	if src.def.has("ammo"): src.ammo = maxi(0, src.ammo - 1)
	# ko'rinish uchun: alanga va nur haqiqiy stvol uchidan chizilsin (WorldView._muzzle)
	var tip := src.id if from == Vector2.INF and src.has_turret or not src.is_unit and from == Vector2.INF else 0
	S.fx("flash", mx, my, 0.09 if w.proj == "bullet" else 0.4, 4 if w.proj == "bullet" else 7, mz).src = tip
	match w.proj:
		"rail":
			var a := atan2(t.y - p.y, t.x - p.x)
			var l := _rail_len(w)
			S.fx("beam", mx, my, 0.5, 0, mz).merge({src = tip if dist_to(src, t) > T * 1.4 else 0, x2 = p.x + cos(a) * l, y2 = p.y + sin(a) * l, z2 = 6.0, team = src.owner, wide = true})
			var hits := _rail_hits(S, src, p, a, l)
			if not hits.has(t): hits.append(t)   # daraxt, qoya yoki tepadan uzoqroq nishon
			for e in hits:
				damage(S, e, dmg, w.warhead, src)
				S.fx("spark", e.x, e.y, 0.3, 0, 6)
			S.sound("shot_" + who, src.x, src.y)
		"cryo":
			S.fx("beam", mx, my, 0.25, 0, mz).merge({src = tip, x2 = t.x, y2 = t.y, z2 = tz, col = Color("bfefff")})
			if t.is_unit and not t.is_air():
				var was := t.slow_k if t.slow_t > S.time else 0.0
				t.slow_t = maxf(t.slow_t, S.time + 1)
				t.slow_k = maxf(w.slow, was)
				t.cryo_acc = t.cryo_acc + S.time - t.cryo_last if S.time - t.cryo_last < w.rate * 2 else 0.0
				t.cryo_last = S.time
				if t.cryo_acc >= w.freeze.after - (S.players[src.owner].perks.get("melt", 0.0) if t.chill_t > S.time else 0.0):
					t.cryo_acc = 0
					t.frozen_t = S.time + w.freeze.dur
					S.fx("bubble", t.x, t.y, w.freeze.dur, t.radius + 4)
			damage(S, t, dmg, w.warhead, src)
			S.sound("shot_" + who, src.x, src.y)
		"beam":
			S.fx("beam", mx, my, 0.35, 0, mz).merge({src = tip, x2 = t.x, y2 = t.y, z2 = tz, team = src.owner})
			if w.has("col"): S.effects[-1].col = Color(w.col)
			S.fx("spark", t.x, t.y, 0.3, 0, 6)
			if w.has("mark"): t.mark_t = S.time + w.mark
			damage(S, t, dmg, w.warhead, src)
			S.sound("shot_" + who, src.x, src.y)
		"flame":
			S.fx("flame", mx, my, 0.35, 0, 8).merge({src = tip, x2 = t.x, y2 = t.y})
			damage(S, t, dmg, w.warhead, src)
			for e in S.entities:
				if e.dead or e == t or not S.is_enemy(e.owner, src.owner) or e.is_air() or not S.seen_by(src.owner, e): continue
				var dd := U.hyp(e.x - t.x, e.y - t.y) if e.is_unit else dist_to(t, e)
				if dd < w.splash * T: damage(S, e, dmg * 0.5, w.warhead, src)
			S.hurt_wood(t.x, t.y, w.splash * T, dmg * 0.5 * Sim.TREE_FIRE, 0.0, src.owner)
			if randf() < 0.3: S.fx("smoke", t.x, t.y, 1, 4, 8)
			S.sound("shot_" + who, src.x, src.y)
		"bullet":
			for k in int(w.get("burst", 1)):
				if t.dead: break
				var jx := (randf() - 0.5) * 8
				var jy := (randf() - 0.5) * 8
				var o := (randf() - 0.5) * 12 if k else 0.0
				S.fx("tracer", mx + o, my + o, 0.11, 0, mz).merge({src = tip, x2 = t.x + jx, y2 = t.y + jy, z2 = tz})
				S.fx("spark", t.x + jx, t.y + jy, 0.15, 0, tz)
				if w.has("mark"): t.mark_t = S.time + w.mark
				damage(S, t, dmg, w.warhead, src)
			S.sound("shot_" + who, src.x, src.y)
		_:
			var n: int = 2 if w.get("twin", false) else w.get("volley", 1)
			for k in n:   # zalp: raketalar ikki qutidan navbat bilan, 0.13 soniya oralab chiqadi
				var off := 0.0 if n == 1 else 4.0 if k % 2 else -4.0
				var sx := mx - sin(ang) * off
				var sy := my + cos(ang) * off
				var spread := T * 0.6 if w.proj == "arty" else T * 0.3 if w.proj == "grenade" else 6.0
				var tx := t.x + (randf() - 0.5) * spread
				var ty := t.y + (randf() - 0.5) * spread
				S.projectiles.append({kind = w.proj, x = sx, y = sy, sx = sx, sy = sy, tx = tx, ty = ty, tid = t.id, t = -0.13 * k if w.has("volley") else 0.0,
					dur = maxf(0.08, U.hyp(tx - mx, ty - my) / w.speed), dmg = dmg, warhead = w.warhead, splash = w.get("splash", 0.0),
					owner = src.owner, src = src.id, z0 = mz, z1 = tz})
				if w.has("quake"): S.projectiles[-1].quake = w.quake
				if w.has("stun"): S.projectiles[-1].stun = w.stun
			if aimed: S.fx("beam", mx, my, 0.18, 0, mz).merge({src = tip, x2 = t.x, y2 = t.y, z2 = tz, col = Color("bfefff")})   # aniq o'q izi
			S.sound("shot_" + who, src.x, src.y)

static func update_projectiles(S: Sim, dt: float) -> void:
	var any := false
	for p in S.projectiles:
		p.t += dt
		var t := S.get_ent(p.tid)
		if p.kind == "rocket" and t and not t.dead:
			p.tx = t.x
			p.ty = t.y
		var k := clampf(p.t / p.dur, 0, 1)
		if p.kind == "rocket" and p.t > 0 and randf() < 0.6: S.fx("smoke", p.x, p.y, 0.7, 3, lerpf(p.z0, p.z1, k))
		p.x = lerpf(p.sx, p.tx, k)
		p.y = lerpf(p.sy, p.ty, k)
		if k < 1: continue
		any = true
		var src := S.get_ent(p.src)
		var from := Vector2(src.x, src.y) if src else Vector2(p.sx, p.sy)
		if t and not t.dead and (S.is_enemy(t.owner, p.owner) or t.owner == 2):   # neytral bino, ko'prik, daraxt: faqat buyruq bilan
			if _blast_dist(p.x, p.y, t) < (t.radius + 10 if t.is_unit else 10.0):
				_quake(S, t, p)
				damage(S, t, p.dmg, p.warhead, src, p.owner, from)
		if p.splash > 0:
			var r: float = p.splash * T
			for e in S.entities:
				if e.dead or (not S.is_enemy(e.owner, p.owner) and e.id != p.get("aim", 0)) or e.id == p.tid or e.is_air(): continue
				var d := _blast_dist(p.x, p.y, e)
				if d < r and S.seen_by(p.owner, e):
					_quake(S, e, p)
					damage(S, e, p.dmg * (1 - d / r * 0.6), p.warhead, src, p.owner, from)
			S.hurt_wood(p.x, p.y, r, p.dmg, 0.6, p.owner)
			if p.has("quake"): S.fx("pulse", p.x, p.y, 0.5, r)
		var big: bool = p.kind == "arty" or p.kind == "grenade" or p.kind == "bomb"
		S.fx("exp", p.x, p.y, 0.6 if big else 0.35, 22 if p.kind == "arty" else 15 if big else 11, p.z1 if p.z1 > 20 else 0.0)
		# suvga tushdi, metallga tegdi yoki yer va bino devoriga urildi
		var wet: bool = p.z1 < 6 and S.terrain[clampi(S.tile_of(p.x, p.y), 0, S.terrain.size() - 1)] == U.Ter.WATER
		if wet: S.sound("splash", p.x, p.y)
		if big or not wet: S.sound("boom" if big else "hit" if t and t.is_unit else "dirt", p.x, p.y)
	if any: S.projectiles = S.projectiles.filter(func(p: Dictionary) -> bool: return p.t < p.dur)

## Seysmik zarba yerdagi birliklarni sekinlashtiradi
static func _quake(S: Sim, e: Ent, p: Dictionary) -> void:
	if p.has("stun") and e.infantry and not e.is_air():   # Hujum tanki: robot dovdiraydi
		e.slow_k = maxf(p.stun.slow, e.slow_k if e.slow_t > S.time else 0.0)
		e.slow_t = maxf(e.slow_t, S.time + p.stun.dur)
	if not p.has("quake") or not e.is_unit or e.mode != Pathfinder.LAND: return
	e.slow_k = maxf(p.quake.slow, e.slow_k if e.slow_t > S.time else 0.0)
	e.slow_t = maxf(e.slow_t, S.time + p.quake.dur)

## Gumbaz mashinasi yaqinidagi o'z va ittifoqchi birliklarga kamroq zarar (ikkita gumbaz qo'shilmaydi, mashinaning o'ziga ta'sir qilmaydi)
static func _dome_mult(S: Sim, t: Ent) -> float:
	for g in S.domes:
		if g != t and not g.dead and g.frozen_t <= S.time and S.team[g.owner] == S.team[t.owner] and U.hyp(g.x - t.x, g.y - t.y) <= g.def.dome.radius * T:
			return Support.info(S.players[g.owner]).mult if Support.active(S, S.players[g.owner], "veil") else g.def.dome.mult
	return 1.0

## Kuch maydoni generatori yaqinidagi o'z binolariga kamroq zarar
static func _field_mult(S: Sim, b: Ent) -> float:
	if S.players[b.owner].low_power or not S.players[b.owner].counts.has("forcegen"): return 1
	for g in S.entities:
		if g.kind == "forcegen" and not g.dead and g.owner == b.owner and g.built >= 1 and U.hyp(g.x - b.x, g.y - b.y) <= g.def.field.radius * T: return g.def.field.mult
	return 1

## Yerdagi texnikaga yondan (60–120°) va orqadan urilganda. Tepadan tushadigan (artilleriya, havo) zarbalarga tegishli emas
const SIDE_MULT := 1.15
const REAR_MULT := 1.3

static func facing_mult(t: Ent, from: Vector2) -> float:
	var a := absf(U.ang_diff(t.dir, atan2(from.y - t.y, from.x - t.x)))
	return 1.0 if a < PI / 3 else SIDE_MULT if a < PI * 2 / 3 else REAR_MULT

static func _place_mult(S: Sim, t: Ent, warhead: String, src: Ent, from: Vector2) -> float:
	var m := 1.0
	if S.sheltered(t) and warhead != "fire" and warhead != "super": m *= Sim.COVER_MULT
	if src == null: return m
	if S.above(src, t):
		m *= Sim.HIGH_DMG
		if t.owner != 2: src.spot[t.owner] = S.time + 2   # tepadan otgan o'zini fosh qiladi
	if _rammable(t) and from != Vector2.INF and warhead != "artillery" and not src.is_air(): m *= facing_mult(t, from)
	return m

## src yo'q bo'lsa (o'lgan yoki superqurol) p_owner va p_from ishlatiladi
## Jang sur'ati: birliklar oladigan zarar hammaga bir xil ko'paytiriladi (kuch nisbati o'zgarmaydi, otishma tezroq hal bo'ladi)
const PACE := 1.4

static func damage(S: Sim, t: Ent, raw: float, warhead: String, src: Ent, p_owner := -1, p_from := Vector2.INF) -> void:
	if t.dead: return
	if t.kind == "tree":
		var k := Sim.TREE_FIRE if warhead == "fire" else 1.0
		if t.def == Sim.ROCK_DEF: k = 0.25 if warhead == "fire" or warhead == "bullet" else 1.0   # o'q va olov toshga kuchsiz
		S.hurt_tree(t.id, raw * k, Vector2(src.x, src.y) if src else p_from, src.owner if src else p_owner)
		return
	var owner := src.owner if src else p_owner
	var from := Vector2(src.x, src.y) if src and p_from == Vector2.INF else p_from
	var amt: float = raw * DB.c.WARHEAD[warhead].get(t.armor, 1.0)
	if t.kind == "house": amt /= t.floors
	if amt <= 0: return
	if t.is_unit: amt *= (1.0 if warhead == "super" else PACE) * (1 - 0.1 * t.rank()) * (minf(S.players[t.owner].up("armor"), S.players[t.owner].up("body")) if t.infantry else S.players[t.owner].up("armor"))
	if t.mark_t > S.time: amt *= 1.25
	if t.is_unit and t.def.has("evade") and t.moving() and warhead != "super": amt *= t.def.evade   # Tezkor tank: yurib ketayotganda
	if t.dig >= 1:   # qalqon oldindan saqlaydi, tepadan tushgan snaryad esa qimirlamay turganga to'liq tegadi; olovga ta'siri yo'q
		if warhead == "artillery": amt *= t.def.dig.shell
		elif warhead != "fire" and warhead != "super": amt *= t.def.dig.armor
	amt *= _place_mult(S, t, warhead, src, from)
	if not t.is_unit and t.owner != 2:
		amt *= _field_mult(S, t) * float(S.players[t.owner].perks.get("tough", 1.0))
		if owner >= 0 and warhead != "super": amt *= S.players[owner].perks.get("raze", 1.0)
	if t.is_unit and not S.domes.is_empty() and warhead != "super": amt *= _dome_mult(S, t)
	if t.def.has("frontArmor") and from != Vector2.INF and absf(U.ang_diff(t.dir, atan2(from.y - t.y, from.x - t.x))) < 1.1: amt *= t.def.frontArmor
	if src and not src.is_unit and t.is_unit and not t.is_air() and S.players[src.owner].perks.has("chill") and src.def.get("defense", false):
		t.slow_k = maxf(S.players[src.owner].perks.chill, t.slow_k if t.slow_t > S.time else 0.0)
		t.slow_t = maxf(t.slow_t, S.time + 1)
		t.chill_t = S.time + 2
	if t.shield > 0:
		var ab := minf(t.shield, amt)
		t.shield -= ab
		amt -= ab
		if S.time - t.bub_t > 0.25:
			t.bub_t = S.time
			S.fx("bubble", t.x, t.y, 0.35, t.radius + 5)
	t.hp -= amt
	t.hit_t = S.time
	if owner >= 0 and owner != t.owner:
		if t.owner == 0 and S.time - S.last_alert > 12 and (not t.is_unit or t.kind == "harvester"):
			S.last_alert = S.time
			S.alert("Yiğuvçimiz hujumga uçradi!" if t.is_unit else "Bazamiz hujumga uçradi!", t.x, t.y)
		var bot := S.bot_of(t.owner)
		if bot and from != Vector2.INF:
			bot.attacked = from
			bot.attacked_t = S.time
			if not t.is_unit: bot.grudge = owner
		# Qarshi hujum
		if t.is_unit and src and not t.weapon.is_empty() and t.target == 0 and t.order == "idle" and t.stance != Ent.CEASE and can_hit(t.weapon, src): t.target = src.id
	if t.hp <= 0: kill(S, t, owner, src)

static func kill(S: Sim, e: Ent, killer: int, src: Ent) -> void:
	if e.dead: return
	e.dead = true
	if e.def.has("point") and e.owner == 0: S.alert(e.def.name + " yöq qilindi!", e.x, e.y)
	e.hp = 0
	var enemy := killer >= 0 and killer != e.owner
	if enemy: Support.on_kill(S, killer, e)
	if e.is_unit:
		unload(S, e, 0.5)   # mashina buzilsa, robot yarim HP bilan omon qoladi
		S.players[e.owner].stats.units_lost += 1
		if enemy:
			S.players[killer].stats.units_killed += 1
			if src and src.is_unit:
				var was := src.rank()
				src.kills += 1
				if src.owner == 0 and src.rank() > was: S.sound("rank", src.x, src.y)
		if e.infantry:
			if S.wading(e): S.fx("exp", e.x, e.y, 0.5, 9)   # suvga yiqilgani cho'kadi
			else: S.fx("corpse", e.x, e.y, 6).merge({team = e.owner, kind = e.kind, dir = e.dir})
			S.sound("botdie", e.x, e.y)
		elif e.is_air() and not e.landed:
			# urilgan samolyot alanga ichida qulaydi, yerga tekkanda portlaydi (faqat ko'rinish: hisobda u shu zahoti yo'q)
			var fall := 0.8
			var go := e.speed * 0.45 if e.moving() else 0.0
			var gx := e.x + cos(e.dir) * go
			var gy := e.y + sin(e.dir) * go
			S.fx("exp", e.x, e.y, 0.5, e.radius * 1.2, e.alt())
			S.fx("crash", e.x, e.y, fall, e.radius, e.alt()).merge({x2 = gx, y2 = gy, team = e.owner, kind = e.kind, dir = e.dir})
			S.fx("exp", gx, gy, 0.9, e.radius * 2, 0, -fall)
			S.fx("plume", gx, gy, 3, e.radius, 0, -fall)
			S.fx("scorch", gx, gy, 20, e.radius * 1.4, 0, -fall)
			S.sound("crash", e.x, e.y)   # yerga urilishi ham shu yozuvda, `fall` soniyada
		else:
			S.fx("exp", e.x, e.y, 0.9, e.radius * 2)
			if e.def.has("naval"):   # yonboshlab suvga cho'kadi (faqat ko'rinish)
				S.fx("plume", e.x, e.y, 3, e.radius)
				S.fx("exp", e.x + randf_range(-8, 8), e.y + randf_range(-8, 8), 0.7, e.radius * 1.2, 0, -0.5)
				S.fx("sink", e.x, e.y, 5.5, e.radius).merge({team = e.owner, kind = e.kind, dir = e.dir, tdir = e.tdir, side = 1 if randf() < 0.5 else -1})
				S.sound("sink", e.x, e.y)
			else:
				S.fx("scorch", e.x, e.y, 20, e.radius * 1.4)
				# yonib qolgan korpus, ichidagi o'q-dori portlashi va uchib ketgan minora (faqat ko'rinish)
				S.fx("exp", e.x + randf_range(-6, 6), e.y + randf_range(-6, 6), 0.7, e.radius * 1.3, 0, -0.3)
				S.fx("hulk", e.x, e.y, 12, e.radius).merge({team = e.owner, kind = e.kind, dir = e.dir})
				if e.has_turret:
					var a := randf() * TAU
					S.fx("toss", e.x, e.y, 0.9, e.radius).merge({x2 = e.x + cos(a) * 26, y2 = e.y + sin(a) * 26, team = e.owner, kind = e.kind, dir = e.tdir})
			S.sound("wreck", e.x, e.y)
		return
	S.mark_bld(e, 0)
	if e.kind == "bridge":
		# ustidagi yerdagi birliklar jarlikka qulaydi
		for u in S.entities:
			if u.is_unit and not u.dead and u.mode == Pathfinder.LAND and e.tiles.has(S.tile_of(u.x, u.y)): kill(S, u, killer, src)
		S.ruins.append({tiles = e.tiles, x = e.x, y = e.y, rep = 0.0})
		if e.seen: S.alert("Köprik buzildi!", e.x, e.y)
	if not e.garrison.is_empty(): evacuate(S, e)
	if e.kind != "wall": S.players[e.owner].stats.buildings_lost += 1
	if enemy and e.kind != "wall" and e.owner != 2: S.players[killer].stats.buildings_destroyed += 1
	for k in e.w * e.h + 2: S.fx("exp", (e.tx + randf() * e.w) * T, (e.ty + randf() * e.h) * T, 0.9, 18 + randf() * 14, 0, -randf() * 0.6)
	if e.kind != "wall" and e.kind != "bridge" and e.built >= 1:
		S.fx("ruin", e.x, e.y, 28).merge({team = e.owner, kind = e.kind, floors = e.floors, side = e.side})
		S.fx("plume", e.x, e.y, 4, maxi(e.w, e.h) * 9.0)
	if e.kind == "bridge":   # suv yoki jar ustida iz va korpus qolmaydi: qoldig'ini `WorldView._wreck` chizadi
		S.effects = S.effects.filter(func(f: Dictionary) -> bool: return not (f.type in ["scorch", "hulk", "corpse", "toss"] and e.tiles.has(S.tile_of(f.x, f.y))))
	else: S.fx("scorch", e.x, e.y, 30, maxi(e.w, e.h) * T * 0.6)
	S.sound("crumble" if e.kind == "wall" else "bigboom", e.x, e.y)

# ---------- Garnizon va egallash ----------
static func evacuate(S: Sim, b: Ent) -> void:
	var lost := 0
	if not b.dead and not b.garrison.is_empty(): S.sound("leave", b.x, b.y)
	for g in b.garrison:
		var p := S.path.nearest_free(b.tx + b.w / 2, b.ty + b.h, b.tx, b.ty, 12)
		if p.x < 0:
			if g.owner == 0: lost += 1
			continue
		var u := S.create_unit(g.owner, g.kind, p.x * T + T / 2.0 + (randf() - 0.5) * 10, p.y * T + T / 2.0 + (randf() - 0.5) * 10)
		u.hp = g.hp
		u.kills = g.kills
		u.vet = g.get("vet", 0)
	if lost: S.alert("Garnizondan %d ta birlik çiqa olmadi" % lost, b.x, b.y)
	b.garrison.clear()
	if not b.dead:
		b.owner = 2
		b.target = 0

## Bino yangi egaga o'tadi
static func take(b: Ent, owner: int) -> void:
	if b.side < 0 and b.owner != 2: b.side = DB.styles[b.owner]
	b.owner = owner
	b.repairing = false
	b.plus_p = -1.0   # chala kuchaytirish puli yo'qoladi, tayyori saqlanadi
	b.target = 0
	b.cap_t = 0
	b.inc_t = 0
	b.vis_key = -1   # ko'rish ro'yxati yangi ega uchun qayta hisoblanadi

## Kuzatuv minorasi: yonida faqat bir tomonning jangovar birliklari tursa, unga o'tadi
static func _hold(S: Sim, b: Ent, dt: float) -> void:
	b.scan_t -= dt
	if b.scan_t > 0: return
	b.scan_t = 0.25
	var by := -1
	for cell in S.near(b.x, b.y, T * 5.0):
		for u: Ent in cell:
			if not u.is_unit or u.dead or u.owner == 2 or u.mode != Pathfinder.LAND or u.weapon.is_empty() or dist_to(u, b) >= T * 2.5: continue
			if by >= 0 and S.is_enemy(by, u.owner): return   # bahsli: vaqt to'xtaydi
			# ittifoqchilar birga tursa: avvalgi egasi yoki egallashni boshlagani
			if by < 0 or u.owner == b.owner or (u.owner == b.cap_by and by != b.owner): by = u.owner
	if by >= 0 and b.owner != 2 and S.friends(by, b.owner): by = b.owner
	if by < 0 or by == b.owner or by != b.cap_by:
		b.cap_t = 0
		b.cap_by = by
		return
	b.cap_t += 0.25
	if b.cap_t < b.def.hold: return
	var old := b.owner
	take(b, by)
	if by == 0:
		b.seen = true
		S.notify("unit", b.def.name + " egallandi")
	elif old == 0: S.alert(b.def.name + " qöldan ketdi!", b.x, b.y)

# ---------- Robot + mashina ----------
## Robot shu mashinani boshqara oladimi (mashina bo'sh, o'ziniki va bunday tur bor)
static func can_board(u: Ent, v: Ent) -> bool:
	return u.infantry and v.def.has("crew") and v.owner == u.owner and not v.dead and v.garrison.is_empty() and DB.units.has(v.kind + "_" + u.kind)

static func _board(S: Sim, u: Ent, v: Ent) -> void:
	v.garrison.append({kind = u.kind, owner = u.owner, hp = u.hp, kills = u.kills, vet = u.vet, cool = 0.0})
	S.morph(v, v.kind + "_" + u.kind)
	S.fx("spark", v.x, v.y, 0.3, 3, 8)
	S.sound("enter", v.x, v.y)
	if v.owner == 0: S.notify("unit", v.def.name + " tayyor")

## Robot tushadi, mashina asl holiga qaytadi. k: robotga qoladigan HP ulushi. Joy bo'lmasa null
static func unload(S: Sim, v: Ent, k := 1.0) -> Ent:
	if not v.is_unit or v.garrison.is_empty(): return null
	var c := S.path.nearest_free(floori(v.x / T), floori(v.y / T), floori(v.x / T), floori(v.y / T), 4)
	if c.x < 0: return null
	var g: Dictionary = v.garrison.pop_back()
	var u := S.create_unit(v.owner, g.kind, c.x * T + T / 2.0 + (randf() - 0.5) * 10, c.y * T + T / 2.0 + (randf() - 0.5) * 10)
	u.hp = maxf(1, g.hp * k)
	u.kills = g.kills
	u.vet = g.get("vet", 0)
	if not v.dead:
		S.morph(v, v.def.hull)
		S.sound("leave", v.x, v.y)
	return u

static func _enter_ok(S: Sim, u: Ent, b: Ent) -> bool:
	if b == null or b.dead: return false
	if b.is_unit: return u.order == "enter" and can_board(u, b)
	if u.order == "enter":
		return b.def.has("garrison") and not u.flag("big") and not u.is_air() and b.garrison.size() < b.gar_cap() and (b.owner == 2 or b.owner == u.owner)
	if b.owner != u.owner and S.friends(b.owner, u.owner): return false
	return not (b.kind in ["house", "bridge", "wall"] or (b.owner == u.owner and b.hp >= b.max_hp) or (b.owner == 2 and b.kind != "workshop" and not b.def.has("point")) or b.def.has("hold"))

static func _enter_or_capture(S: Sim, u: Ent, dt: float) -> void:
	var b := S.get_ent(u.otarget)
	if not _enter_ok(S, u, b):
		S.go_idle(u)
		return
	# mashina atrofi band bo'lsa, robot markaziga yetolmay aylanib qolardi: yonida, to'siqsiz tursa, chiqaveradi
	var far := dist_to(u, b)
	if far >= T * 0.7 and not (b.is_unit and far < T * 1.5 and S.path.clear_line(Vector2(u.x, u.y), Vector2(b.x, b.y), 0, Pathfinder.LAND)):
		u.repath_t -= dt
		if u.repath_t <= 0 or not u.moving():
			u.repath_t = 1
			S.route(u, b.x, b.y)
		S.move_along(u, dt)
		return
	u.dead = true   # birlik binoga kiradi (yo'qotish emas)
	if b.is_unit:
		_board(S, u, b)
		return
	if u.order == "enter":
		b.garrison.append({kind = u.kind, owner = u.owner, hp = u.hp, kills = u.kills, vet = u.vet, cool = 0.0})
		b.owner = u.owner
		b.seen = true
		S.sound("enter", b.x, b.y)
	elif b.owner == u.owner:
		b.hp = b.max_hp
		S.sound("repair", b.x, b.y)
		if u.owner == 0: S.notify("unit", b.def.name + " ta'mirlandi")
	else:
		var old := b.owner
		take(b, u.owner)
		b.rally = Vector2.INF
		b.seen = true
		b.charge = 0
		S.players[u.owner].stats.captured += 1
		if old == 0: S.alert(b.def.name + " duşman tomonidan egallandi!", b.x, b.y)
		elif u.owner == 0: S.notify("ready", b.def.name + " egallandi!")
		S.sound("capture", b.x, b.y)

# ---------- Superqurol ----------
static func fire_super(S: Sim, b: Ent, x: float, y: float) -> bool:
	var sw: Dictionary = b.def.get("superweapon", {})
	if sw.is_empty() or b.charge < sw.charge or b.dead or b.built < 1 or b.owner == 2 or not powered(S, b): return false
	if x < 0 or y < 0 or x >= S.W * T or y >= S.H * T: return false
	if b.owner == 0 and not S.explored[S.tile_of(x, y)]: return false
	b.charge = 0
	S.sound("launch" if b.kind == "missile" else "orbital")
	S.strikes.append({kind = b.kind, x = x, y = y, t = 0.0, delay = sw.delay, dmg = sw.dmg, radius = sw.radius, owner = b.owner, done = false})
	if b.owner != 0: S.alert("%s: %s uçirdi!" % ["Duşman" if S.is_enemy(b.owner, 0) else "Ittifoqçi", sw.name.to_lower()], x, y)
	return true

static func update_strikes(S: Sim, dt: float) -> void:
	for k in S.strikes:
		k.t += dt
		if k.t < k.delay or k.done: continue
		k.done = true
		if k.kind in ["frost", "drop", "tremor", "tunnel", "cargo"]:
			Support.land(S, k)
			continue
		if k.kind == "rocks":
			S.rocks_land(k)
			continue
		var shell: bool = k.kind == "shell"   # missiyadagi artilleriya o'qi: kichik, tumanga qaramaydi
		var r: float = k.radius * T
		for e in S.entities:
			if e.dead or (e.owner != 2 and not S.is_enemy(e.owner, k.owner)) or not shell and not S.seen_by(k.owner, e): continue
			var d := _blast_dist(k.x, k.y, e)
			if d < r: damage(S, e, k.dmg * (1 - d / r * 0.55), "super", null, k.owner, Vector2(k.x, k.y))
		S.hurt_wood(k.x, k.y, r, k.dmg, 0.55, k.owner)
		for i in 5 if shell else 16:
			var a := randf() * TAU
			var rr := randf() * r
			S.fx("exp", k.x + cos(a) * rr, k.y + sin(a) * rr, 0.9, 22 + randf() * 20, 0, -randf() * 0.5)
		S.fx("shock", k.x, k.y, 1.2, r * 1.4)
		S.add_crater(k.x, k.y, r * 0.7)
		if shell: S.sound("bigboom", k.x, k.y)
		else: S.sound("nuke")
		S.shake = 6 if shell else 14
	S.strikes = S.strikes.filter(func(k: Dictionary) -> bool: return k.t < k.delay + 0.1)

## Buzilgan ko'prik yonida 20 soniya turgan muhandis uni tiklaydi
static func update_ruins(S: Sim, dt: float) -> void:
	for r in S.ruins:
		var eng: Ent = null
		for u in S.entities:
			if u.kind == "engineer" and not u.dead and U.hyp(u.x - r.x, u.y - r.y) < T * (1.6 + r.tiles.size() * 0.5): eng = u
		if eng == null:
			r.rep = 0.0
			continue
		# ostidan kema o'tayotgan bo'lsa, u chiqib ketguncha kutiladi
		if r.rep + dt >= 20 and S.entities.any(func(u: Ent) -> bool: return u.is_unit and u.naval and u.way != Pathfinder.SUB and not u.dead and r.tiles.has(S.tile_of(u.x, u.y))): continue
		r.rep += dt
		if r.rep >= 20:
			S.create_bridge(r.tiles).seen = true
			if eng.owner == 0: S.notify("ready", "Köprik tiklandi")
			S.sound("bridge", r.x, r.y)
	S.ruins = S.ruins.filter(func(r: Dictionary) -> bool: return r.rep < 20)

# ---------- Birlik ----------
static func update_unit(S: Sim, u: Ent, dt: float) -> void:
	if u.frozen_t > S.time: return
	if u.cool > 0: u.cool -= dt
	var d := u.def
	if d.has("healer"): _heal_around(S, u, dt)
	if u.rank() >= 2 and u.hp < u.max_hp: u.hp = minf(u.max_hp, u.hp + u.max_hp * 0.02 * dt)
	if d.has("shield") and S.time - u.hit_t >= d.shield.delay: u.shield = minf(d.shield.max, u.shield + d.shield.regen * dt)
	if d.has("cloak") or d.has("sub") or ambusher(S, u) or u.infantry and S.players[u.owner].perks.has("ambush"): _cloak(S, u)
	if d.has("aim") and u.moving(): u.still_t = S.time
	if d.has("ram") and S.time >= u.ram_t and (u.stance != Ent.CEASE or u.order == "attack"): _try_ram(S, u)
	# Bo'sh birlik navbatdagi buyruqqa o'tadi; o'q-dorisiz samolyot avval qayta qurollanadi
	if u.order == "idle" and not u.queue.is_empty() and not (u.plane and u.ammo <= 0): S.next_order(u)
	if (u.dug or u.dig > 0) and _digging(S, u, dt): return
	if u.order == "enter" or u.order == "capture": _enter_or_capture(S, u, dt)
	elif u.plane: _plane(S, u, dt)
	elif u.kind == "harvester": Economy.harvester(S, u, dt)
	elif d.has("healer") and u.is_air(): _nurse(S, u, dt)
	elif u.weapon.is_empty():
		if u.moving() and S.move_along(u, dt): u.order = "idle"
	else: _combat(S, u, dt)

## O'rnashgan android yoki o'tirgan artilleriya: yuriladigan buyruq kelsa qalqonini yig'ib turadi. true — shu qadamda band (o'rnashyapti yoki turyapti)
static func _digging(S: Sim, u: Ent, dt: float) -> bool:
	var g: Dictionary = u.def.dig
	if u.dug and u.order != "idle":
		var t := S.get_ent(u.otarget) if u.order == "attack" else null
		if t == null or t.dead or not _in_range(S, u, t, g.weapon):
			u.dug = false
			S.sound("brace", u.x, u.y)
	u.dig = move_toward(u.dig, 1.0 if u.dug else 0.0, dt / g.time)
	u.weapon = g.weapon if u.dig >= 1 else u.def.weapon
	return u.dig < 1 if u.dug else u.dig > 0

static func _combat(S: Sim, u: Ent, dt: float) -> void:
	var w := u.weapon
	if u.order == "attack":
		var a := S.get_ent(u.otarget)
		if a == null or a.dead or not can_hit(w, a) or not S.spots(u.owner, a): S.go_idle(u)
		else: _engage(S, u, a, dt)
		return
	var t := S.get_ent(u.target)
	if t == null or t.dead or not S.is_enemy(t.owner, u.owner) or not can_hit(w, t) or dist_to(u, t) > (u.sight + 2) * T or not S.spots(u.owner, t):
		t = null
		u.target = 0
	# "O't ochma": faqat aniq buyruq (hujum, hujumkor yurish, patrul) bilan otadi. "Joyingda tur": faqat yetgan nishonga
	var lurk := u.order == "idle" and ambusher(S, u)   # pistirma: joyidan qimirlamaydi, yashirinmaguncha otmaydi
	var hold := lurk or (u.dug or u.stance == Ent.HOLD) and u.order == "idle"
	if t and ((u.stance == Ent.CEASE and u.order != "amove") or (hold and not _in_range(S, u, t, w))):
		t = null
		u.target = 0
	u.scan_t -= dt
	if t == null and u.scan_t <= 0 and (u.stance != Ent.CEASE or u.order == "amove"):
		u.scan_t = 0.35 + randf() * 0.25
		if u.order != "move" or u.has_turret or _runs_and_guns(u):
			var near := u.order == "move" or hold
			t = find_enemy(S, u, w.range if near else u.sight, false, w, near)
			if t: u.target = t.id
	if lurk and t and not u.cloaked and _hidden(S, u):
		t = null
		u.target = 0   # yashiringach nishonni qaytadan tanlaydi
	match u.order:
		"move":
			var arrived := S.move_along(u, dt)
			if t and _runs_and_guns(u):   # piyoda robot yurib borayotib ham otadi, lekin sekinroq
				if u.cool <= 0 and _in_range(S, u, t, w):
					u.cool = w.rate * 1.5
					var was := u.dir
					u.dir = atan2(t.y - u.y, t.x - u.x)
					fire(S, u, t, w)
					u.dir = was
			elif t and not u.has_turret: u.target = 0
			elif t and _in_range(S, u, t, w):
				var ang := atan2(t.y - u.y, t.x - u.x)
				u.tdir = U.turn(u.tdir, ang, 4.5 * dt)
				if u.cool <= 0 and absf(U.ang_diff(u.tdir, ang)) < 0.15:
					u.cool = w.rate
					fire(S, u, t, w)
			if arrived:
				u.order = "idle"
				u.gx = u.x; u.gy = u.y
		"amove":
			if t:
				_engage(S, u, t, dt)
				if t.dead:
					u.target = 0
					u.clear_path()
				return
			if not u.moving():
				if U.hyp(u.x - u.ox, u.y - u.oy) < T * 1.5 or u.tries > 3:
					S.go_idle(u)
					return
				u.tries += 1
				S.route(u, u.ox, u.oy)
			if S.move_along(u, dt) and U.hyp(u.x - u.ox, u.y - u.oy) < T * 1.5: S.go_idle(u)
		_:
			# qo'riqlash: nishonni quvadi, lekin joyidan juda uzoqlashmaydi
			var away := U.hyp(u.x - u.gx, u.y - u.gy)
			if hold:
				if t: _aim_and_fire(S, u, t, dt)
				elif u.moving(): S.move_along(u, dt)
				else:
					u.gx = u.x; u.gy = u.y
			elif t:
				if away > (u.sight + 4) * T and not _in_range(S, u, t, w):
					u.target = 0
					S.route(u, u.gx, u.gy)
				else: _engage(S, u, t, dt)
			elif u.moving(): S.move_along(u, dt)
			elif away > T * 2:
				S.set_path(u, u.gx, u.gy)
				if not u.moving():
					u.gx = u.x; u.gy = u.y

## Yurayotganda ham otadigan piyodalar: snayper va uzoqqa otadiganlar to'xtab otadi
static func _runs_and_guns(u: Ent) -> bool:
	return u.infantry and not u.has_turret and not u.flag("cloak") and u.weapon.range <= 6 and u.weapon.warhead != "sniper"

## Pistirma: tezkor jangdagi snayper (missiyalar eski qoidada)
static func ambusher(S: Sim, u: Ent) -> bool:
	return u.def.has("ambush") and S.mission.is_empty()

## Yashirinishga ulguradimi: yaqinida dushman yo'q va hozir unga otilmayapti
static func _hidden(S: Sim, u: Ent) -> bool:
	return S.time - u.hit_t > 3 and not u.rev.has(1)

static func _cloak(S: Sim, u: Ent) -> void:
	var lurker := ambusher(S, u)
	var sub := u.flag("sub")
	var before := u.cloaked
	if sub: u.cloaked = S.time - u.fired_t >= 3 and (not S.in_shoal(u) or S.under_bridge(u))   # sayoz suvda yashirina olmaydi
	else:
		var p := Vector2(u.x, u.y)
		if u.still_pos == Vector2.INF or absf(p.x - u.still_pos.x) + absf(p.y - u.still_pos.y) > 0.3: u.still_t = S.time
		u.still_pos = p
		u.cloaked = not S.wading(u) and S.time - u.still_t >= 2 and S.time - u.fired_t >= ((u.def.ambush.wood if S.in_cover(u) else u.def.ambush.hide) if lurker else 2) and (lurker or u.def.has("cloak") or S.in_cover(u))   # Chayon darasi robotlari faqat o'rmonda
	u.rev.fill(false)
	if not u.cloaked and not lurker: return
	var near := 2 if sub or lurker and S.in_cover(u) else 3
	if u.cloaked and not before and (lurker or u.def.has("cloak")) and u.owner == 0: S.sound("cloak", u.x, u.y)
	for cell in S.near(u.x, u.y, T * 12.0):
		for e: Ent in cell:
			if e.dead or not S.is_enemy(e.owner, u.owner) or u.rev[e.owner]: continue
			if dist_to(u, e) < maxf(near, e.def.get("detect", 0)) * T: for o in S.sides: if S.friends(o, e.owner): u.rev[o] = true

static func _try_ram(S: Sim, u: Ent) -> void:
	var list: Array = []
	for cell in S.near(u.x, u.y, T * 3.0): list.append_array(cell)
	for e: Ent in list:
		if e.dead or not S.is_enemy(e.owner, u.owner) or not _rammable(e) or U.hyp(e.x - u.x, e.y - u.y) > u.radius + e.radius + 6: continue
		u.ram_t = S.time + u.def.ram.cd
		var a := atan2(e.y - u.y, e.x - u.x)
		S.fx("exp", (u.x + e.x) / 2, (u.y + e.y) / 2, 0.4, 14)
		S.fx("shock", e.x, e.y, 0.4, T * 0.8)
		S.sound("ram", e.x, e.y)
		damage(S, e, u.def.ram.dmg, "ram", u)
		if not e.dead: S._try_shift(e, cos(a) * 6, sin(a) * 6)
		return

## Bu ta'mirchi shu birlikni tuzata oladimi: Kvadrokopter — robotlarni, Ta'mirchi-mex — texnikani
static func _mends(u: Ent, e: Ent) -> bool:
	if e.dead or e == u or not e.is_unit or e.owner != u.owner or e.hp >= e.max_hp: return false
	return not e.infantry and not e.is_air() if u.def.healer.has("vehicles") else e.infantry

static func _heal_around(S: Sim, u: Ent, dt: float) -> void:
	var r: float = u.def.healer.radius * T
	for cell in S.near(u.x, u.y, r + T):
		for e: Ent in cell:
			if not _mends(u, e) or U.hyp(e.x - u.x, e.y - u.y) > r: continue
			if u.is_air():   # ikki Kvadrokopter bir robotda qo'shilmaydi
				if e.mend_t == S.time: continue
				e.mend_t = S.time
			e.hp = minf(e.max_hp, e.hp + u.def.healer.rate * dt)
			if randf() < dt * 2: S.fx("heal", e.x, e.y, 0.8, 0, 10)

# ---------- Kvadrokopter ----------
const NURSE := 7.0        # bo'sh turganda joyidan shuncha katakkacha yaradorga boradi

## Eng og'ir yarador (yaqini afzal); boshqa Kvadrokopter band qilgani oxirgi navbatda
static func _patient(S: Sim, u: Ent, from: Vector2, reach: float) -> Ent:
	var taken := {}
	for e in S.entities: if e != u and e.kind == u.kind and e.owner == u.owner and not e.dead and e.order != "move": taken[e.otarget] = true
	var best: Ent = null
	var top := INF
	for cell in S.near(from.x, from.y, reach + T):
		for e: Ent in cell:
			if not _mends(u, e) or U.hyp(e.x - from.x, e.y - from.y) > reach: continue
			var v := e.hp / e.max_hp + U.hyp(e.x - u.x, e.y - u.y) / (T * NURSE) * 0.5 + (2.0 if taken.has(e.id) else 0.0)
			if v < top:
				top = v
				best = e
	return best

## Kvadrokopterga xavf: yaqinida ko'rinib turgan qurolli dushman bor, o'zinikilar esa undan uzoqda
static func _exposed(S: Sim, u: Ent) -> bool:
	var danger := false
	for cell in S.near(u.x, u.y, T * 7):
		for e: Ent in cell:
			if e.dead or e.weapon.is_empty(): continue
			var d := U.hyp(e.x - u.x, e.y - u.y)
			if e.owner == u.owner or S.friends(e.owner, u.owner):
				if e.is_unit and d < T * 4: return false
			elif d < T * 7 and S.is_enemy(e.owner, u.owner) and S.spots(u.owner, e): danger = true
	return danger

## Chekinadigan joy: eng yaqin qurolli o'z birligi (dushman yonidagisi emas) yoki binosi
static func _shelter_of(S: Sim, u: Ent) -> Ent:
	var best: Ent = null
	var bd := INF
	for e in S.entities:
		if e.owner != u.owner or e.dead or e == u or e.kind == "wall" or (e.is_unit and (e.weapon.is_empty() or e.is_air() or e.naval)): continue
		var d := U.hyp(e.x - u.x, e.y - u.y)
		if d > T * 4 and d < bd:
			bd = d
			best = e
	return best

## Hujumkor yurishda yo'l boshlovchi: manzilga eng yaqin turgan qurolli o'z birligi
static func _leader(S: Sim, u: Ent) -> Ent:
	var best: Ent = null
	var bd := INF
	for cell in S.near(u.x, u.y, T * 12):
		for e: Ent in cell:
			if not e.is_unit or e.owner != u.owner or e.dead or e.weapon.is_empty() or e.is_air() or e.naval or U.hyp(e.x - u.x, e.y - u.y) > T * 12: continue
			var d := U.hyp(e.x - u.ox, e.y - u.oy)
			if d < bd:
				bd = d
				best = e
	return best

## Yaradorni o'zi topib boradi, tuzatgach joyiga qaytadi; hujumkor yurishda jang qilayotgan robotlardan o'tib ketmaydi
static func _nurse(S: Sim, u: Ent, dt: float) -> void:
	if u.order == "move":   # aniq buyruq: chalg'imaydi
		if S.move_along(u, dt): S.go_idle(u)
		u.otarget = 0
		return
	var march := u.order == "amove"
	var hold := u.stance == Ent.HOLD and not march
	if u.scan_t <= dt and not hold and _exposed(S, u):   # yolg'iz qolib dushmanga uchib bormaydi
		var s := _shelter_of(S, u)
		if s:
			S.order_move(u, s.x, s.y)
			u.otarget = 0
			u.scan_t = 0.4
			return
	var here := Vector2(u.x, u.y)
	var post := here if march else Vector2(u.gx, u.gy)
	var reach := NURSE * T
	var t := S.get_ent(u.otarget)
	if t and (not _mends(u, t) or U.hyp(t.x - post.x, t.y - post.y) > reach + T): t = null
	u.scan_t -= dt
	if u.scan_t <= 0:
		u.scan_t = 0.4
		var o: Ent = null if hold else _patient(S, u, post, reach)
		# boshlagan yaradorini faqat ancha og'irrog'i uchun tashlaydi
		if t == null or o and o.hp / o.max_hp < t.hp / t.max_hp - 0.3: t = o
	u.otarget = t.id if t and not hold else 0
	if u.otarget:
		var d := U.hyp(t.x - u.x, t.y - u.y)
		if d > T * 1.5:
			u.repath_t -= dt
			if u.repath_t <= 0 or not u.moving():
				u.repath_t = 0.4
				S.set_path(u, t.x, t.y)
			S.move_along(u, dt)
		else: u.clear_path()
		return
	if march:
		if u.scan_t > 0.4 - dt * 1.5 or not u.moving():
			# qurollilardan ikki katak orqada yuradi; ular jang qilsa yoki to'xtasa, kutadi
			var lead := _leader(S, u)
			if lead and (lead.target or U.hyp(u.x - u.ox, u.y - u.oy) < U.hyp(lead.x - u.ox, lead.y - u.oy) + T * 2):
				u.clear_path()
				if lead.order == "idle" and lead.target == 0: S.go_idle(u)
				return
			if lead == null and S.bot_of(u.owner):   # raqibda hamrohi yo'q: uyiga qaytadi
				var s := _shelter_of(S, u)
				if s: S.order_move(u, s.x, s.y)
				return
		if not u.moving(): S.set_path(u, u.ox, u.oy)
		if S.move_along(u, dt) and U.hyp(u.x - u.ox, u.y - u.oy) < T * 1.5: S.go_idle(u)
	elif u.moving(): S.move_along(u, dt)
	elif not hold and U.hyp(u.x - u.gx, u.y - u.gy) > T: S.set_path(u, u.gx, u.gy)

# ---------- Samolyotlar ----------
## Aerodromda yana samolyot sig'adimi (u — hisobga olinmaydigan samolyotning o'zi)
static func has_pad(S: Sim, b: Ent, u: Ent = null) -> bool:
	var n := 0
	for e in S.entities: if e.plane and e != u and not e.dead and e.home == b.id: n += 1
	return n < 4

## Eng yaqin bo'sh joyli Aerodrom; hammasi to'la bo'lsa null
static func free_airfield(S: Sim, owner: int, x: float, y: float, u: Ent = null) -> Ent:
	var best: Ent = null
	var bd := INF
	for b in S.entities:
		if b.kind != "airfield" or b.dead or b.owner != owner or b.built < 1: continue
		var d := U.hyp(b.x - x, b.y - y)
		if d < bd and has_pad(S, b, u):
			bd = d
			best = b
	return best

## Samolyotning uyi: o'z maydonchasi bo'lsa o'zgarmaydi, bo'lmasa bo'sh joyli Aerodromga ko'chadi
static func _home_of(S: Sim, u: Ent) -> Ent:
	var h := S.get_ent(u.home)
	if h and (h.dead or h.owner != u.owner or h.kind != "airfield"): h = null
	if h and (u.pad >= 0 and u.pad < 4 or has_pad(S, h, u)): return h
	var b := free_airfield(S, u.owner, u.x, u.y, u)
	if b == null:
		if h: return h   # hammasi to'la: o'rtadagi zaxira joy
		for e in S.entities:
			if e.kind == "airfield" and not e.dead and e.owner == u.owner and e.built >= 1:
				b = e
				break
	u.home = b.id if b else 0
	u.pad = -1
	u.going_home = false
	return b

## Aerodromdagi to'rtta maydoncha markazi (piksel, bino markazidan; modeldagi chiziqlar shu yerda), oxirgisi — joy yetmaganda
const SLOTS: Array[Vector2] = [Vector2(28, 16), Vector2(-10, 16), Vector2(28, -16), Vector2(-10, -16), Vector2(9, 0)]
const PARK := PI / 2      # qo'ngan samolyot yo'nalishi: hammasi bir tomonga qaraydi

## Samolyotning o'z joyi: boshqasi uchib ketsa yoki yo'q bo'lsa ham o'zgarmaydi
static func _slot(S: Sim, u: Ent, h: Ent) -> Vector2:
	if u.pad < 0 or u.pad >= 4:
		var used := {}
		for e in S.entities: if e != u and e.is_unit and not e.dead and e.home == h.id: used[e.pad] = true
		u.pad = 4
		for k in 4:
			if not used.has(k):
				u.pad = k
				break
	return Vector2(h.x, h.y) + SLOTS[u.pad]

static func _plane(S: Sim, u: Ent, dt: float) -> void:
	if u.order == "move" or (u.order != "idle" and u.ammo > 0):
		if u.landed: S.sound("takeoff", u.x, u.y)
		u.landed = false
		u.rearm_t = 0
		u.going_home = false
		if u.order == "move":
			if S.move_along(u, dt):
				u.order = "idle"
				# boshqa Aerodrom ustiga yuborilsa va joy bo'lsa, endi o'sha yerda turadi
				for b in S.entities:
					if b.kind == "airfield" and b.id != u.home and not b.dead and b.owner == u.owner and b.built >= 1 and dist_to(u, b) < T and has_pad(S, b, u):
						u.home = b.id
						u.pad = -1
						break
		elif u.def.has("bomb"): _bomber(S, u, dt)
		else:
			_combat(S, u, dt)
			if u.ammo <= 0: S.go_idle(u)
		return
	if u.order != "idle":
		u.order = "idle"
		u.target = 0
	var h := _home_of(S, u)
	if h == null:
		u.clear_path()
		u.landed = false
		return
	var sp := _slot(S, u, h)
	var dd := U.hyp(sp.x - u.x, sp.y - u.y)
	if dd > 6 and dd < T * 2:
		var st := minf(dd, u.speed * 0.4 * dt)
		u.x += (sp.x - u.x) / dd * st
		u.y += (sp.y - u.y) / dd * st
		u.dir = U.turn(u.dir, PARK, 3 * dt)
		u.landed = false
		u.clear_path()
		u.going_home = false
		return
	if dd > 6:
		u.landed = false
		if not u.going_home or not u.moving():
			S.set_path(u, sp.x, sp.y)
			u.going_home = true
		S.move_along(u, dt)
		return
	u.clear_path()
	if not u.landed: S.sound("land", u.x, u.y)
	u.landed = true
	u.dir = U.turn(u.dir, PARK, 3 * dt)
	u.going_home = false
	u.x = sp.x; u.y = sp.y; u.gx = u.x; u.gy = u.y
	if u.ammo < u.def.ammo:
		u.rearm_t += dt * (0.5 if S.players[u.owner].low_power else 1.0) * (0.0 if h.plus_p >= 0 else 2.0 if h.plus else 1.0)
		if u.rearm_t >= u.def.rearm:
			u.ammo = int(u.def.ammo)
			u.rearm_t = 0

static func _bomber(S: Sim, u: Ent, dt: float) -> void:
	var t: Ent
	if u.order == "attack":
		t = S.get_ent(u.otarget)
		if t == null or t.dead or t.is_air() or not S.spots(u.owner, t):
			S.go_idle(u)
			return
	else:
		t = find_enemy(S, u, u.sight, false, {canAir = false})
		if t == null:
			if U.hyp(u.ox - u.x, u.oy - u.y) < T:
				S.go_idle(u)
				return
			if not u.moving(): S.set_path(u, u.ox, u.oy)
			S.move_along(u, dt)
			return
	if U.hyp(t.x - u.x, t.y - u.y) > T * 0.8:
		u.repath_t -= dt
		if u.repath_t <= 0 or not u.moving():
			u.repath_t = 0.3
			S.set_path(u, t.x, t.y)
		S.move_along(u, dt)
		return
	var b: Dictionary = u.def.bomb
	for i in int(b.count):
		var off: float = (i - (b.count - 1) / 2.0) * b.spacing * T
		S.projectiles.append({kind = "bomb", x = u.x, y = u.y, sx = u.x, sy = u.y, tx = t.x + cos(u.dir) * off, ty = t.y + sin(u.dir) * off, tid = 0,
			t = -i * 0.08, dur = 0.45, aim = t.id, dmg = b.dmg * (1 + 0.25 * u.rank()), warhead = "artillery", splash = b.splash, owner = u.owner, src = u.id, z0 = 38.0, z1 = 0.0})
	S.sound("shot_bomber", u.x, u.y)
	u.ammo = 0
	u.fired_t = S.time
	S.go_idle(u)

# ---------- Bino ----------
## Mudofaa binosi ishlay oladimi: energiya bor, batareya tugamagan yoki unga energiya kerak emas. Missiyalarda eski qoida (sekinroq otadi)
static func powered(S: Sim, b: Ent) -> bool:
	var p := S.players[b.owner]
	return not p.low_power or p.batt > 0 or b.def.power >= 0 or not S.mission.is_empty()

static func _pace_of(S: Sim, b: Ent) -> float:
	return 0.35 if S.players[b.owner].low_power and b.def.power < 0 and not S.mission.is_empty() else 1.0

static func update_building(S: Sim, b: Ent, dt: float) -> void:
	if b.built < 1:
		b.built = minf(1, b.built + dt / 1.5)
		return
	var d := b.def
	var p := S.players[b.owner]
	if d.has("hold"): _hold(S, b, dt)
	# egasiz nuqta o'zini tiklaydi, lekin o'q ostida emas
	if d.has("point") and b.owner == 2 and S.time - b.hit_t > 8: b.hp = minf(b.max_hp, b.hp + b.max_hp * 0.01 * dt)
	if b.repairing: Economy.repair(p, b, dt)
	if b.plus_p >= 0:   # kuchaytirilayotgan bino ishlamaydi
		Economy.plus_step(S, p, b, dt)
		return
	if b.owner != 2:
		if d.has("income"): Economy.income(S, p, b, dt)
		if d.has("repairArm"): Economy.repair_arm(S, b, dt)
		if d.has("superweapon"):
			var full: float = d.superweapon.charge
			var before := b.charge
			if not p.low_power: b.charge = minf(full, b.charge + dt)
			if before < full and b.charge >= full:
				if b.owner == 0: S.notify("ready", d.superweapon.name + " tayyor!", "armed")
				elif S.is_enemy(b.owner, 0): S.alert("Duşman superquroli tayyor!", b.x, b.y)
		if d.has("pulse"): _pulse(S, p, b, dt)
	if not b.garrison.is_empty(): _garrison(S, b, dt)
	if b.weapon.is_empty(): return
	if not powered(S, b):   # energiyasiz minora otmaydi va nishon qidirmaydi
		b.target = 0
		b.lock = 0
		return
	if b.cool > 0: b.cool -= dt * _pace_of(S, b)
	var t := S.get_ent(b.target)
	if t == null or t.dead or not S.is_enemy(t.owner, b.owner) or not _in_range(S, b, t, b.weapon) or not S.spots(b.owner, t):
		t = null
		b.target = 0
	b.scan_t -= dt
	var rail: bool = b.weapon.proj == "rail"
	if (t == null or rail and b.cool > CHARGE + 0.4) and b.scan_t <= 0:   # relsli to'p har o'qdan keyin nishonni qayta tanlaydi
		b.scan_t = 0.4
		t = _rail_target(S, b) if rail else find_enemy(S, b, b.weapon.range, true, b.weapon, true)
		if t: b.target = t.id
	if t: _aim_and_fire(S, b, t, dt)
	else: b.lock = 0

static func _pulse(S: Sim, p: Player, b: Ent, dt: float) -> void:
	if not powered(S, b): return
	b.cool -= dt * _pace_of(S, b)
	if b.cool > 0: return
	var pl := Economy.pulse_of(b)
	var hits: Array[Ent] = []
	for e in S.entities:
		if e.is_unit and not e.dead and e.mode == Pathfinder.LAND and S.is_enemy(e.owner, b.owner) and U.hyp(e.x - b.x, e.y - b.y) < pl.radius * T: hits.append(e)
	b.cool = 0.3 if hits.is_empty() else float(pl.rate)
	if hits.is_empty(): return
	S.fx("pulse", b.x, b.y, 0.7, pl.radius * T)
	S.sound("pulse", b.x, b.y)
	for e in hits:
		e.slow_t = S.time + pl.dur
		e.slow_k = pl.slow
		damage(S, e, pl.dmg, "pulse", b)

static func _garrison(S: Sim, b: Ent, dt: float) -> void:
	var max_r := 0.0
	for g in b.garrison:
		var gw: Dictionary = DB.units[g.kind].get("weapon", {})
		if not gw.is_empty(): max_r = maxf(max_r, gw.range + 1)
	var t := S.get_ent(b.target)
	if t == null or t.dead or not S.is_enemy(t.owner, b.owner) or dist_to(b, t) > max_r * T or not S.spots(b.owner, t):
		t = null
		b.target = 0
	b.scan_t -= dt
	if t == null and b.scan_t <= 0:
		b.scan_t = 0.4
		t = find_enemy(S, b, max_r, true, {})
		if t: b.target = t.id
	for g in b.garrison:
		g.cool -= dt
		if t == null or g.cool > 0: continue
		var w: Dictionary = DB.units[g.kind].get("weapon", {})
		if w.is_empty() or not can_hit(w, t) or dist_to(b, t) > (w.range + 1) * T: continue
		g.cool = w.rate * (0.9 + randf() * 0.2)
		b.tdir = atan2(t.y - b.y, t.x - b.x)
		var k := b.kills
		b.kills = g.kills + g.get("vet", 0)
		fire(S, b, t, w, Vector2(b.x + (randf() - 0.5) * T, b.y + (randf() - 0.5) * T), g.kind)
		b.kills = k
		if t.dead:
			g.kills += 1
			break
