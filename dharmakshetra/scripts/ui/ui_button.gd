class_name UiButton
extends Button
## Lacquered button with an optional icon and a second line. Drawn by hand so that it reads the same in every state.

var icon_id := "": set = _set_icon
var caption := "": set = _set_caption
var sub := "": set = _set_sub          # small second line (or cost)
var sub_icon := "": set = _set_sub_icon
var size_px := 34
var primary := false
var dim := false: set = _set_dim       # looks unavailable but still answers taps (so that the reason can be shown)
var active := false: set = _set_active
var tint := UiKit.GOLD

static func make(text_: String, icon_ := "", primary_ := false, px := 34) -> UiButton:
	var b := UiButton.new()
	b.caption = text_; b.icon_id = icon_; b.primary = primary_; b.size_px = px
	b.focus_mode = Control.FOCUS_NONE
	for s in ["normal", "hover", "pressed", "disabled", "focus"]: b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.button_down.connect(b._press.bind(true)); b.button_up.connect(b._press.bind(false))
	return b

func _set_icon(v: String) -> void: icon_id = v; queue_redraw()
func _set_caption(v: String) -> void: caption = v; queue_redraw()
func _set_sub(v: String) -> void: sub = v; queue_redraw()
func _set_sub_icon(v: String) -> void: sub_icon = v; queue_redraw()
func _set_dim(v: bool) -> void: dim = v; queue_redraw()
func _set_active(v: bool) -> void: active = v; queue_redraw()

func _press(down: bool) -> void:
	pivot_offset = size * 0.5
	create_tween().set_ignore_time_scale().tween_property(self, "scale", Vector2.ONE * (0.95 if down else 1.0), 0.07)

func _draw() -> void:
	UiKit.setup()
	var off := disabled or dim
	var bg := UiKit.STONE.darkened(0.25)
	if primary: bg = Color("a8432c")
	elif active: bg = Color("6b4a1c")
	if off: bg = bg.lerp(Color("2b2228"), 0.65)
	if is_pressed(): bg = bg.darkened(0.2)
	var line := Color(tint, 0.35) if off else (UiKit.GOLD_HI if primary or active else tint)
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(UiKit.box(bg, line, 3, 18, 0.0, 8), r)
	draw_style_box(UiKit.box(Color(1, 1, 1, 0.05), Color(line, 0.35), 1, 12), r.grow(-8))
	var ink := Color(UiKit.IVORY, 0.45) if off else UiKit.IVORY
	var has_text := caption != ""
	var main_h := size.y * (0.56 if sub != "" else 1.0)
	var top := size.y * 0.06 if sub != "" else 0.0
	if not has_text:
		if icon_id != "": UiIcons.draw(self, icon_id, Vector2(size.x * 0.5, top + main_h * 0.5), minf(size.x, size.y) * (0.29 if sub == "" else 0.22), ink)
	else:
		var f := UiKit.display
		var ir := size_px * 0.52 if icon_id != "" else 0.0
		var px := UiKit.fit(caption, f, size_px, size.x - 28 - ir * 2.6)
		var tw := f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var x := (size.x - tw - ir * 2.6) * 0.5
		if icon_id != "": UiIcons.draw(self, icon_id, Vector2(x + ir, top + main_h * 0.5), ir, ink)
		UiKit.text(self, f, Rect2(x + ir * 2.6, top, tw + 2, main_h), caption, px, ink)
	if sub != "":
		var f2 := UiKit.bold; var tw2 := f2.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		var ir2 := 15.0 if sub_icon != "" else 0.0
		var x2 := (size.x - tw2 - ir2 * 2.5) * 0.5
		if ir2 > 0: UiIcons.draw(self, sub_icon, Vector2(x2 + ir2, size.y * 0.74), ir2)
		UiKit.text(self, f2, Rect2(x2 + ir2 * 2.5, size.y * 0.55, tw2 + 2, size.y * 0.38), sub, 28, Color(UiKit.GOLD_HI, ink.a))
