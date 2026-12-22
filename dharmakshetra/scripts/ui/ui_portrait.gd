class_name UiPortrait
extends Control
## Portrait picture in a framed niche; falls back to a coloured monogram tile while no picture exists.

var id := "": set = _set_id
var ring := UiKit.GOLD
var stars := 0
var radius := 14
static var _cache := {}

static func texture(uid: String) -> Texture2D:
	if not _cache.has(uid):
		var p := Db.portrait_path(uid)
		var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
		if t:   # mipmaps keep the small tiles smooth
			var img := t.get_image()
			if img.is_compressed(): img.decompress()
			img.generate_mipmaps()
			t = ImageTexture.create_from_image(img)
		_cache[uid] = t
	return _cache[uid]

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _set_id(v: String) -> void: id = v; queue_redraw()

func _draw() -> void:
	if id == "": return
	UiKit.setup()
	var d := Db.def(id); var col: Color = d["color"]
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(UiKit.box(col.lerp(UiKit.INDIGO, 0.62), ring, 3, radius), r)
	# soft halo behind the head
	var c := Vector2(size.x * 0.5, size.y * 0.46); var m := minf(size.x, size.y)
	for i in 5: draw_circle(c, m * (0.44 - i * 0.07), Color(col.lightened(0.35), 0.10))
	var t := texture(id)
	if t:
		var s := minf(size.x, size.y) - 8
		draw_texture_rect(t, Rect2((size.x - s) * 0.5, size.y - s - 3, s, s), false)
		draw_style_box(UiKit.box(Color.TRANSPARENT, ring, 3, radius), r)
	else:
		draw_arc(c, m * 0.37, 0, TAU, 48, Color(ring, 0.6), 2, true)
		var deva: String = d["deva"]
		UiKit.text(self, UiKit.display, Rect2(0, size.y * 0.06, size.x, size.y * 0.8), _first(deva), int(m * 0.46), UiKit.IVORY)
	if stars > 0:
		var sr := maxf(11.0, size.x * 0.058)
		var pw := stars * sr * 2.2 + 10
		draw_style_box(UiKit.box(Color(UiKit.MAROON_LO, 0.82), Color(UiKit.GOLD, 0.7), 1, int(sr)), Rect2((size.x - pw) * 0.5, size.y - sr * 2 - 10, pw, sr * 2 + 6))
		for i in stars: UiIcons.draw(self, "star", Vector2(size.x * 0.5 + (i - (stars - 1) * 0.5) * sr * 2.2, size.y - sr - 7), sr * 0.92, UiKit.GOLD_HI, UiKit.GOLD)

## First written syllable of a Devanagari word.
static func _first(s: String) -> String:
	var b := TextServerManager.get_primary_interface().string_get_character_breaks(s)
	return s.substr(0, b[0]) if b.size() > 0 else s.left(1)
