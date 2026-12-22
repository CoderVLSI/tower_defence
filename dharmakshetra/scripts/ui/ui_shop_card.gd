class_name UiShopCard
extends Button
## One shop offer. Tap buys, a long press inspects.

signal inspect(id: String)

var id := ""
var affordable := true
var held := false          # owned at any star
var owned := 0             # one-star copies already owned
var completes := false     # buying this one completes a merge
var _portrait := UiPortrait.new()
var _pips: UiDraw
var _t := 0.0
var _held := -1            # msec of the press, -1 when not held
var long_pressed := false

func _init() -> void:
	focus_mode = FOCUS_NONE
	for s in ["normal", "hover", "pressed", "disabled", "focus"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())
	add_child(_portrait)
	_pips = UiDraw.make(_draw_pips)
	add_child(_pips)
	button_down.connect(func() -> void: _held = Time.get_ticks_msec(); long_pressed = false; _scale(0.96))
	button_up.connect(func() -> void: _held = -1; _scale(1.0))

func _scale(v: float) -> void:
	pivot_offset = size * 0.5
	create_tween().set_ignore_time_scale().tween_property(self, "scale", Vector2.ONE * v, 0.07)

func show_offer(id_: String, gold: int, copies: int, held_ := false) -> void:
	id = id_
	disabled = id == ""
	_portrait.visible = id != ""
	owned = copies
	held = held_
	completes = copies >= 2
	if id != "":
		var cost: int = Db.UNITS[id]["cost"]
		affordable = gold >= cost
		_portrait.ring = Db.TIER_COLORS[cost]
		_portrait.id = id
		_portrait.position = Vector2(8, 8)
		_portrait.size = Vector2(size.x - 16, size.y - 118)
		_portrait.modulate = Color.WHITE if affordable else Color(0.55, 0.5, 0.55)
		_portrait.queue_redraw()
	_pips.position = Vector2(size.x - 94, 14)
	_pips.size = Vector2(80, 32)
	_pips.queue_redraw()
	queue_redraw()

func _process(dt: float) -> void:
	_t += dt / maxf(Engine.time_scale, 0.01)
	if _held >= 0 and id != "" and Time.get_ticks_msec() - _held > 420:
		_held = -1
		long_pressed = true
		inspect.emit(id)
	if completes or held: queue_redraw()

func _draw() -> void:
	UiKit.setup()
	var r := Rect2(Vector2.ZERO, size)
	if id == "":
		draw_style_box(UiKit.box(Color(0, 0, 0, 0.28), Color(UiKit.GOLD_LO, 0.45), 2, 18), r)
		UiIcons.draw(self, "lotus", r.get_center(), 42, Color(UiKit.GOLD_LO, 0.35), Color(UiKit.GOLD_LO, 0.22))
		return
	var d: Dictionary = Db.UNITS[id]; var cost: int = d["cost"]; var tier: Color = Db.TIER_COLORS[cost]
	var fade := 1.0 if affordable else 0.5
	if completes:
		var k := 0.5 + 0.5 * sin(_t * 4.0)
		for i in 4: draw_style_box(UiKit.box(Color.TRANSPARENT, Color(UiKit.GOLD_HI, (0.45 - i * 0.1) * (0.5 + 0.5 * k)), 4, 20 + i * 4), r.grow(1 + i * 3.0))
	elif held:
		draw_style_box(UiKit.box(Color.TRANSPARENT, Color(UiKit.GOLD_HI, 0.30 + 0.12 * sin(_t * 2.5)), 4, 22), r.grow(4))
	var line := UiKit.GOLD_HI if held else tier.lerp(UiKit.GOLD_LO, 0.35)
	draw_style_box(UiKit.box(tier.lerp(UiKit.MAROON_LO, 0.72 if affordable else 0.9), Color(line, fade), 3, 18, 0.0, 6), r)
	var w := size.x; var y := size.y - 108
	var ink := Color(UiKit.IVORY, 1.0 if affordable else 0.6)
	var nm: String = d["name"]
	UiKit.text(self, UiKit.display, Rect2(6, y, w - 12, 44), nm, UiKit.fit(nm, UiKit.display, 31, w - 14), ink)
	var cy := size.y - 34
	for i in 2:
		var t: String = d["origin"] if i == 0 else d["cls"]; var tc: Color = Db.TRAITS[t]["color"]
		var c := Vector2(33 + i * 50, cy)
		draw_circle(c, 22, Color(tc.darkened(0.45), fade), true, -1, true)
		draw_arc(c, 22, 0, TAU, 32, Color(tc, fade), 2, true)
		UiIcons.draw(self, UiIcons.TRAIT_ICON[t], c, 14, ink)
	UiIcons.draw(self, "coin", Vector2(w - 60, cy), 18)
	UiKit.text(self, UiKit.bold, Rect2(w - 42, cy - 22, 34, 44), str(cost), 36, UiKit.GOLD_HI if affordable else UiKit.RED)

func _draw_pips(c: Control) -> void:
	## Copies held toward the next star.
	if id == "" or owned <= 0: return
	c.draw_style_box(UiKit.box(Color(UiKit.MAROON_LO, 0.88), UiKit.GOLD_HI, 2, 16), Rect2(Vector2.ZERO, c.size))
	for i in 3: c.draw_circle(Vector2(18 + i * 22, 16), 7, UiKit.GOLD_HI if i < mini(owned, 2) else Color(UiKit.GOLD_LO, 0.75), true, -1, true)
