class_name Support
## Koloniya yordami: tekin, lekin faqat tirik maxsus obyekt va Tadqiqot markazi bilan ishlaydi.
## Shkala (Player.sup) vaqt bilan to'ladi, dushman obyekti yo'q qilinsa — tezroq. Ma'lumoti balance.json PERKS da
## (jang boshida Player.perks ga olinadi; kampaniya va eski saqlashlarda bo'sh, ya'ni hech narsa o'zgarmaydi).

const T := U.TILE
const DROP := 4            # desantdagi robotlar soni
const GUNS := 4            # zarbada qatnashadigan bunkerlar (har biri 2 tadan snaryad)

static func info(p: Player) -> Dictionary:
	return p.perks.get("support", {})

static func objects(S: Sim, owner: int) -> Array[Ent]:
	var out: Array[Ent] = []
	var kind: String = info(S.players[owner]).get("from", "")
	for e in S.entities: if e.kind == kind and e.owner == owner and not e.dead and (e.is_unit or e.built >= 1): out.append(e)
	return out

## Bo'sh satr — shkala to'lyapti yoki tayyor
static func why(S: Sim, owner: int) -> String:
	if not Economy.has_tech(S, owner): return "Kerak: " + DB.buildings.tech.name
	return "" if not objects(S, owner).is_empty() else "Kerak: " + DB.def_of(info(S.players[owner]).from).name

static func ready(p: Player) -> bool:
	return p.sup_on and p.sup >= info(p).full

## Soniyada bir marta
static func update(S: Sim) -> void:
	for p in S.players:
		if p.perks.is_empty() or p.lost: continue
		p.sup_on = why(S, p.owner) == ""
		if p.sup_on: _add(S, p, 1.0)

static func _add(S: Sim, p: Player, v: float) -> void:
	var full: float = info(p).full
	if p.sup >= full: return
	p.sup = minf(full, p.sup + v)
	if p.sup >= full and p.owner == 0: S.notify("ready", info(p).name + " tayyor!", "armed")

## Yo'q qilingan dushman obyektining narxi shkalani suradi: $25 — bir soniya
static func on_kill(S: Sim, killer: int, e: Ent) -> void:
	var p := S.players[killer]
	if p.sup_on and e.owner != 2 and S.is_enemy(e.owner, killer): _add(S, p, float(e.def.get("cost", 0)) / 25.0)

## Joy hozir ko'rinib turishi kerak: yordamni maxsus obyekt yoki qo'shin yo'naltiradi
static func bad_spot(S: Sim, owner: int, x: float, y: float) -> String:
	if x < 0 or y < 0 or x >= S.W * T or y >= S.H * T: return "Xarita taşqarisi"
	var i := S.tile_of(x, y)
	if not S.vis[owner][i]: return "Bu joy hozir körinmayapti"
	if info(S.players[owner]).id == "drop" and not S.path.passable(i, Pathfinder.LAND): return "Bu yerga tuşib bölmaydi"
	return ""

## Bo'sh satr — ishga tushdi, aks holda sababi
static func use(S: Sim, owner: int, x := 0.0, y := 0.0) -> String:
	var p := S.players[owner]
	if p.perks.is_empty(): return "-"
	var d := info(p)
	var no := why(S, owner)
	if no == "" and p.sup < d.full: no = "Hali tayyor emas"
	if no == "" and d.aim: no = bad_spot(S, owner, x, y)
	if no != "": return no
	p.sup = 0.0
	match d.id:
		"frost":
			S.strikes.append({kind = "frost", x = x, y = y, t = 0.0, delay = 1.0, dmg = 0.0, radius = d.radius, owner = owner, done = false, dur = d.dur})
			S.sound("frost", x, y)
		"drop":
			S.strikes.append({kind = "drop", x = x, y = y, t = 0.0, delay = 2.5, dmg = 0.0, radius = 1.5, owner = owner, done = false})
			S.sound("drop", x, y)
		"barrage":
			var n := 0
			for b: Ent in objects(S, owner).slice(0, GUNS):
				b.tdir = atan2(y - b.y, x - b.x)
				S.sound("shot_howitzer", b.x, b.y)
				for k in 2:
					var a := randf() * TAU
					var r: float = randf() * T * 1.6 if n else 0.0
					S.strikes.append({kind = "shell", x = x + cos(a) * r, y = y + sin(a) * r, t = 0.0, delay = 1.4 + n * 0.3, dmg = d.dmg, radius = 1.6, owner = owner, done = false})
					n += 1
		"rush":
			p.rush_t = S.time + d.dur
			for e in S.entities:
				if e.owner == owner and not e.dead and rushes(e): S.fx("pulse", e.x, e.y, 0.5, e.radius * 1.6)
			var b := objects(S, owner)[0]
			S.sound("rush", b.x, b.y)
	if owner != 0 and (d.aim or S.is_enemy(owner, 0)):
		var text := "%s: %s!" % ["Duşman" if S.is_enemy(owner, 0) else "İttifoqçi", d.name]
		if d.aim: S.alert(text, x, y)
		else: S.alert(text)
	return ""

## Jangovar yer texnikasi (yig'uvchi va Ko'chma shtabdan tashqari): tezlik afzalligi va cheklovi shunga tegishli
static func rushes(e: Ent) -> bool:
	return e.is_unit and e.mode == Pathfinder.LAND and not e.infantry and not e.weapon.is_empty()

## Muzlatish va desant (snaryad — oddiy zarba, Combat.update_strikes)
static func land(S: Sim, k: Dictionary) -> void:
	if k.kind == "frost":
		var r: float = k.radius * T
		S.fx("shock", k.x, k.y, 0.8, r)
		for e in S.entities:
			if not e.is_unit or e.dead or e.is_air() or not S.is_enemy(e.owner, k.owner) or U.hyp(e.x - k.x, e.y - k.y) > r: continue
			e.frozen_t = maxf(e.frozen_t, S.time + k.dur)
			S.fx("bubble", e.x, e.y, k.dur, e.radius + 4)
		return
	var tx := int(k.x / T)
	var ty := int(k.y / T)
	for i in DROP:
		var u := S.create_unit(k.owner, "rifle", (tx + 0.3 + 0.4 * (i % 2)) * T, (ty + 0.3 + 0.4 * (i / 2)) * T)
		u.dir = i * TAU / DROP
		S.fx("smoke", u.x, u.y, 0.8, 6)
		var bot := S.bot_of(k.owner)
		if bot: bot.dropped(u, k.x, k.y)
	S.sound("leave", k.x, k.y)
