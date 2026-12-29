class_name Help
extends HBoxContainer
## Qo'llanma sahifasi: chapda bo'limlar, o'ngda ikonkali qisqa bandlar va tugmalar jadvali.
## Bo'lim: [nomi, ikonka, bandlar]; band: [ikonka, sarlavha, qatorlar] yoki [ikonka, sarlavha, KEYS, [[tugma, amal]...]]

const GOLD := Color("ffc04a")
const TEXT := Color("ddd3d8")
const KEYS := "keys"
const PAGES: Array[Array] = [
	["Boşlaş", "flag", [
		["flag", "Maqsad", ["Duşmanning barça binolari va köçma ştabini yöq qiling.", "Kampaniyada vazifalar çap yuqori burçakda turadi."]],
		["building", "Birinçi qadamlar", ["Avval Elektr stansiyasi, keyin Ruda zavodi quring.", "Söng Robot zavodi, Texnika zavodi va Aerodrom: keyingi binolarga yöl oçadi."]],
		["ore", "Iqtisod", ["Yiğuvçi rudani yiğadi, zavod uni pulga aylantiradi. Oltinrang ruda 1,5 baravar qimmat.", "Energiya yetmasa, quriliş sekinlaşadi, radar öçadi. Minoralar 8 soniya batareyada işlaydi, keyin butunlay öçadi. Pulemyot minorasiga energiya kerak emas.", "Şikastlangan stansiya kam energiya beradi. Duşman stansiyalarini buzsangiz, uning minoralari ham öçadi.", "Yiğuvçi ham, pul ham qolmasa, Ştab 30 soniyada bitta zaxira yiğuvçi yuboradi: öyinda bir marta, raqibga ham."]],
		["battle", "Tezkor jang", ["8 tagaça öyinçi: siz va 7 tagaça kompyuter.", "Bir xil raqamli jamoalar ittifoqçi: hujum qilmaydi, körganini bölişadi.", "Joyni köçiriş uçun öyinçini tanlab, xarita sxemasini bosing.", "Bazangiz yöq qilinsa, ittifoqçingiz tirik bölsa ham mağlub bölasiz."]]]],
	["Boşqaruv", "mouse", [
		["mouse", "Siçqonça", KEYS, "mouse"],
		["amove", "Buyruqlar", KEYS, [["A", "hujumkor yuriş"], ["S", "töxtaş"], ["X", "holat: joyida turiş, öt oçmaslik, odatdagi"], ["Z", "patrul"], ["F", "qat'iy saf"], ["D", "örnaşiş, maşinaga çiqiş va tuşiş, ştabni joylaştiriş"], ["Shift", "buyruqni navbatga qöşiş"], ["Ctrl", "hujumkor bosiş"]]],
		["infantry", "Tanlaş va guruhlar", KEYS, [["Ctrl+1..9", "guruh saqlaş"], ["Shift+1..9", "guruhga qöşiş"], ["1..9", "guruhni tanlaş"], ["Tab", "şu turdagi hammasi"], ["Ctrl+A", "butun qöşin"], ["N", "bekor yiğuvçi"], ["Shift+H", "bazaga qaytariş"]]],
		["building", "Baza", KEYS, [["Q W E R T", "quriş bölimlari"], ["G", "ta'mirlaş rejimi"], ["Y", "sotiş rejimi"], ["U", "kuçaytiriş rejimi"], ["Delete ×2", "tanlangan binoni sotiş"]]],
		["radar", "Köriniş", KEYS, [["H", "bazaga ötiş"], ["Probel", "yangi voqeaga yoki tanlanganga ötiş"], ["M", "katta radar"], ["F3", "FPS hisoblagiçi"], ["F4", "HP çiziği hammada"], ["F11", "butun ekran"], ["P", "pauza"], ["+ -", "öyin tezligi"], ["Esc", "bekor qiliş, menyu"]]]]],
	["Quriş", "building", [
		["building", "Bino va qöşin", ["Ikonkani bosing, öng tugma: bekor qiliş (Shift bilan 5 tadan). Har bölimda 30 tagaça birlik navbatda turadi.", "Bino tayyor bölgaç, ikonkani yana bosib yoki oçiq bölim harfi bilan xaritaga joylang.", "Zavod tanlansa, uning bölimi özi oçiladi."]],
		["defense", "Devor", ["Robot zavodidan keyin oçiladi. Navbatsiz, bölagi $25: xaritada sudrab çiziq torting, Shift bilan törtburçak halqa.", "Öng tugma yoki Esc tugatadi. Töp va raketa devorni buzadi, öq va olov buzmaydi."]],
		["airsea", "Suv", ["Qirğoqqa tegib turgan suv sayoz, qolgani çuqur.", "Robotlar sayoz suvdan 2 baravar sekin keçadi. Tor daryoni keçib bölmaydi, köprik kerak.", "Esminets va Radar kreyseri faqat çuqur suvda suzadi, Patrul kemasi hamma suvda.", "Suvosti kemasi butun köprik ostidan ötadi, sayoz suvda esa körinib qoladi."]],
		["airsea", "Suvga quriş", ["Kema zavodi faqat suvga quriladi va oçiq suv kerak.", "Elektr stansiyasi va köp minoralar suvda ponton ustida turadi. Ponton quriliş maydonini kengaytirmaydi."]],
		["repair", "Ta'mir va sotiş", ["Kalit yoki yorliq tugmasini, keyin binoni bosing. Xira kursor: bu yerda bölmaydi.", "Ustaxona yonidagi birliklar tez, Texnika zavodi yonidagi texnika sekinroq tiklanadi: ozroq pul ketadi."]],
		["boost", "Kuçaytiriş", ["Tadqiqot markazidan keyin U ni, keyin binoni bosing. Narxi binonikidan 2 baravar, bino 20-40 soniya işlamaydi.", "Robot va Texnika zavodidan çiqqanlar Veteran böladi, stansiya 3 baravar köp energiya beradi.", "Minoralar kuçliroq va uzoqroq otadi. Ştab, superqurol va devor kuçaytirilmaydi."]],
		["move", "Tiqilinç", ["Böş turgan birliklaringiz yöldan özi çetlanib, ötayotganga yöl beradi.", "Joyida turiş (X) buyruğini olgani qimirlamaydi: tor yölni şunday yopsa böladi."]],
		["building", "Yöl oçiş", ["Panelda faqat hozir qursa böladiganlar körinadi: har bino keyingilariga yöl oçadi.", "Elektr stansiyasi, keyin Ruda va Robot zavodi, Texnika zavodi, Aerodrom, Tadqiqot markazi.", "Har yönalişni öz binosi oçadi: robotlarni Robot zavodi, texnikani Texnika zavodi, havodagilar va zenitni Aerodrom, kemalarni Kema zavodi.", "Bino nimani oçişi izohida yozilgan. Buzilsa, u oçganlari yana yopiladi.", "Samolyot Aerodromda, kema Kema zavodi yonida, texnika Ta'mirlaş ustaxonasida tuzaladi (pulga).", "Köçma ştab uçun Ta'mirlaş ustaxonasi, qiruvçi uçun Aerodrom kerak."]],
		["star", "Yaxşilaşlar", ["Tadqiqot markazini tanlang: 5 ta yaxşilaş, bir vaqtda bittasi, pul asta ketadi.", "Yöldoş kuzatuvi xaritadagi qora pardani olib taşlaydi: yer va ruda körinadi, duşmanni esa razvedka topadi.", "Yana bossangiz bekor böladi va pul qaytadi. Markaz buzilsa iş töxtaydi, tayyorlari qoladi."]]]],
	["Jang", "battle", [
		["defense", "Minoralar", ["Hammasi 360° otadi, lekin yo yerga, yo havoga: ikkalasidan ham quring.", "Yerga: pulemyot (piyodaga), töp (texnikaga), relsli töp, Qum girdobi, gaubitsa, Dengiz qal'asi.", "Havoga: Temir qalqon (samolyotga, 9 katak), Zenit (dron va vertolyotga, 6 katak)."]],
		["move", "Joy taktikasi", ["Tepadan pastga 1 katak uzoqroq va 15% kuçliroq otiladi. Pastdan tepalik usti körinmaydi.", "Tepadan otgan birlik 2 soniya özini foş qiladi.", "Örmon yonidagi piyoda 25% kam zarar oladi, olovdan himoya yöq.", "Texnika yondan +15%, orqadan +30% zarar oladi."]],
		["select", "Otiş doirasi", ["Birlik yoki minora tanlansa çiqadi, duşmannikida ham.", "Uzuq içki doira: undan yaqinga ota olmaydi. Havorang: havoga otiş yoki kuç maydoni. Yaşil: ta'mirlaş."]],
		["star", "Veteranlik", ["3 ta yöq qiliş: +25% zarar, 10% himoya.", "7 ta: +50% zarar, 20% himoya, özini tiklaydi."]],
		["armor", "Kraterlar", ["Superqurol va Töp zarbasi yerda 2 daqiqa turadigan krater qoldiradi.", "Içidagi piyoda 25% kam zarar oladi, olovdan himoya yöq. Texnika esa 25% sekin yuradi.", "Ustiga bino qurilsa, krater tekislanadi."]],
		["strike", "Omonat qoyalar", ["Jar labidagi qoyani tank, raketa yoki artilleriya bilan ursangiz, u pastga ağdariladi: A ni, keyin qoyani bosing.", "Ostidagi hamma zarar oladi, öz birliklaringiz ham. Portlaş va Yer silkinişi ham qoyani qulatadi.", "Qulagan qoya örnidan yuriş mumkin böladi."]],
		["strike", "Buziş", ["Har bir daraxt va neytral bino buziladi: A ni, keyin nişonni bosing.", "Katakdagi hamma daraxt yiqilsa, u yerdan yuriş va quriş mumkin, örmon himoyasi esa yöqoladi."]]]],
	["Birliklar", "vehicle", [
		["armor", "Artilleriya ötirişi", ["Artilleriyani tanlab D ni bosing: ötirib, 10 örniga 13 katakka otadi, lekin 5 katakdan yaqinga ota olmaydi.", "Ötirgan artilleriya yurmaydi. Yuriş buyruği berilsa yoki D yana bosilsa, turadi.", "Uzoqdagi nişonni körsatib turadigan birlik yoki minora kerak."]],
		["armor", "Android örnaşişi", ["Androidni tanlab D ni bosing: çökkalab qalqon qöyadi, uzoqroq va tezroq otadi, 25% kam zarar oladi.", "Örnaşgan Android yurmaydi. Yuriş buyruği berilsa yoki D yana bosilsa, qalqonini yiğib turadi.", "Minomyot va artilleriya örnaşganga 2 baravar köp zarar beradi, Raketaçi va Oğir tank esa uzoqroqdan otadi."]],
		["tree", "Snayper pistirmasi", ["2 soniya qimirlamasa körinmaydi, eng yaqin robotlarni birma-bir yöq qiladi. Yaşirin otilgan öq ikki baravar kuçli.", "Otgaç 4 soniya (ormonda 3) körinib qoladi. Duşman 3 katak (ormonda 2) yaqin kelsa, payqaydi.", "Raqib ham pistirma qöyadi: konlar yonidagi ormonlardan ehtiyot böling, qidirişga texnika yuboring."]],
		["enter", "Içiga kiriş", ["Kursor yaşil strelkaga aylansa, bosing. Xira bölsa, joy yöq.", "Piyoda fuqaro binosiga kiradi va içidan otadi."]],
		["repair", "Kvadrokopter", ["Vohalar koloniyasida: 7 katak içidagi yaralangan robotga özi uçib boradi, tuzatgaç joyiga qaytadi.", "Bir robotni bir vaqtda bittasi tuzatadi, köpi yaradorlarni bölişib oladi. Hujumkor yurişda (A) jangçilar orqasida turadi."]],
		["repair", "Şar-muhandis", ["Duşman binosi, neft minorasi va Ustaxonani egallaydi: atrofida quriş mumkin böladi.", "Öz binosini ta'mirlaydi. Buzilgan köprik yonida 20 soniya tursa, uni tiklaydi."]],
		["board", "Robot + maşina", ["Robotni tanlab, Razvedka maşinasini bosing yoki ikkalasini tanlab B: maşina yangi turga aylanadi.", "Android: qöş pulemyot. Kentavr-raketa: raketa. Minomyot-android: minomyot.", "Snayper: uzoqdan otiş. Gorilla-mex: zirh va minigun. Muhandis: texnikani ta'mirlaş.", "Maşina yöq qilinsa, robot yarim HP bilan omon qoladi."]],
		["airsea", "Havo", ["Aerodrom mini-xaritani yoqadi va samolyotlarni çiqaradi, 4 ta joyi bor.", "Samolyot faqat buyruq bilan hujum qiladi, öq-dorisi tugasa qaytadi. Unga faqat havoga otadigan qurol yetadi."]]]],
	["Xarita", "radar", [
		["flag", "Muhim joylar", ["Neft minorasi: muhandis egallasa, har 10 soniyada $50.", "Kuzatuv minorasi: jangovar birlik yonida 4 soniya tursa, sizga ötadi va uzoqni körsatadi."]],
		["radar", "Tayyor xaritalar", ["Tezkor jangda \"Tasodifiy xarita\" örniga nomli xaritani tanlang: u har safar bir xil.", "Qöş dara: boy konlar qal'a xarobasi va karyerda. Daryodan markazdagi keçuv yoki ikki köprikdan ötiladi, köprikni buzsa böladi."]],
		["move", "Xarita turlari", ["Vodiy: köllar, tepaliklar va örmonlar.", "Çöl: suv faqat vohalarda, kema deyarli qurilmaydi.", "Qişki: muz ustidan yuriladi, lekin qurib bölmaydi.", "Marjon orollar: har baza öz orolida, boy konlar boşqa orollarda. Köprikni buzsangiz, duşman yöli yopiladi, kemalarga esa oçiladi."]],
		["select", "Belgilar", ["Pastdagi qator: saqlangan guruhlar. Bosilsa tanlanadi, ikki marta bosilsa kamera ham boradi.", "Çetdagi qizil strelka: ekrandan taşqarida hujum. Xabarni bosiş ham öşa joyga olib boradi.", "Birlik yonida sariq uçburçak: tepalikda, yaşil nuqta: örmon himoyasida."]],
		["frost", "Kun vaqti", ["Tong, kunduz, şom, tun, kuz yoki qiş faqat körinişni özgartiradi, qoidalar bir xil."]]]],
	["Koloniyalar", "primary", []],
]
const MOUSE := {
	true: [["Çap", "tanlaş, buyruq beriş"], ["Öng", "bekor qiliş"], ["Çap, sudraş", "ramka bilan tanlaş"], ["Öng, sudraş", "kamera"], ["Çap ×2", "şu turning hammasi"], ["Shift+çap", "tanlovga qöşiş"], ["Radar, çap", "kamerani suriş"], ["Radar, öng", "buyruq"]],
	false: [["Çap", "tanlaş"], ["Öng", "buyruq beriş"], ["Çap, sudraş", "ramka bilan tanlaş"], ["Öng, sudraş", "kamera"], ["Çap ×2", "şu turning hammasi"], ["Shift+çap", "tanlovga qöşiş"], ["Radar, çap", "kamerani suriş"], ["Radar, öng", "buyruq"]]}
