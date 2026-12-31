extends "res://tests/suite.gd"
## Atlas, kadrlar, ovoz, ikonka va shrift to'liqligi; silliq harakat, tuman va radar hisobi (oynasiz)

const TESTS := {
	obhavo = KERAK,
	devor = KERAK,
	spritelar = KERAK,
	fraksiyalar = KERAK,
	kadrlar = KERAK,
	mavzular = KERAK,
	ormon_detallari = KERAK,
	koprik_uslubi = KERAK, relyef = KERAK,
	kursorlar = KERAK,
	kesim_jadvali = KERAK,
	yollar = KERAK,
	effektlar = KERAK,
	shikast = KERAK,
	tiqilinch = KERAK,
	ovozlar = KERAK,
	ikonkalar = KERAK,
	tasvirlar = KERAK,
	shriftlar = KERAK,
	tuman_ruda = KERAK,
	yaqin_atrof = KERAK,
	ravonlik = KERAK,
	ruda_qazish = KERAK,
	ruda_korinishi = KERAK,
	qatlamlar = KERAK,
	tepalik_orti = KERAK,
}

func spritelar() -> void:
	for kind: String in DB.units:
		var e := Ent.new()
		e.is_unit = true; e.kind = kind; e.def = DB.units[kind]; e.infantry = e.def.get("infantry", false)
		for owner in 2:   # 0 — Shimol, 1 — Legion ko'rinishi; ranglarni shader beradi
			e.owner = owner
			ok(Sprites.has(Sprites.unit_key(e, 0.0)), "sprite yo'q: " + Sprites.unit_key(e, 0.0))
			if not e.infantry and Sprites.models[Sprites.look(e)].turret != null: ok(Sprites.has("ut|%s|0|5|1" % Sprites.look(e)), "minora sprite'i yo'q: " + kind)
	for kind: String in DB.buildings:
		if kind == "bridge": continue
		for owner in 2: _building_sprites(Sprites.skin(kind if kind != "wall" else "wall0", owner))

func _building_sprites(k: String) -> void:
	ok(Sprites.has("b|%s|0|5|0|0|0" % k), "bino sprite'i yo'q: " + k)
	var m: Dictionary = Sprites.models[k]
	ok(m.turret == null or m.muzzle[0] > 3 and m.muzzle[0] < 45, "stvol uchi topilmadi: %s %s" % [k, m.get("muzzle")])
	if m.part != null: for f in 32: ok(Sprites.has("bp|%s|0|%d" % [k, f]), "aylanuvchi qism kadri yo'q: %s %d" % [k, f])

## Ikki fraksiyaning umumiy obyektlari har xil: Legionda o'z modeli, ikonkasi va tasviri bor; egallangan bino asl ko'rinishida qoladi
func fraksiyalar() -> void:
	for kind: String in DB.units.keys() + DB.buildings.keys():
		var d := DB.def_of(kind)
		if d.has("faction") or d.has("colony") or d.has("pilot") or d.get("neutral", false) or kind in ["bridge", "house", "workshop", "derrick", "watchtower"]: continue
		var k := Sprites.skin(kind, 1)
		if kind == "wall": k = "wall_l"
		ok(k != kind, "Legionda o'z ko'rinishi yo'q: " + kind)
		ok(Sprites.skin(kind, 0) == kind, "Shimol ko'rinishi o'zgargan: " + kind)
		ok(PortraitCard.picture(k) != null and PortraitCard.picture(k).get_size() == Vector2(256, 256), "Legion tasviri yo'q: " + k)
		ok(not kind in Sprites.ui.icons or k in Sprites.ui.icons, "Legion ikonkasi yo'q: " + k)
	for i in 16: ok(Sprites.has("b|%s|0|5|0|0|0" % Sprites.skin("wall%d" % i, 1)) and Sprites.skin("wall%d" % i, 1) != "wall%d" % i, "Legion devori yo'q: %d" % i)
	var S := Sim.new(5, 48, 0, "normal", "", "", false, false)
	var b := S.create_building(1, "power", 20, 20)
	ok(Sprites.look(b) == "power_l", "dushman binosi Legionniki emas")
	ok(DB.tint(0) - 1 == DB.HOME[0] and DB.tint(1) - 1 == DB.HOME[1] and DB.icon_row(0) == 0 and DB.icon_row(1) == DB.HOME[1], "odatdagi ranglar")
	ok(Sprites.icons.get_height() == DB.HUES.size() * 48, "sariq ikonkalar qatori yo'q")
	var lb := Lobby.new({players = [{faction = 0, colony = "", difficulty = "normal", team = 0, color = 0, pos = 0}, {faction = 1, colony = "", difficulty = "normal", team = 1, color = 1, pos = 1}]})
	ok(lb.rows[1].color == DB.HOME[1] and lb.rows[0].color == 0, "eski tanlovdagi Legion rangi yangilanmadi")
	lb.free()
	Combat.take(b, 0)
	ok(Sprites.look(b) == "power_l" and b.owner == 0, "egallangan bino ko'rinishi o'zgardi")
	var back := Sim.restore(bytes_to_var(var_to_bytes(S.serialize())))
	ok(Sprites.look(back.get_ent(b.id)) == "power_l", "ko'rinish saqlanmadi")
	var team := Sim.new(5, 96, 0, "normal", "", "", true, true, 3, _lobby(4, [0, 0, 1, 1]))
	for o in team.sides: ok(DB.styles[o] == team.players[o].faction, "ega %d ko'rinishi fraksiyasiga mos emas" % o)

