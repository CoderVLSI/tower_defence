class_name UiStory
extends Control
## Letterbox, subtitle and skip button over a story scene. main.gd turns the pages.

signal advanced
signal skipped

var _hi: Label
var _en: Label
var _panel: UiPanel

static func make(safe_top: float, safe_bot: float) -> UiStory:
	var s := UiStory.new()
	s.mouse_filter = MOUSE_FILTER_STOP
	s.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed: s.advanced.emit())
	s._build(safe_top, safe_bot)
	return s

func _build(top: float, bot: float) -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var bar := UiPanel.band(-1)
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bar)
	bar.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	bar.offset_bottom = 150 + top
	_panel = UiPanel.band(1)
	_panel.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_panel.offset_top = -470 - bot
	_hi = _line(50, UiKit.GOLD_HI, 44, 210)
	_en = _line(38, UiKit.IVORY, 256, 130)
	var tap := _line(28, UiKit.DIM, 396, 44)
	tap.text = "Tap to go on"
	var b := UiButton.make("Skip", "", false, 34)
	add_child(b)
	b.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	b.offset_left = -236; b.offset_right = -24; b.offset_top = 18 + top; b.offset_bottom = 122 + top
	b.pressed.connect(func() -> void: skipped.emit())

func _line(px: int, col: Color, y: float, h: float) -> Label:
	var l := UiKit.label("", px, col, UiKit.display if px > 30 else null, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -6)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return UiKit.place(_panel, l, 60, y, 960, h)

## Hindi listeners read both languages, everyone else English alone.
func show_line(hi: String, en: String, language: String) -> void:
	var both := language == "hi"
	_hi.text = hi if both else en
	_hi.size.y = 210 if both else 330
	_en.text = en if both else ""
	for l: Label in [_hi, _en]:
		l.modulate.a = 0.0
		create_tween().set_ignore_time_scale().tween_property(l, "modulate:a", 1.0, 0.4)
