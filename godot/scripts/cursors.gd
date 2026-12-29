class_name Cursors
## Sichqoncha kursorlari: nomi bosilganda nima bo'lishini aytadi (qaysi biri kerakligini `main._cursor` hal qiladi).
## Rasmlari data/cursors.png (tools/godot-icons.py, `CUR`), qolganlari panel ikonkalaridan. Oxiridagi "-" — xira: bu yerda amal bajarilmaydi

const SLOTS: Array[Input.CursorShape] = [Input.CURSOR_CROSS, Input.CURSOR_MOVE]   # hamma amal shu ikki shaklga navbat bilan qo'yiladi: shakl almashsa, tizim kursorni albatta yangilaydi
const FROM_ICON := {repair = "b9cf4c", sell = "ffc04a", boost = "7fd6ff", enter = "9cff9c", board = "9cff9c", amove = "ff8a5a", patrol = "7db8ff"}

static var _got := {}     # nom -> [rasm, uchi]
static var _at := {}
static var _turn := 0

static func names() -> Array:
	_load()
	return _at.keys() + FROM_ICON.keys()

static func _load() -> void:
	if _at.is_empty(): _at = JSON.parse_string(FileAccess.get_file_as_string("res://data/cursors.json"))

## tint — faqat koloniya yordami ikonkalari uchun
static func of(id: String, tint := Color.WHITE) -> Array:
	_load()
	if _got.has(id): return _got[id]
	var dim := id.ends_with("-")
	var base := id.trim_suffix("-")
	if _at.has(base):
		var q: Array = _at[base]
		var im: Image = (load("res://data/cursors.png") as Texture2D).get_image().get_region(Rect2i(int(q[0]) * 28, 0, 28, 28))
		if dim: im.adjust_bcs(0.6, 1, 0.35)
		_got[id] = [ImageTexture.create_from_image(im), Vector2(q[1], q[2])]
	else: _got[id] = [Icons.cursor(base, Color(FROM_ICON[base]) if FROM_ICON.has(base) else tint, dim), Vector2(14, 14)]
	return _got[id]

static func setup() -> void:
	for q: Array in [["arrow", Input.CURSOR_ARROW], ["hand", Input.CURSOR_POINTING_HAND]]:
		var c := of(q[0])
		Input.set_custom_mouse_cursor(c[0], q[1], c[1])

static func put(id: String, tint := Color.WHITE) -> void:
	if id == "arrow":
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		return
	var c := of(id, tint)
	_turn = 1 - _turn
	Input.set_custom_mouse_cursor(c[0], SLOTS[_turn], c[1])
	Input.set_default_cursor_shape(SLOTS[_turn])

static func clear() -> void:
	for shape: int in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND] + SLOTS: Input.set_custom_mouse_cursor(null, shape)
	_got.clear()