## Yurish, og'ish va qo'nish kadrlari masofaga mos; birlik har holatda chiziladi
func kadrlar() -> void:
	var S := Sim.new(5, 48, 0, "normal", "", "", false, false)
	var v := WorldView.new()
	v.S = S
	v.clock = 0.0
	var both: Array = []   # [tur, ega]: umumiy turlar ikkala fraksiya ko'rinishida
	for kind: String in DB.units: for o in 2: if o == 0 or Sprites.skin(kind, o) != kind: both.append([kind, o])
	for who: Array in both:
		var kind: String = who[0]
		var look := Sprites.skin(kind, who[1])
		var bot: bool = DB.units[kind].get("infantry", false)
		var m: Dictionary = Sprites.models[look]
		if not bot:
			if m.stride <= 0: continue
			for q in 32: for f in int(m.frames + m.legs): ok(Sprites.has("u|%s|0|%d|%d|0|1" % [Sprites.skin(DB.units[kind].get("hull", kind), who[1]), q, f]), "texnika kadri yo'q: %s %d %d" % [kind, q, f])
		else: for q in 16: for f in [0] + range(4, 22): ok(Sprites.has("i|%s|0|%d|%d" % [look, q, f]), "robot kadri yo'q: %s %d %d" % [kind, q, f])
		var stride: float = Sprites.models[look].stride
		if DB.units[kind].get("air", false): continue
		ok(stride > 3.9 and stride < 30, "qadam o'lchami: %s %.1f" % [kind, stride])
		var e := S.create_unit(who[1], kind, 400, 400)
		e.dir = 0.0
		ok(v._walk(e)[0] < 0 or not bot and m.legs == 0, "turgan robot yuryapti: " + kind)
		var was: float = v._gaits[e.id][1]
		for i in 20:
			e.x += stride / 20
			e.lx = e.x
			v.clock += 0.0003
			ok(v._walk(e)[0] >= 0 or i < 4, "yurgan robot turibdi: " + kind)
		ok(absf(v._gaits[e.id][1] - was - stride) < 0.1, "qadam masofaga mos emas: " + kind)
		v.clock += 0.4
		ok(v._walk(e)[0] < 0 or not bot and m.legs == 0, "to'xtagan robot yuryapti: " + kind)
	# kema va samolyot: og'ish kadrlari bor, burilganda yonga og'adi, qo'nishda balandlik sakramaydi
	for who: Array in both:
		var kind: String = who[0]
		var look := Sprites.skin(kind, who[1])
		var m: Dictionary = Sprites.models[look]
		if not m.has("tilts"): continue
		for q in 32: for f in m.tilts.size() * int(m.spin): ok(Sprites.has("u|%s|0|%d|%d|0|1" % [look, q, f]), "og'ish kadri yo'q: %s %d %d" % [kind, q, f])
		var e := S.create_unit(who[1], kind, 400, 400)
		e.dir = 0.0
		for turn: float in [1, -1]:
			for i in 200:
				e.dir += turn * 0.01
				e.x += 0.4
				e.lx = e.x
				v.clock += 0.002
				v._gait(e)
			ok(v._gaits[e.id][6] == (1 if turn > 0 else 2), "burilishda og'madi: %s %s" % [kind, v._gaits[e.id]])
		if not e.plane: continue
		var h: float = v._gait(e)[7]
		e.landed = true
		v.clock += 0.02
		var now: float = v._gait(e)[7]
		ok(now < h and now > h - 8, "qo'nish sakradi: %s %.0f -> %.0f" % [kind, h, now])
	# silliq harakat: tekis yurishda kadrlar orasidagi siljish bir xil, boshlanishi keskin emas, to'xtagach aniq joyida turadi
	var tank := S.create_unit(0, "ltank", 400, 400)
	var steps: Array[float] = []
	var from := tank.x
	v._glide(tank)
	for i in 60:
		tank.x = from + (i + 1) * 1.2
		tank.lx = tank.x
		v.clk += 1 / 60.0
		var was := v.ent_pos(tank)
		v._glide(tank)
		steps.append(v.ent_pos(tank).distance_to(was))
	ok(steps[0] < steps[-1] * 0.4 and not v._shown[tank.id][3], "yurish keskin boshlandi: %s" % [steps.slice(0, 5)])
	ok(absf(steps[30] - steps[-1]) < 0.01, "yurish notekis: %.3f %.3f" % [steps[30], steps[-1]])
	for i in 40:
		v.clk += 1 / 60.0
		v._glide(tank)
	ok(v._shown[tank.id][3] and v.ent_pos(tank).distance_to(v.pt(tank.x, tank.y)) < 0.01, "to'xtagan birlik joyida emas")
	# ekrandan chiqqan birlikning eski joyi qolib ketmaydi: kamera u yerga borsa, "sharpa" ko'rinmasin
	S.show_all = true
	S.compute_visibility()
	var spot := v.pt(tank.x, tank.y)
	v.refresh(Rect2(spot - Vector2(100, 100), Vector2(200, 200)), 1)
	tank.x += 600
	tank.lx = tank.x
	v.refresh(Rect2(spot - Vector2(100, 100), Vector2(200, 200)), 1)
	ok(not v._ground.any(func(q: WorldView.Item) -> bool: return q.e == tank), "ekrandan ketgan birlik eski joyida chizildi")
	# har bir birlik va bino haqiqatan chiziladi: tanlangan kadrlar atlasda bor
	for kind: String in DB.units:
		for down: bool in [false, true]:
			var e := S.create_unit(0, kind, 400, 400)
			if down and not e.plane: continue
			e.landed = down
			var it := WorldView.Item.new()
			it.e = e
			v._unit_parts(it)
			ok(not it.parts.is_empty() and it.parts.all(func(q: Array) -> bool: return q[0] != null), "birlik chizilmadi: " + kind)
	v.free()
	S.close()

## Kun vaqti va fasl: ranglar to'liq, sprite'lar bor, simulyatsiyaga ta'sir qilmaydi
func obhavo() -> void:
	var w: GPUParticles2D = load("res://scripts/weather.gd").new()
	for t: String in Look.ALL:
		w.set_theme(t)
		w.follow(Rect2(0, 0, 800, 600), 1.0, true)
		ok(w.visible == (t in ["qish", "kuz", "chol"]), "ob-havo faqat fasl mavzularida: " + t)
	w.set_theme("qish")
	w.follow(Rect2(0, 0, 800, 600), 0.0, true)
	ok(not w.visible, "past sifatda zarracha yo'q")
	w.free()

func mavzular() -> void:
	ok(Look.NAMES.keys() == Look.ALL.keys(), "mavzu nomlari")
	for id: String in Look.ALL:
		var q := Look.of(id)
		ok(q.keys() == Look.ALL.kun.keys(), "mavzu maydonlari: " + id)
		ok(Sprites.suns.has(id) or id in ["chol", "marjon"], "mavzu quyoshi: " + id)   # cho'l va orollarda quyosh kunduzgidek
		Sprites.set_theme(id)
		var lone := 0
		for s: String in Sprites._s: if Sprites.pair(s)[1] == null and not s.begins_with("rotor") and not s.begins_with("bed|"): lone += 1
		ok(lone == 0, "%s: soyasiz sprite'lar %d ta" % [id, lone])
		# soya aytilgan tomonga tushadi: tank soyasining o'rtasi
		var tank: Sprites.Spr = Sprites.pair("u|htank|0|4|0|0|1")[1]
		ok(signf(tank.off.x + tank.src.size.x / 2) == signf(Sprites.fall(1).x), id + ": soya yo'nalishi")
		for k: String in ["grass", "sand", "forest", "rock", "water", "wood"]: ok(q[k].size() == 3, "mavzu rangi: %s %s" % [id, k])
		for v in 6: for s in range(6, 11): ok(Sprites.has("%stree|%d|%d" % [q.pre, v, s]), "daraxt sprite'i yo'q: " + id)
		for v in 10: ok(Sprites.has("%slog|%d" % [q.pre, v]), "o'rmon detali yo'q: " + id)
		for v in 10: for s in range(3, 7): ok(Sprites.has("%srock|%d|%d" % [q.rocks, v, s]), "qoya sprite'i yo'q: " + id)
	ok(Look.of("yoq") == Look.ALL.kun, "noma'lum mavzu — kunduz")
	for q: Dictionary in Campaign.data.MISSIONS: ok(Look.ALL.has(q.get("theme", "kun")), "missiya mavzusi: " + q.id)
	ok(Sim.for_mission(Campaign.get_mission("it3"), "normal").theme == "tun", "tungi missiya")
	var pair: Array[Sim] = []
	for id: String in ["kun", "qish"]:   # umumiy tasodifiy sonlar bir xil bo'lsin: alohida, bir xil urug' bilan
		seed(9)
		var q := Sim.new(31, 48)
		q.theme = id
		for i in 200: q.step(U.TICK)
		pair.append(q)
	var a := pair[0]
	var b := pair[1]
	var da := a.serialize()
	var db := b.serialize()
	ok(Sim.restore(bytes_to_var(var_to_bytes(db))).theme == "qish", "mavzu saqlanadi")
	db.theme = "kun"
	ok(str(da.entities) == str(db.entities) and str(da.players) == str(db.players), "mavzu simulyatsiyaga ta'sir qilmaydi")
	# ranglar: ko'kdan boshqa hammasi bir-biridan ajraladi
	for i in DB.colors.size(): for j in i: ok(Color(DB.colors[i].color).to_html() != Color(DB.colors[j].color).to_html(), "bir xil rang: %d %d" % [i, j])