const WIDE := 640.0

static var last := 0   # oxirgi ochilgan bo'lim
var classic := true
var _tabs: Array[Button] = []
var _scroll := ScrollContainer.new()
var _body := VBoxContainer.new()

func _init(tall: float, classic_: bool) -> void:
	classic = classic_
	add_theme_constant_override("separation", 14)
	var side := VBoxContainer.new()
	add_child(side)
	for i in PAGES.size():
		var b := Button.new()
		b.text = PAGES[i][0]
		b.icon = Icons.big(PAGES[i][1])
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(150, 38)
		b.add_theme_constant_override("h_separation", 10)
		b.pressed.connect(func() -> void: Snd.play("click"); show_part(i))
		side.add_child(b)
		_tabs.append(b)
	_scroll.custom_minimum_size = Vector2(WIDE + 16, tall)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_body.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 6)
	_scroll.add_child(_body)
	show_part(last)

func show_part(i: int) -> void:
	last = i
	for j in _tabs.size(): _tabs[j].set_pressed_no_signal(j == i)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_scroll.scroll_vertical = 0
	if PAGES[i][2].is_empty(): _colonies()
	for q: Array in PAGES[i][2]:
		_head(q[1], Icons.big(q[0]))
		if q[2] is String: _keys(MOUSE[classic] if q[3] is String else q[3])
		else: for t: String in q[2]: _line(t)
		_gap()

