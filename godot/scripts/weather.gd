extends GPUParticles2D
## Fasl zarrachalari: qishda qor, kuzda barg, cho'lda shamol uchirgan qum. Faqat ko'rinish; ekranga yopishgan
## (kamera sakraganda bo'sh joy qolmasin), piksel-art. Boshqa mavzularda o'chiq.

## Mavzu -> zarracha: soni, umri, yo'nalishi, tezligi, og'ishi (daraja), tebranishi, piksel rasmi (# — zarracha, - — soyasi), ranglari
const KINDS := {
	qish = {zoom = 2.0, n = 260, life = 6.0, dir = Vector2(0.3, 1), speed = Vector2(28, 60), spread = 12.0, sway = 9.0, art = ["##.", "##-", ".--"], colors = ["ffffffe0", "dfeaf6c0"]},
	kuz = {zoom = 2.0, n = 110, life = 7.0, dir = Vector2(1, 0.45), speed = Vector2(35, 80), spread = 18.0, sway = 30.0, art = [".###..", "#####-", ".###--", "..--.."], colors = ["d9772bff", "b5432aff", "e0ab35ff"]},
	chol = {zoom = 2.0, n = 200, life = 2.6, dir = Vector2(1, 0.12), speed = Vector2(200, 340), spread = 4.0, sway = 6.0, art = ["..##########", "----######.."], colors = ["f0d9a890", "d8b98070"]},
}

var kind := ""
var _area := Vector2.ZERO

func set_theme(theme: String) -> void:
	kind = theme if KINDS.has(theme) else ""
	visible = false
	if kind == "": return
	var k: Dictionary = KINDS[kind]
	var img := Image.create(k.art[0].length(), k.art.size(), false, Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c: String = k.art[y][x]   # soyasi to'qroq: zarracha oppoq qorda va sariq qumda ham ko'rinadi
			img.set_pixel(x, y, Color.WHITE if c == "#" else Color(0.45, 0.5, 0.68, 0.85) if c == "-" else Color.TRANSPARENT)
	texture = ImageTexture.create_from_image(img)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.direction = Vector3(k.dir.x, k.dir.y, 0)
	m.spread = k.spread
	m.gravity = Vector3.ZERO
	m.scale_min = k.zoom
	m.scale_max = k.zoom
	m.initial_velocity_min = k.speed.x
	m.initial_velocity_max = k.speed.y
	m.tangential_accel_min = -k.sway
	m.tangential_accel_max = k.sway
	var tones := Gradient.new()   # har zarrachaga shu ranglardan biri
	tones.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	tones.offsets = PackedFloat32Array(range(k.colors.size()).map(func(i: int) -> float: return float(i) / k.colors.size()))
	tones.colors = PackedColorArray(k.colors.map(func(c: String) -> Color: return Color(c)))
	var pick := GradientTexture1D.new()
	pick.gradient = tones
	m.color_initial_ramp = pick
	var fade := Gradient.new()   # paydo bo'lishi va yo'qolishi sezilmasin
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.85, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var over := GradientTexture1D.new()
	over.gradient = fade
	m.color_ramp = over
	process_material = m
	amount = k.n
	lifetime = k.life
	preprocess = k.life
	local_coords = true
	visibility_rect = Rect2(-4000, -4000, 8000, 8000)
	_area = Vector2.ZERO

## Har kadrda: ko'rinadigan sohaga mos joylashadi; o'yin to'xtaganda zarrachalar ham qotadi
func follow(view: Rect2, ratio: float, moving: bool) -> void:
	visible = kind != "" and ratio > 0.0
	if not visible: return
	position = view.get_center().floor()
	amount_ratio = ratio
	speed_scale = 1.0 if moving else 0.001   # nol bo'lsa zarrachalar umuman paydo bo'lmaydi
	# oldindan to'ldirish faqat vaqt yurayotganda ishlaydi (jang ochilayotganda u to'xtab turadi)
	if moving and _area != view.size:
		_area = view.size
		(process_material as ParticleProcessMaterial).emission_box_extents = Vector3(view.size.x * 0.6, view.size.y * 0.6, 1)
		restart()