## Yo'q bo'lish effektlari va otishda stvol egasi
func effektlar() -> void:
	var S := Sim.new(5, 48, 0, "normal", "", "", false, false)
	var types := func() -> Array: return S.effects.map(func(f: Dictionary) -> String: return f.type)
	Combat.kill(S, S.create_unit(1, "heli", 700, 700), 0, null)
	ok(types.call().has("crash"), "samolyot qulash effekti yo'q")
	for f in S.effects: if f.type == "crash": ok(Sprites.has("u|heli_l|0|0|0|0|1"), "qulash kadri yo'q")
	S.effects.clear()
	Combat.kill(S, S.create_unit(1, "htank", 700, 700), 0, null)
	ok(types.call().has("hulk") and types.call().has("toss") and types.call().has("exp") and not types.call().has("crash"), "texnika portlashi noto'g'ri")
	for k: String in DB.units:   # yonayotgan korpus va uchgan minora rasmi bor
		var d: Dictionary = DB.units[k]
		if d.get("infantry", false) or d.has("naval") or d.get("air", false): continue
		S.effects.clear()
		Combat.kill(S, S.create_unit(1, k, 700, 700), 0, null)
		for f in S.effects:
			if f.type == "hulk": ok(Sprites.has("u|%s|0|0|0|0|1" % Sprites.skin(d.get("hull", k), 1)), "korpus rasmi yo'q: " + k)
			if f.type == "toss": ok(Sprites.has("ut|%s|0|0|1" % Sprites.skin(k, 1)), "minora rasmi yo'q: " + k)
		ok(types.call().has("hulk"), "korpus qolmadi: " + k)
	S.effects.clear()
	Combat.kill(S, S.create_unit(1, "gunboat", 700, 700), 0, null)
	ok(types.call().has("plume") and types.call().has("sink") and not types.call().has("hulk"), "kema portlashi noto'g'ri")
	S.effects.clear()
	Combat.kill(S, S.create_building(0, "hq", 20, 20), 1, null)
	ok(types.call().has("ruin"), "bino qulash effekti yo'q")
	# yer silkinishi: yoriq yerda qoladi, radiusidan chiqib ketmaydi, bitta markazdan tarqalmaydi
	S.effects.clear()
	Support.land(S, {kind = "tremor", x = 700.0, y = 700.0, radius = 4.0, dmg = 1.0, owner = 0})
	ok(types.call().has("crack"), "yer yorig'i qolmadi")
	var cw := WorldView.new()
	var lines := cw._cracks(700, 700, 128)
	ok(lines.size() == 17, "yoriqlar soni: %d" % lines.size())
	var crack := cw._crack(700, 700, 128)
	var opened := []   # ochilgan sari kengayadi, oxirida to'liq
	for k: float in [0.2, 0.6, 1.0]: opened.append(Array(crack.cells).filter(func(i: int) -> bool: return crack.birth[i] <= k).size())
	ok(opened[0] > 0 and opened[0] * 2 < opened[1] and opened[1] < opened[2] and opened[2] == crack.cells.size(), "yoriq asta ochilmaydi: %s" % str(opened))
	var t0 := Time.get_ticks_usec()
	var pic := cw._crack_image(crack, 1.0)
	print("yoriq: %d katak, rasmi %.1f ms" % [crack.cells.size(), (Time.get_ticks_usec() - t0) / 1000.0])
	ok(not pic.is_invisible(), "yoriq rasmi bo'sh")
	for w: Array in lines: for q: Vector2 in w[0]:
		if absf(q.x - U.to_screen(700, 700).x) > 128 * 2.2: ok(false, "yoriq hududdan chiqib ketdi"); break
	for q in WorldView.ROCKET: ok(q.length() == 17, "raketa rasmi qiyshiq")
	cw.free()
	# bino yerga botmaydi: hamma parchasi pastga tushib, bino maydoniga sochiladi
	var view := WorldView.new()
	for k: String in DB.buildings:
		if k in ["wall", "bridge"]: continue
		var g := view._shards({kind = k, x = 700.0, y = 700.0, team = 0, floors = 1})
		ok(not g.is_empty() and g.list.size() >= 8, "vayrona parchalari yo'q: " + k)
		if g.is_empty(): continue
		ok(g.list.all(func(q: Array) -> bool: return q[4] + q[5] <= WorldView.RUIN and q[3].y >= q[0].y - 10), "parcha noto'g'ri tushadi: " + k)
	view.free()
	S.effects.clear()
	var a := S.create_unit(0, "htank", 700, 700)
	var b := S.create_unit(1, "htank", 780, 700)
	Combat.fire(S, a, b, a.weapon)
	ok(S.effects.any(func(f: Dictionary) -> bool: return f.type == "flash" and f.src == a.id), "alanga stvolga bog'lanmagan")

