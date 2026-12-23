class_name UiKit
extends RefCounted
## Palette, fonts, theme and small builders shared by every UI script.

const GOLD := Color("e6b85c")
const GOLD_HI := Color("ffe2a0")
const GOLD_LO := Color("8a6230")
const MAROON := Color("3a1220")
const MAROON_LO := Color("260b17")
const INDIGO := Color("1b1533")
const STONE := Color("4a3b3f")
const LOTUS := Color("e58aa6")
const IVORY := Color("f7ead0")
const DIM := Color("bfa98f")
const RED := Color("e8604c")
const GREEN := Color("7fcf8a")
const MIN_TEXT := 26

static var display: Font
static var body: Font
static var bold: Font
static var _theme: Theme

static func setup() -> void:
	if display: return
	display = load("res://assets/fonts/YatraOne-Regular.ttf")
	body = load("res://assets/fonts/Mukta-Medium.ttf")
	bold = load("res://assets/fonts/Mukta-Bold.ttf")

static func theme() -> Theme:
	setup()
	if _theme: return _theme
	var t := Theme.new()
	t.default_font = body
	t.default_font_size = 30
	t.set_color("font_color", "Label", IVORY)
	t.set_color("default_color", "RichTextLabel", IVORY)
	t.set_font("bold_font", "RichTextLabel", bold)
	t.set_font("normal_font", "RichTextLabel", body)
	t.set_font_size("normal_font_size", "RichTextLabel", 30)
	t.set_font_size("bold_font_size", "RichTextLabel", 30)
	_theme = t
	return t

static func box(bg: Color, border := GOLD_LO, width := 3, radius := 16, pad := 0.0, shadow := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.corner_detail = 8
	if pad > 0.0: s.set_content_margin_all(pad)
	if shadow > 0:
		s.shadow_color = Color(0, 0, 0, 0.45)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, shadow * 0.4)
	return s

static func label(text: String, size := 30, color := IVORY, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	setup()
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font if font else body)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func place(parent: Node, c: Control, x: float, y: float, w: float, h: float) -> Control:
	if c is Label and c.autowrap_mode != TextServer.AUTOWRAP_OFF: c.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS   # keeps the given size
	parent.add_child(c)
	c.position = Vector2(x, y)
	c.size = Vector2(w, h)
	return c

static func full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

## Largest size <= want at which text fits width (never below MIN_TEXT).
static func fit(text: String, font: Font, want: int, width: float) -> int:
	var s := want
	while s > MIN_TEXT and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > width: s -= 1
	return s

static func text(ci: CanvasItem, font: Font, rect: Rect2, s: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER, shadow := true) -> void:
	var y := rect.position.y + (rect.size.y + font.get_ascent(size) - font.get_descent(size)) * 0.5
	if shadow: ci.draw_string(font, Vector2(rect.position.x, y + 2), s, align, rect.size.x, size, Color(0, 0, 0, color.a * 0.55))
	ci.draw_string(font, Vector2(rect.position.x, y), s, align, rect.size.x, size, color)

static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

static func pop(c: Control, from := 0.86, time := 0.28) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * from
	c.modulate.a = 0.0
	var tw := c.create_tween().set_parallel().set_ignore_time_scale()
	tw.tween_property(c, "scale", Vector2.ONE, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, time * 0.6)

static func roman(n: int) -> String:
	return ["", "I", "II", "III", "IV", "V"][n]

static func signed_pct(v: float) -> String:
	return "+%d%%" % roundi(v * 100.0)

## Human text for a trait or blessing effect dictionary.
static func effect_text(e: Dictionary) -> String:
	var out: Array[String] = []
	for k in e:
		var v: float = e[k]
		match k:
			"atk": out.append(signed_pct(v) + " attack")
			"hp": out.append(signed_pct(v) + " health")
			"aspd": out.append(signed_pct(v) + " attack speed")
			"armor": out.append("+%d armor" % int(v))
			"ward": out.append("+%d ward" % int(v))
			"lifesteal": out.append("heal %d%% of damage dealt" % roundi(v * 100))
			"crit": out.append(signed_pct(v) + " critical chance")
			"spell": out.append(signed_pct(v) + " astra power")
			"mana_start": out.append("start with %d mana" % int(v))
			"start_shield": out.append("shield worth %d%% health" % roundi(v * 100))
			"rise": out.append("rises again once per battle with %d%% health" % roundi(v * 100))
			"stun_on_hit": out.append("%d%% chance to stun on hit" % roundi(v * 100))
			_: out.append("%s %s" % [k.replace("_", " "), v])
	return ", ".join(out)