func _label(t: String, col: Color, n: int, width: float, on: Control) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("line_spacing", 0)
	UiTheme.type(l, n)
	if width > 0:
		l.custom_minimum_size.x = width
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	on.add_child(l)
	return l

func _head(t: String, pic: Texture2D, note := "") -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_body.add_child(h)
	var p := TextureRect.new()
	p.texture = pic
	p.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	h.add_child(p)
	_label(t, GOLD, 15, 0, h).size_flags_vertical = SIZE_SHRINK_CENTER
	if note != "": _label(note, Color("9a90a4"), 13, 0, h).size_flags_vertical = SIZE_SHRINK_CENTER

func _line(t: String, mark := "•", col := Color("8a8094")) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	_body.add_child(h)
	var d := _label(mark, col, 13, 0, h)
	d.custom_minimum_size.x = 14
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	d.size_flags_vertical = SIZE_SHRINK_BEGIN
	_label(t, TEXT, 13, WIDE - 26, h)

func _gap() -> void:
	var c := Control.new()
	c.custom_minimum_size.y = 6
	_body.add_child(c)

## Tugmalar ikki ustunda: ramkadagi tugma va uning amali
func _keys(list: Array) -> void:
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 4)
	_body.add_child(g)
	for q: Array in list:
		var k := _label(q[0], Color("f1e7da"), 13, 0, g)
		k.custom_minimum_size.x = 104
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k.add_theme_stylebox_override("normal", UiTheme.box(Color("2c2733"), Color("6a6076"), 6, 1))
		_label(q[1], TEXT, 13, 0, g).custom_minimum_size.x = 196

func _colonies() -> void:
	_line("Har koloniyada bitta maxsus obyekt bor, odatda Ta'mirlaş ustaxonasidan keyin oçiladi (Dron tödasi Aerodrom, Dengiz qal'asi Kema zavodi bilan).")
	_line("Yordam tekin: Aerodrom va maxsus obyekt tirik bölsa töladi, duşmanni yöq qilsangiz tezroq. Tugmasi panelda çiqadi.")
	_gap()
	for k: Dictionary in DB.c.COLONIES:
		var a := AtlasTexture.new()
		a.atlas = Sprites.icons
		a.region = Sprites.icon_rect(Sprites.skin(k.element, 0, int(k.faction)), 2 if int(k.faction) else 0)
		_head(k.name, a, DB.c.FACTIONS[int(k.faction)].name)
		_line(k.desc)
		if not k.perks.is_empty():
			_line(k.perks.plus, "+", Color("9cff9c"))
			_line(k.perks.minus, "-", Color("ff8a6a"))
			_line("Yordam: %s. %s" % [k.perks.support.name, k.perks.support.desc], "•", Color("7dd0ff"))
		_gap()