## Ovoz fayllari bor, kodda chaqirilgan hamma nom ro'yxatda, joylashuvi to'g'ri
func ovozlar() -> void:
	var snd: GDScript = load("res://scripts/snd.gd")
	var all: Dictionary = snd.SOUNDS
	for n: String in all: for i in all[n][0]:
		var w: AudioStreamWAV = load("res://data/sounds/%s%s.wav" % [n, "" if i == 0 else "_%d" % (i + 1)])
		ok(w != null and w.get_length() > 0.04 and w.get_length() < 6, "ovoz fayli: " + n)
	for n: String in snd.SONGS:
		var len := 0.0
		for f: String in snd.SONGS[n]:
			var o: AudioStreamOggVorbis = load("res://data/sounds/music_%s.ogg" % f)
			ok(o != null and o.get_length() > 60, "musiqa fayli: " + f)
			ok(len == 0 or absf(o.get_length() - len) < 0.0001, "qatlamlar uzunligi har xil: " + n)
			len = o.get_length()
	for n: String in snd.BAR:
		var len: float = (load("res://data/sounds/music_%s_calm.ogg" % n) as AudioStreamOggVorbis).get_length()
		ok(absf(len / snd.BAR[n] - roundf(len / snd.BAR[n])) < 0.001, "kuy butun taktlardan iborat: " + n)
	ok(snd.layers(0.0) == [1.0, 0.0, 0.0], "tinch paytda faqat sergak qatlam")
	ok(snd.layers(0.45)[1] > 1 and snd.layers(0.45)[2] == 0.0 and snd.layers(1.0)[2] > 1, "otishma va katta jang qatlamlari")
	var re := RegEx.create_from_string("(?:S\\.sound|Snd\\.play)\\(\"(\\w+)\"[,)]")
	for f in ["combat", "economy", "main", "menu", "lobby", "sim"]:
		for m in re.search_all(FileAccess.get_file_as_string("res://scripts/%s.gd" % f)): ok(all.has(m.get_string(1)), "noma'lum ovoz: %s (%s)" % [m.get_string(1), f])
	for g: Dictionary in [DB.units, DB.buildings]: for k: String in g:
		if g[k].get("weapon"): ok(all.has("shot_" + k), "qurol ovozi: " + k)
	# har birlik va binoning o'z javobi bor va hech ikkitasi bitta yozuv emas
	for k: String in DB.units: for q in ["sel_", "go_", "att_", "new_"]: ok(all.has(q + k), "javob ovozi: %s%s" % [q, k])
	for k: String in DB.buildings: ok(all.has("sel_" + k), "bino ovozi: " + k)
	var was := {}
	for n: String in all: for i in all[n][0]:
		var f := "%s%s" % [n, "" if i == 0 else "_%d" % (i + 1)]
		var h := hash((load("res://data/sounds/%s.wav" % f) as AudioStreamWAV).data)
		ok(not was.has(h), "bir xil ovoz: %s va %s" % [f, was.get(h, "")])
		was[h] = f
	for n: String in snd.CALM: ok(all.has(n), "tuman ro'yxatidagi ovoz: " + n)
	var note := RegEx.create_from_string("notify\\(\"ready\".*\"(\\w+)\"\\)")
	for f in ["combat", "economy", "campaign"]:
		for m in note.search_all(FileAccess.get_file_as_string("res://scripts/%s.gd" % f)): ok(all.has(m.get_string(1)), "hodisa ovozi: " + m.get_string(1))
	var keep := [AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Musiqa")), AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Effekt"))]
	Snd.set_parts(0.5, 0.25)
	ok(absf(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Musiqa")) - 0.25) < 0.01 and absf(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Effekt")) - 0.0625) < 0.01, "musiqa va effekt balandligi alohida")
	Snd.set_parts(sqrt(keep[0]), sqrt(keep[1]))   # surgich qiymati: balandlik uning kvadrati
	var r := Rect2(100, 100, 800, 600)
	ok(snd.place_of(Vector2(500, 400), r) == [0.0, 1.0], "o'rtadagi ovoz")
	var a: Array = snd.place_of(Vector2(120, 400), r)
	var b: Array = snd.place_of(Vector2(1000, 400), r)
	ok(a[0] < -0.9 and b[0] == 1.0 and b[1] < a[1] and b[1] > 0, "chetdagi ovoz: %s %s" % [a, b])
	ok(snd.place_of(Vector2(1300, 400), r)[1] == 0.0, "uzoqdagi ovoz eshitilmasin")

func ikonkalar() -> void:
	for id: String in Icons.ART:
		var rows: PackedStringArray = Icons.ART[id].split(" ")
		ok(rows.size() == 12 and Array(rows).all(func(q: String) -> bool: return q.length() == 12), "ikonka 12x12 emas: " + id)
		for ch in Icons.ART[id].replace(" ", ""): ok(ch in ".#+" or Icons.PAL.has(ch), "ikonka rangi: %s '%s'" % [id, ch])
	for id: String in JSON.parse_string(FileAccess.get_file_as_string("res://data/ui24.json")):
		var im := Icons.image24(id, Color.RED)
		ok(Icons.ART.has(id) and im.get_size() == Vector2i(26, 26) and not im.is_invisible(), "24x24 ikonka: " + id)
	for id: String in DB.upgrades: ok(Icons.ART.has(DB.upgrades[id].icon), "yaxshilash ikonkasi: " + id)
	for id: String in GameMenu.ICON.values(): ok(Icons.ART.has(id), "menyu ikonkasi: " + id)

func tasvirlar() -> void:
	# 256x256 tasvirlar: ko'prikdan boshqa hamma obyektda bor
	for k: String in DB.units.keys() + DB.buildings.keys():
		if k == "bridge": continue
		var pic := PortraitCard.picture(k)
		ok(pic != null and pic.get_size() == Vector2(256, 256), "256x256 tasvir: " + k)
	# panel ikonkasi obyektning o'ziniki: har fraksiyaning modeli va har jamoa rangi
	ok(Sprites.icons.get_height() == DB.HUES.size() * 48, "ikonka ranglari jamoa ranglariga teng emas")
	var im: Image = Sprites.icons.get_image()
	if im.is_compressed(): im.decompress()
	for f in 2:
		for k: String in Sprites.ui.icons:
			if k.ends_with("_l"): continue
			var own := Sprites.badge(k, 0, f)
			ok(own in Sprites.ui.icons and PortraitCard.picture(own) != null, "ikonka yo'q: " + own)
			if f == 1: ok(own.ends_with("_l") == ((k + "_l") in Sprites.ui.icons), "Legion ikonkasi Şimolniki: " + k)
	for k: String in ["ltank", "wall", "factory_l", "rifle_l"]:
		var seen := {}
		for h in DB.HUES.size(): seen[im.get_region(Rect2i(Sprites.icon_rect(k, h))).get_data().hex_encode().hash()] = true
		ok(seen.size() == DB.HUES.size(), "ikonka jamoa rangida emas: " + k)

## Shriftlarda hamma ko'rinadigan harf bor
func shriftlar() -> void:
	for q in UiTheme.FACES:
		for ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789ÖöĞğŞşÇçİı'$%/+-=×·—–•«»°.,:;!?()": ok(UiTheme.font(q[0]).has_char(ch.unicode_at(0)), "%s da '%s' yo'q" % [q[1], ch])

## Bo'laklab yangilangan tuman, ruda ro'yxati va radar to'liq hisobga teng
## Daraxt va qoyalar ro'yxati kadrlarga bo'lib yangilanadi: kamera siljiganda ham, sakraganda ham ekrandagisi to'liq bo'lsin
func yaqin_atrof() -> void:
	var S := Sim.new(78, 96, 0, "normal")
	S.show_all = true
	S.compute_visibility()
	var view := WorldView.new()
	view.start(S)
	view.room = 0   # har kadrda bittadan bo'lak: eng sekin holat
	var bad := 0
	var checked := 0
	var at := U.to_screen(S.starts[0].x * 32, S.starts[0].y * 32) - Vector2(450, 300)
	for k in 260:
		at += Vector2(-900, 420) if k == 130 else Vector2(9, 5 if k < 60 else -7)   # 130-kadrda birdan sakraydi
		var r := Rect2(at, Vector2(900, 600))
		view.refresh(r, 1.0)
		if k % 13 and k != 130: continue
		var have := {}
		for i in view._bands.size():
			var last := -INF
			for s in view._band_still[i]:
				have[s] = true
				if s.d < last or s.d < (view._band0 + i) * view.BAND and i > 0: bad += 1
				last = s.d
		for s in view._statics:
			if not r.has_point(s.pos) or not S.explored[s.tile] or s.tree >= 0 and not S.tree_up(s.tile, s.tree): continue
			checked += 1
			if not have.has(s): bad += 1
	ok(checked > 200 and bad == 0, "yaqin atrof: %d tadan %d tasi yo'q yoki o'rnida emas" % [checked, bad])
	view.free()
	S.close()

## Kadrlar kechiksa ko'rinish yengillashadi, tinchlansa qaytadi; sozlama o'zgarmaydi
func ravonlik() -> void:
	var m := preload("res://scripts/main.gd").new()
	m.S = Sim.new(79, 64, 0, "normal")
	m.menu.visible = false
	m.world.quality = 2
	for k in 300: m._pace(1 / 25.0)
	ok(m.world.ease_ == 2, "kechikkan kadrlarda yengillashmadi: %d" % m.world.ease_)
	for k in 60 * 40: m._pace(1 / 75.0)
	ok(m.world.ease_ == 0 and m.world.quality == 2, "tinchlangach qaytmadi: %d" % m.world.ease_)
	m.S.close()
	m.free()

func tuman_ruda() -> void:
	var S := Sim.new(77, 160, 0, "normal", "", "", true, true, 3, _lobby(8, range(8)))
	# tuman: bo'laklab yangilangani to'liq hisoblanganiga teng; ruda ro'yxati ham
	var view := WorldView.new()
	view.start(S)
	for k in 12:
		var e := S.entities.filter(func(o: Ent) -> bool: return o.is_unit and o.owner == 0)[0] as Ent
		e.x += 40 * (k % 3)
		e.y += 25
		S.step(0.1)
		S.compute_visibility()
		view._fog_t = Time.get_ticks_msec() - 1000   # oldingi o'tish tugagan: yangisi shundan keyin boshlanadi
		view.refresh(Rect2(0, 0, 900, 600), 1.0)
	view.refresh(Rect2(0, 0, 900, 600), 1.0)   # yangi joy ochilgan kadrda tuman keyingisiga qoladi
	var bad_fog := 0
	var rim := {}   # xarita tashqarisidagi chet kataklar: qiymati eng yaqin haqiqiy katakniki
	for i in range(0, view._fog_rim.size(), 2):
		rim[view._fog_rim[i]] = true
		var c := view._fog_rim[i + 1] / 2
		var src := (c / (S.W + 4) - 2) * S.W + c % (S.W + 4) - 2
		if S.terrain[src] == 5 or view._fog_d[view._fog_rim[i]] != (0 if S.vis[0][src] or S.explored[src] else 255): bad_fog += 1
	ok(rim.size() > 0, "xarita cheti kataklari topilmadi")
	for i in S.W * S.H:
		var o := ((i / S.W + 2) * (S.W + 4) + 2 + i % S.W) * 2 + 1
		if rim.has(o):
			if S.terrain[i] != 5: bad_fog += 1
			continue
		var v := view._fog_d[o]
		if v != (0 if S.vis[0][i] or S.explored[i] or S.terrain[i] == 5 else 255): bad_fog += 1
	ok(bad_fog == 0, "tumanda %d noto'g'ri katak" % bad_fog)
	# ruda: ro'yxat to'liq va saralangan (keyin paydo bo'lgan katak ham), ekrandagilari to'g'ri tanlangan
	S.ore_seen[S.W * 40 + 60] = true
	view.refresh(Rect2(0, 0, 900, 600), 1.0)
	var have := {}
	for q in view._ore_keys: have[q % S.ore.size()] = true
	var sorted := view._ore_keys.duplicate()
	sorted.sort()
	ok(sorted == view._ore_keys and have.size() == S.ore_seen.size() and range(S.ore.size()).all(func(i: int) -> bool: return S.ore[i] <= 0 or have.has(i)), "ruda ro'yxati to'liq emas")
	var on := 0
	for i in S.ore.size(): if S.ore[i] > 0 and S.explored[i] and Rect2(0, 0, 900, 600).grow(40).has_point(view._visible_tile_pos(i)): on += 1
	ok(view._ore.size() == on, "ekrandagi ruda: %d / %d" % [view._ore.size(), on])
	# radar rasmidagi ruda ham S.ore ga mos
	var mm := Minimap.new()
	mm.start(S)
	var oc: int = S.ore_seen.keys().filter(func(i: int) -> bool: return S.ore[i] > 0)[0]
	var full := mm._im.get_pixel(oc % S.W, oc / S.W)
	var had := S.ore[oc]
	S.ore[oc] = 0
	mm._paint_ore(1 << 30)
	ok(not full.is_equal_approx(mm._im.get_pixel(oc % S.W, oc / S.W)), "tugagan ruda radardan o'chmadi")
	S.ore[oc] = had
	mm.free()
	view.free()
	S.close()

## Ruda o'zidan o'zi paydo bo'lmaydi: burg'i uni yer ostidan suradi, uyum keyin o'sadi; yig'uvchi qazish va to'kishda jonli
func ruda_qazish() -> void:
	var S := Sim.new(5, 48)
	S.show_all = true
	S.compute_visibility()
	var v := WorldView.new()
	v.S = S
	var w := S.wells[0]
	var i := w + 2
	var p := v._visible_tile_pos(i)
	S.ore[i] = 0
	v._ore_ov = Rect2(p - Vector2(300, 300), Vector2(600, 600))
	var none := v._ore_change(i, [], p)
	ok(v._soil.is_empty() and v._ore_anim.is_empty() and none[2] == 0, "birinchi ko'rinishda jonlantirildi")
	S.ore[i] = 100
	var o := v._ore_change(i, none, p)
	ok(v._soil.has(i) and v._ore_anim.has(i), "tuproq yorilmadi")
	v._ore_blend(i, o)
	ok(v._ore.is_empty(), "ruda tuproq yorilmasdan paydo bo'ldi")
	v.clk += WorldView.ORE_SOIL + 0.2
	v._ore_blend(i, o)
	ok(v._ore.size() == 1 and v._ore[0][4] > 0 and v._ore[0][4] < 1, "ruda asta o'smadi")
	v.clk += 1.5
	v._ore.clear()
	v._ore_blend(i, o)
	ok(v._ore.size() == 1 and v._ore[0].size() == 4 and v._ore_anim.is_empty(), "o'sish tugamadi")
	v._soil.clear()
	S.ore[i] = 0
	var gone := v._ore_change(i, o, p)
	ok(v._soil.is_empty() and v._ore_anim.has(i) and gone[2] == 0, "qazilgan ruda asta yo'qolmadi")
	S.ore[i] = 100
	v._ore_ov = Rect2()
	v._ore_anim.clear()
	v._ore_change(i, gone, p)
	ok(v._ore_anim.is_empty(), "ekrandan tashqaridagi ruda jonlantirildi")
	var h := S.create_unit(0, "harvester", (w % S.W) * 32.0 + 80, (w / S.W) * 32.0 + 16)
	h.hs = "mine"
	ok(WorldView._digs(h), "qazish ko'rinmaydi")
	# kuzov: orqasi zavodga qaragach ko'tariladi, hamma bosqich va yo'nalishda rasmi bor
	var ref := S.create_building(0, "refinery", 20, 20)
	h.x = ref.x; h.y = ref.y + 80
	h.hs = "unload"
	h.cargo = 700
	ok(is_equal_approx(WorldView._away(h, ref), PI / 2), "zavodga orqasi bilan turmadi")
	ok(WorldView._tip(0, h, 1.0, 0.1) == 0 and WorldView._tip(0, h, 0, 0.1) > 0, "kuzov burilmasdan ko'tarildi")
	# to'kish joyi: zavodning qabul joyiga orqasi bilan kiradi, keyin chiqadi
	var d := Economy.dock_of(S, ref)
	ok(d.x > ref.x + ref.w * 16, "qabul joyi o'ng yonda emas")
	h.x = d.x; h.y = d.y
	h.ref_id = ref.id
	h.order = "idle"
	ok(WorldView._docks(h, ref), "qabul joyi tanilmadi")
	# bosqichlar tartib bilan: avval ro'parasiga keladi, keyin orqaga kiradi
	var steps := []
	v._shown[h.id] = [d, d, v.clk, true]
	for k in 60:
		v.clk += 0.05
		v._shown[h.id][1] = d + v._dock_shift(h, d)
		v._shown[h.id][2] = v.clk
		var st: int = v._dock_at[h.id][2]
		if steps.is_empty() or steps[-1] != st: steps.append(st)
	ok(steps == [WorldView.COME, WorldView.TURN, WorldView.BACK, WorldView.DUMP], "to'kish bosqichlari: %s" % [steps])
	ok((d + v._dock_shift(h, d)).distance_to(Vector2(ref.x, ref.y) + WorldView.DOCK[Sprites.look(ref)]) < 1 and v._dock_at[h.id][2] == WorldView.DUMP, "qabul joyiga kirmadi")
	h.hs = "seek"
	for k in 60:
		v.clk += 0.05
		v._dock_shift(h, d)
	ok(v._dock_at.is_empty(), "qabul joyidan chiqmadi")
	h.hs = "unload"
	h.cargo = 0
	ok(WorldView._tip(1, h, 0, 0.1) < 1, "bo'sh kuzov tushmadi")
	for who in 2:   # Shimol va Legion
		h.owner = who
		for q in 32: for lift in 5: for c in 5:
			h.cargo = c * 175.0
			var key := Sprites.unit_key(h, 0.0, 0.0, q * TAU / 32, lift)
			ok(Sprites.has(key), "kuzov rasmi yo'q: " + key)
	h.hs = "mine"
	h.order = "move"
	ok(not WorldView._digs(h), "yurayotgan yig'uvchi qazib ko'rindi")
	v.free()
	S.close()


## Kim kimning oldida: burg'i, Aerodrom burchagi, qabul joyidagi samosval, qulayotgan bino va korpus
func qatlamlar() -> void:
	var S := Sim.new(5, 64)
	S.bot_of(1).enabled = false
	S.show_all = true
	for e in S.entities: if e.is_unit: e.dead = true
	var v := WorldView.new()
	v.start(S)
	var look_at := func(x: float, y: float) -> void:
		S.compute_visibility()
		v.refresh(Rect2(v.pt(x, y) - Vector2(400, 300), Vector2(800, 600)), 1.0)
	var depth := func(e: Ent) -> float:
		for it in v._ground: if it.e == e: return it.d
		return NAN
	var w := S.wells[0]
	var at := Vector2(w % S.W + 0.5, w / S.W + 0.5) * 32
	var back := S.create_unit(0, "ltank", at.x - 26, at.y - 26)
	var front := S.create_unit(0, "ltank", at.x + 26, at.y + 26)
	look_at.call(at.x, at.y)
	var well := v._ground.filter(func(q: WorldView.Item) -> bool: return q.e == null and q.fx.is_empty() and q.d == at.x + at.y)
	ok(well.size() == 1 and depth.call(back) < well[0].d and depth.call(front) > well[0].d, "burg'i birliklar orasida emas")
	var f := _open_field(S)
	var af := S.create_building(0, "airfield", f.x, f.y)
	var u := S.create_unit(0, "rifle", af.tx * 32 + 3, (af.ty + af.h) * 32 + 6)       # old yonida, chap burchakda
	var z := S.create_unit(0, "rifle", (af.tx + af.w) * 32 - 3, af.ty * 32 - 6)       # orqasida, o'ng burchakda
	look_at.call(af.x, af.y)
	ok(depth.call(u) > depth.call(af) and depth.call(z) < depth.call(af), "Aerodrom burchagidagi robotlar teskari tartibda")
	for k in 2: S.fx(["hulk", "ruin"][k], af.x, af.y - 90 + k * 200, 9.0).merge({team = 0, kind = ["ltank", "power"][k], dir = 0.0})
	S.effects[-1].t = 0.0
	look_at.call(af.x, af.y)
	var loose := v._ground.filter(func(q: WorldView.Item) -> bool: return not q.fx.is_empty())
	ok(loose.size() == 2 and loose[0].fx.type == "hulk" and loose[0].d < depth.call(af) and loose[1].d > depth.call(af), "korpus va qulayotgan bino chuqurlik tartibida emas")
	S.effects[-1].t = WorldView.RUIN + 1
	look_at.call(af.x, af.y)
	ok(v._ground.filter(func(q: WorldView.Item) -> bool: return not q.fx.is_empty()).size() == 1, "yotgan vayrona hali obyektlar orasida")
	var pits := 0   # krater va kuyik yoriq, suv yoki boshqa balandlik ustiga chiqmaydi
	for i in S.W * S.H:
		if S.terrain[i] != U.Ter.CHASM and S.terrain[i] != U.Ter.WATER or S.brg[i]: continue
		for q: int in [1, 2]:
			if S.terrain[i + q] >= 2 or S.ramp[i + q] or S.height[i + q] != 0: break
			var room := v._room((i % S.W + q + 0.5) * 32, (i / S.W + 0.5) * 32)
			ok(room <= (q * 32 - 16) * 1.2, "krater bo'shliq ustida: %.0f" % room)
			pits += 1
	ok(pits > 20 and range(S.W * S.H).any(func(i: int) -> bool: return S.terrain[i] == U.Ter.GRASS and v._room((i % S.W + 0.5) * 32, (i / S.W + 0.5) * 32) >= 200), "krater joyi: %d" % pits)
	var order := v.get_children()
	ok(order.find(v._marks) < order.find(v._sh_group) and order.find(v._sh_group) < order.find(v._decals) and order.find(v._decals) < order.find(v._objects), "qatlamlar tartibi")
	v.free()
	S.close()

## Tepalik ortidagi obyektning pasti yopiladi: orqasidagi yer ko'rinmaydi, old tomonidagisi va ustidagisi ochiq
func tepalik_orti() -> void:
	var S := Sim.new(42, 74, 0, "normal", "", "", true, true, 33)
	var rel := Relief.of(S)
	rel.bind(TerrainView.prepare(S), false)
	var n := [0, 0, 0, 0]
	for y in range(6, S.H - 6): for x in range(6, S.W - 6):
		var i := y * S.W + x
		if S.height[i] != 1 or S.ramp[i] or S.terrain[i] == U.Ter.EDGE: continue
		var flat := func(dx: int, dy: int, h: int) -> bool:
			for q in range(-1, 2): for w in range(-1, 2):
				var j := (y + dy + w) * S.W + x + dx + q
				if S.height[j] != h or S.ramp[j] or S.terrain[j] in [U.Ter.EDGE, U.Ter.CHASM]: return false
			return true
		if not flat.call(1, 1, 1): continue
		if S.height[i - S.W - 1] == 0 and flat.call(-2, -2, 0):
			n[0] += 1
			n[1] += int(rel.hidden((x - 0.4) * 32, (y - 0.4) * 32))   # qirraning shundoq ortida
			ok(rel.shaded((y - 1) * S.W + x - 1), "tepalik orti belgilanmagan")
		if flat.call(3, 3, 1):
			n[2] += 1
			n[3] += int(rel.hidden((x + 1.5) * 32, (y + 1.5) * 32))
	ok(n[0] > 5 and n[1] > n[0] * 0.9, "orqadagi yer yopilmagan: %s" % str(n))
	ok(n[2] > 20 and n[3] == 0, "tepalikning usti yopiq: %s" % str(n))
	S.close()

## Bino shikasti: har darajaning rasmi va olov chiqadigan joylari bor, daraja oshganda yorilish effekti boshlanadi, tuzatilsa o'chadi
func shikast() -> void:
	var S := Sim.new(5, 48, 0, "normal", "", "", false, false)
	var v := WorldView.new()
	v.S = S
	for kind: String in DB.buildings:
		if kind == "wall" or kind == "bridge": continue
		for o in 2:
			var look := Sprites.skin(kind, o)
			if not Sprites.has("b|%s|0|5|0|0|0" % look): continue
			for d in [1, 2]: ok(Sprites.has("b|%s|0|5|%d|0|0" % [look, d]), "shikast rasmi yo'q: %s %d" % [look, d])
			var hurt: Array = Sprites.models[look].get("hurt", [])
			ok(not hurt.is_empty(), "olov chiqadigan joy yo'q: " + look)
			for q: Array in hurt: ok(absf(q[0]) <= DB.buildings[kind].w * 16 + 2 and absf(q[1]) <= DB.buildings[kind].h * 16 + 2 and q[2] >= 0 and q[2] < 90, "olov joyi binodan tashqarida: %s %s" % [look, q])
	var e := S.create_building(0, "power", 20, 20)
	e.built = 1
	for z: Array in [[0.9, 0], [0.7, 1], [0.4, 2], [0.1, 3], [1.0, 0]]:
		e.hp = e.max_hp * z[0]
		ok(WorldView.hurt_of(e) == z[1], "shikast darajasi: %s" % [z])
	ok(v._wounds(e, 3).size() >= v._wounds(e, 2).size() and v._wounds(e, 2).size() >= v._wounds(e, 1).size(), "og'irroq shikastda yong'in kamroq")
	v.free()
	S.close()

## Tiqilinchda turtilib turgan robotning kadri miltillamaydi, yo'nalishi titramaydi va oyog'i orqaga yurmaydi
func tiqilinch() -> void:
	var S := Sim.new(5, 48, 0, "normal", "", "", false, false)
	var v := WorldView.new()
	v.S = S
	v.clock = 0.0
	for kind: String in ["rifle", "ltank"]:
		var e := S.create_unit(0, kind, 400, 400)
		e.dir = 0.35
		var walk := false
		var dir := 0.0
		var flips := 0
		var turns := 0
		var least := INF
		for i in 240:
			e.x += 0.35 if i % 8 < 5 else -0.45   # oldinga ikki, orqaga bir qadam
			e.lx = e.x
			e.dir = 0.38 + (0.06 if i % 6 < 3 else -0.06)
			v.clk += 1 / 60.0
			v.clock += 1 / 60.0
			v._glide(e)
			var w := v._walk(e)
			if i > 60:
				if (w[0] >= 0) != walk: flips += 1
				if w[1] != dir: turns += 1
				ok(v._gaits[e.id][1] >= least - 0.001 or least == INF, "%s: oyog'i orqaga yurdi" % kind)
			walk = w[0] >= 0
			dir = w[1]
			least = v._gaits[e.id][1]
		ok(flips <= 1, "%s: yurish kadri %d marta miltilladi" % [kind, flips])
		ok(turns <= 1, "%s: yo'nalishi %d marta titradi" % [kind, turns])
	v.free()
	S.close()

## Ruda: hamma darajasi va zaminining rasmi bor, daraja oshgani sari uyum kattalashadi, zamini katakni to'ldiradi (64 piksel; qo'shnisiga tutashadi)
func ruda_korinishi() -> void:
	for kind: String in ["ore", "rich"]:
		for v in 6:
			for n in range(1, 6): ok(Sprites.has("%s|%d|%d" % [kind, n, v]), "ruda rasmi yo'q: %s %d %d" % [kind, n, v])
	for v in 6:
		ok(Sprites.has("bed|%d" % v), "ruda zamini yo'q: %d" % v)
		var w: float = Sprites.pair("bed|%d" % v)[0].src.size.x
		ok(w >= 58 and w < 110, "zamin eni: %.0f" % w)

## O'rmon detallari (g'o'la, to'nka, buta) faqat daraxt kataklarida, simulyatsiyaga tegmaydi, daraxtlar yo'qolsa ular ham yo'qoladi
func ormon_detallari() -> void:
	for g: int in [3, 4, 5, 7, 13, 17]:
		var q := Sim.new(37, 74, 0, "normal", "", "", true, true, g)
		q.theme = {3: "kun", 4: "chol", 5: "qish", 7: "marjon", 13: "kun", 17: "marjon"}[g]
		Sprites.set_theme(q.theme)
		var n := 0
		for it: WorldView.Item in WorldView.prepare(q).statics:
			ok(Sprites.has(it.key), "sprite yo'q: " + it.key)
			if it.tree != WorldView.PROP: continue
			n += 1
			if q.terrain[it.tile] != U.Ter.TREE: ok(false, "detal o'rmondan tashqarida")
		ok(n > 10, "gen %d: detal kam: %d" % [g, n])
		q.close()

## Tuproq yo'llar: hamma bazaga boradi, suv va jarlikdan faqat ko'prik bilan o'tadi, jar labidan sakramaydi, holatni o'zgartirmaydi
func yollar() -> void:
	for g: int in [3, 4, 5, 7, 13, 17]:
		var q := Sim.new(37, 96, 0, "normal", "", "", true, true, g)
		var was := hash(q.serialize())
		var all := RoadNet.routes(q)
		ok(all.size() >= 2, "gen %d: yo'llar soni %d" % [g, all.size()])
		var seen := {}
		for r in all:
			for i in r.size():
				var k := int(r[i].y) * q.W + int(r[i].x)
				seen[k] = true
				if q.terrain[k] in [U.Ter.WATER, U.Ter.CHASM, U.Ter.ROCK, U.Ter.TREE]: ok(q.brg[k] > 0, "gen %d: yo'l to'siqdan o'tdi" % g)
				if i:
					var b := int(r[i - 1].y) * q.W + int(r[i - 1].x)
					if q.height[k] != q.height[b] and not q.brg[k] and not q.brg[b]: ok(q.ramp[k] or q.ramp[b], "gen %d: yo'l jardan sakradi" % g)
		for s in q.starts:
			var near := false
			for y in range(-5, 6): for x in range(-5, 6): if seen.has((s.y + y) * q.W + s.x + x): near = true
			ok(near, "gen %d: bazaga yo'l yo'q" % g)
		var f := RoadNet.field(q)
		ok(f.size() == q.W * q.H * RoadNet.K * RoadNet.K and f.count(0) > 20, "gen %d: yo'l jadvali" % g)
		ok(hash(q.serialize()) == was, "yo'l hisobi o'yin holatini o'zgartirdi")
		q.close()

## Ko'prik uslubi xarita turiga mos, bir joyda har safar bir xil, buzilganda ham o'zgarmaydi; vodiyda uchala uslub uchraydi
func koprik_uslubi() -> void:
	for q: Array in [[13, "kun"], [14, "chol"], [15, "qish"], [17, "marjon"]]:
		var S := Sim.new(41, 124, 0, "normal", "", "", true, true, q[0])
		S.theme = q[1]
		var w := WorldView.new()
		w.S = S
		w.rel = Relief.of(S)
		w.look = Look.of(q[1])
		for e in S.entities:
			if e.kind != "bridge": continue
			var n := []
			var full: float = e.hp
			for state in 3:   # butun, shikastlangan, qoldig'i: detali ko'p, lekin hammasi bitta chaqiruvda
				var b := e
				if state == 2:
					b = Ent.new()
					b.kind = "debris"
					for k: String in ["tx", "ty", "w", "h", "def"]: b.set(k, e.get(k))
				b.hp = full * (0.3 if state == 1 else 1.0)
				var pen := Pen.new()
				w._draw_bridge(pen, b)
				n.append(pen.idx.size() / 3)
				ok(n[-1] > (700 if state < 2 else 200) and pen.pts.size() == pen.cols.size(), "%s, holati %d: detal kam, %d" % [q, state, n[-1]])
			e.hp = full
			ok(n[0] != n[1] and n[1] != n[2], "%s: shikasti ko'rinmaydi %s" % [q, n])
			for q3 in w._lamp_spots(e): ok(q3.distance_to(w.pt(e.x, e.y)) < 40 * (e.w + e.h), "fonar ko'prikdan uzoqda")
			ok(w._span_low(e) <= -16, "%s: ko'prik osti %s" % [q, w._span_low(e)])
		w.free()
		S.close()

## Relyef: tepalik ekranda ko'tariladi, sichqoncha ostidagi joy esa aynan o'sha yerni beradi
func relyef() -> void:
	for g: int in [1, 13, 14, 15, 17, 101]:
		var S := Sim.new(37, 160 if g == 101 else 96, 0, "normal", "", "", true, true, g)
		var r := Relief.of(S)
		ok(Relief.of(S) == r, "relyef har safar qayta hisoblanyapti")
		var bad := 0
		var n := 0
		for y in range(3, S.H - 3): for x in range(3, S.W - 3):
			var i := y * S.W + x
			if S.terrain[i] == U.Ter.EDGE: continue
			var c := Vector2(x + 0.5, y + 0.5) * U.TILE
			var z := r.at(c.x, c.y)          # dunyo birligida
			var px := r.px(c.x, c.y)         # ekrandagi piksel
			if px > r.top or px < r.low or absf(z * U.KZ - px) > 0.01: bad += 1
			if not r.deep[i]: continue
			if px != r.level[i]: bad += 1
			n += 1
			# tepadan pastga: ustini boshqa tepalik yopmagan bo'lsa, o'sha nuqta qaytadi
			if (x + y) % 7: continue
			var b := r.back(U.to_screen(c.x, c.y, z))
			if b.distance_to(c) > 2 and r.px(b.x, b.y) <= px: bad += 1
		ok(bad == 0, "gen %d: %d joyda balandlik xato" % [g, bad])
		ok(n > 0 or r.flat, "gen %d: tekis joy yo'q" % g)
		S.close()

## Shader jadvali (`cuts`) katak burchaklarini asl qoida bo'yicha kesadi
func kesim_jadvali() -> void:
	for g: int in [13, 15, 17]:
		var S := Sim.new(37, 74, 0, "normal", "", "", true, true, g)
		var got := TerrainView.prepare(S)
		var d: PackedFloat32Array = (got.data as PackedByteArray).to_float32_array()
		var c: PackedFloat32Array = (got.cuts as PackedByteArray).to_float32_array()
		var bad := 0
		var cut := 0
		for y in range(1, S.H - 1): for x in range(1, S.W - 1): for k in 4:
			var sx := (k & 1) * 2 - 1
			var sy := (k >> 1) * 2 - 1
			var at := func(xx: int, yy: int, n: int) -> float: return d[(yy * S.W + xx) * 4 + n]
			var o := ((y * 2 + (k >> 1)) * S.W * 2 + x * 2 + (k & 1)) * 4
			for ch in 2:
				var v: float = at.call(x, y, ch)
				var a: float = at.call(x + sx, y, ch)
				var b: float = at.call(x, y + sy, ch)
				var want := v
				if ch == 0 and v == 6 and a != 6 and b != 6 and a != 5 and b != 5:
					if at.call(x + sx, y, 1) == at.call(x, y + sy, 1) and at.call(x + sx, y + sy, 1) != at.call(x, y, 1): want = a
				elif a == b and at.call(x + sx, y + sy, ch) != v and not (ch == 0 and a == 5): want = a
				bad += int(c[o + ch] != want or c[o + 2 + ch] != v)
				cut += int(want != v)
		ok(bad == 0 and cut > 100, "tur %d: xato %d, kesilgan %d" % [g, bad, cut])
		S.close()

## Har amalning o'z kursori bor: rasmi to'liq, uchi rasm ichida, xirasi asosiysidan farq qiladi
func kursorlar() -> void:
	var seen := {}
	for id: String in Cursors.names() + DB.c.COLONIES.map(func(q: Dictionary) -> String: return q.perks.support.id):
		var c := Cursors.of(id)
		var im: Image = (c[0] as Texture2D).get_image()
		ok(im.get_size() == Vector2i(28, 28) and not im.is_invisible(), "kursor rasmi: " + id)
		ok(Rect2(0, 0, 28, 28).has_point(c[1]), "kursor uchi: " + id)
		ok(not seen.has(im.get_data()), "bir xil kursor: " + id)
		seen[im.get_data()] = true
	for id: String in ["move", "enter", "repair", "sell", "boost"]:
		ok((Cursors.of(id)[0] as Texture2D).get_image().get_data() != (Cursors.of(id + "-")[0] as Texture2D).get_image().get_data(), "xira kursor: " + id)

## Devor: jar ustidan ulanmaydi, zinapoya bo'lib ketgan burchaklari minorasiz qiya bo'lak, haqiqiy burchagi minoracha
func devor() -> void:
	for k: int in [3, 6, 9, 12]: for side in 2: for dmg in 3:
		var kind := Sprites.skin("wall%dd" % k, side)
		ok(Sprites.has("b|%s|0|5|%d|1|0" % [kind, dmg]) and (side == 0 or kind.ends_with("_l")), "qiya bo'lak yo'q: " + kind)
	var S := Sim.new(5, 96, 0, "normal", "", "", true, true, 13)
	var w := WorldView.new()
	w.S = S
	var c := Vector2i(S.W / 2, S.H / 2)
	for y in range(-6, 7): for x in range(-6, 7):
		var i := (c.y + y) * S.W + c.x + x
		S.height[i] = 0; S.ramp[i] = 0; S.bld[i] = 0
	var plan := {}
	for q: Vector2i in [Vector2i(-2, 0), Vector2i(-1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3), Vector2i(0, 3)]: plan[c + q] = true
	var at := func(x: int, y: int) -> String: return w._wall_kind(c.x + x, c.y + y, 0, plan)
	ok(at.call(0, 0) == "wall12d" and at.call(0, 1) == "wall3d" and at.call(1, 1) == "wall12d", "zinapoya qiya devor: %s %s %s" % [at.call(0, 0), at.call(0, 1), at.call(1, 1)])
	ok(at.call(1, 3) == "wall9" and at.call(-2, 0) == "wall2", "haqiqiy burchak va uchi minoracha: %s %s" % [at.call(1, 3), at.call(-2, 0)])
	S.height[c.y * S.W + c.x - 1] = 1; S.height[c.y * S.W + c.x - 2] = 1
	ok(at.call(-1, 0) == "wall8" and at.call(0, 0) == "wall4", "jar ustidan ulanmaydi: %s %s" % [at.call(-1, 0), at.call(0, 0)])
	w.free()
	S.close()
