class_name Hud
extends CanvasLayer
## The whole interface: title, prep HUD, battle HUD, sheets, results, blessings. Built in code, driven by RunState signals.

signal start_pressed
signal continue_pressed
signal blessing_chosen(id: String)
signal astra_chosen(id: String)
signal astra_invoked(id: String)          # a divine astra tapped in battle
signal item_chosen(id: String)
signal duel_pressed(mine: Dictionary, rival: Dictionary)
signal close_ups_toggled(on: bool)
signal restart_pressed
signal march_pressed                    # on into the endless march
signal speed_toggled(speed: float)
signal sfx(name: String)
signal new_run_pressed
signal load_run_pressed
signal title_pressed                    # leave the run and return to the title
signal mute_toggled(muted: bool)
signal voice_changed(language: String)   # "hi", "en" or "" for none

const W := 1080.0
const TOP_H := 240.0
const BOT_H := 560.0
const BAR_H := 156.0
const ASTRA_H := 212.0                     # row of divine astras above the battle bar

var run: RunState
var board: Node3D
var muted := false: set = _set_muted
var voice := "hi"
var close_ups := true
var story: UiStory                        # the scene being told, if any

var root: Control
var _top: UiPanel
var _bot: UiPanel
var _hud: Control                       # everything that belongs to a run in progress
var _bar: UiPanel                       # slim battle bar
var _boss: Control
var _modal: Control                     # one modal at a time, above the HUD
var _toasts: VBoxContainer
var _title: Control
var _sell: UiDraw
var _drag: Dictionary = {}
var _drag_value := 0
var _sim: BattleSim
var _speed := 1.0
var _bosses: Array = []
var _safe_top := 0.0
var _safe_bot := 0.0
var _bot_y := 0.0
var _last_act := ""
var _shown_gold := 0.0
var _last_level := 0
var _slide: Tween
var _intro: UiDraw
var _intro_t := 0.0
var _modal_close := Callable()          # what the back button / scrim tap does; invalid = modal must be answered
var _modal_kind := ""

var _act_name: Label
var _act_deva: Label
var _life: UiDraw
var _track: UiDraw
var _bless_row: HBoxContainer
var _chips: Control
var _gold: UiDraw
var _level: UiDraw
var _field: UiDraw
var _cards: Array[UiShopCard] = []
var _b_reroll: UiButton
var _b_xp: UiButton
var _b_lock: UiButton
var _b_start: UiButton
var _b_speed: UiButton
var _b_astras: UiButton
var _b_items: UiButton
var _power: UiDraw
var _astra_row: Control                    # one button per astra held, during battle
var _astra_was: Dictionary = {}            # id -> ready last frame
var _banner: UiDraw
var _timer: UiDraw

# ---------------------------------------------------------------- construction

func _init() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_layout)
	_layout()

func _build() -> void:
	if root: return
	root = Control.new()
	root.theme = UiKit.theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_hud = _pane(root)
	_build_top()
	_build_bottom()
	_build_battle()
	_toasts = VBoxContainer.new()
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toasts.add_theme_constant_override("separation", 10)
	root.add_child(_toasts)
	_hud.visible = false

func _pane(parent: Control) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return UiKit.full(c)

func _btn(parent: Control, b: UiButton, x: float, y: float, w: float, h: float, fn: Callable, sound := "tap") -> UiButton:
	UiKit.place(parent, b, x, y, w, h)
	b.pressed.connect(func() -> void:
		if sound != "": sfx.emit(sound)
		fn.call())
	return b

func _build_top() -> void:
	_top = UiPanel.band(-1)
	_top.mouse_filter = Control.MOUSE_FILTER_STOP
	_hud.add_child(_top)
	var c := _pane(_top); c.name = "In"
	_act_name = UiKit.place(c, UiKit.label("", 34, UiKit.GOLD_HI, UiKit.display), 20, 2, 386, 46)
	_act_deva = UiKit.place(c, UiKit.label("", 28, UiKit.DIM, UiKit.display), 20, 44, 386, 40)
	_bless_row = HBoxContainer.new()
	_bless_row.add_theme_constant_override("separation", 0)
	_bless_row.alignment = BoxContainer.ALIGNMENT_END
	_bless_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.place(c, _bless_row, 412, 0, 356, 88)
	_life = UiKit.place(c, UiDraw.make(_draw_life), 776, 4, 190, 80)
	_btn(c, UiButton.make("", "menu"), 980, 2, 88, 88, open_menu)
	_track = UiKit.place(c, UiDraw.make(_draw_track), 16, 91, W - 32, 34)
	_chips = UiKit.place(c, Control.new(), 16, 126, W - 32, 88)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _build_bottom() -> void:
	_bot = UiPanel.band(1)
	_bot.mouse_filter = Control.MOUSE_FILTER_STOP
	_hud.add_child(_bot)
	var c := _pane(_bot); c.name = "In"
	_gold = UiKit.place(c, UiDraw.make(_draw_gold), 20, 32, 330, 80)
	_level = UiKit.place(c, UiDraw.make(_draw_level), 366, 32, 436, 80)
	_field = UiKit.place(c, UiDraw.make(_draw_field), 818, 32, 242, 80)
	var cw := (W - 32 - 4 * 12) / 5.0
	for i in Db.SHOP_SLOTS:
		var card := UiShopCard.new()
		UiKit.place(c, card, 16 + i * (cw + 12), 124, cw, 296)
		card.pressed.connect(_on_card.bind(i))
		card.inspect.connect(func(id: String) -> void:
			sfx.emit("tap")
			inspect({"id": id, "star": 1, "shop": true}))
		_cards.append(card)
	_b_lock = _btn(c, UiButton.make("", "unlock"), 16, 434, 112, 110, func() -> void: run.toggle_lock())
	_b_reroll = _btn(c, UiButton.make("Reroll", "reroll", false, 32), 140, 434, 214, 110, _on_reroll, "")
	_b_xp = _btn(c, UiButton.make("Buy XP", "xp", false, 32), 366, 434, 214, 110, _on_xp, "")
	_b_start = _btn(c, UiButton.make("Begin Battle", "", true, 46), 592, 434, 472, 110, func() -> void: start_pressed.emit(), "")
	_b_astras = _btn(c, UiButton.make("", "volley"), 592, 434, 112, 110, show_astras)
	_b_astras.visible = false
	_b_items = _btn(c, UiButton.make("", "gem"), 716, 434, 112, 110, show_items)
	_b_items.visible = false
	_sell = UiKit.place(_bot, UiDraw.make(_draw_sell), 20, 40, W - 40, BOT_H - 60)
	_sell.visible = false

func _build_battle() -> void:
	_bar = UiPanel.band(1)
	_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_hud.add_child(_bar)
	_timer = UiKit.place(_bar, UiDraw.make(_draw_timer), 24, 34, 700, 100)
	_b_speed = _btn(_bar, UiButton.make("Speed x1", "", false, 38), W - 324, 36, 300, 100, _on_speed)
	_astra_row = UiKit.place(_bar, Control.new(), 0, 26, W, ASTRA_H)
	_astra_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss = _pane(_hud)
	_boss.visible = false

func bind(run_: RunState, board_: Node3D) -> void:
	_build()
	run = run_
	board = board_
	run.changed.connect(refresh)
	run.phase_changed.connect(_on_phase)
	run.blessing_offered.connect(show_blessings)
	run.astra_offered.connect(show_astra_choice)
	run.item_offered.connect(show_item_choice)
	run.message.connect(toast)
	run.merged.connect(func(p: Dictionary) -> void:
		toast("%s ascends to %d stars" % [Db.def(p["id"])["name"], p["star"]]))
	if board:
		board.set("ui_blocker", blocks)
		board.connect("piece_tapped", inspect)
		board.connect("piece_drag", _on_drag)
		board.connect("power", show_power)
		board.connect("sell_dropped", _on_sell_dropped)
	_layout()

# ---------------------------------------------------------------- layout

func _layout() -> void:
	if root == null or not is_inside_tree(): return
	var vs := get_viewport().get_visible_rect().size
	root.position = Vector2.ZERO
	root.size = vs
	_safe_top = 0.0; _safe_bot = 0.0
	if OS.has_feature("mobile"):
		var win := Vector2(DisplayServer.window_get_size()); var sa := DisplayServer.get_display_safe_area()
		if win.y > 0 and sa.size.y > 0:
			var k := vs.y / win.y
			_safe_top = clampf(sa.position.y * k, 0, 160)
			_safe_bot = clampf((win.y - sa.end.y) * k, 0, 110)
	# phones without extra height have no room to spare: keep the board window intact
	var spare := maxf(0.0, vs.y - 1920.0)
	_safe_bot = minf(_safe_bot, spare)
	_top.position = Vector2.ZERO
	_top.size = Vector2(W, TOP_H + _safe_top)
	(_top.get_node("In") as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	(_top.get_node("In") as Control).offset_top = _safe_top
	_bot_y = vs.y - BOT_H - _safe_bot
	_bot.size = Vector2(W, BOT_H + _safe_bot)
	_place_panels(false)
	_toasts.position = Vector2(60, TOP_H + _safe_top + 100)
	_toasts.size = Vector2(W - 120, 300)
	_update_sell_rect()

func _size_bar() -> void:
	var up := ASTRA_H if run and not run.astras.is_empty() else 0.0
	_bar.size = Vector2(W, BAR_H + up + _safe_bot)
	_astra_row.visible = up > 0.0
	_timer.position.y = 34 + up
	_b_speed.position.y = 36 + up

func _place_panels(animate: bool) -> void:
	_size_bar()
	var vs := root.size
	var fighting := run != null and run.phase != RunState.Phase.PREP
	var bot := vs.y + 40 if fighting else _bot_y
	var bar := vs.y - _bar.size.y if run != null and run.phase == RunState.Phase.BATTLE else vs.y + 40
	if _slide: _slide.kill()
	if animate:
		_slide = create_tween().set_parallel().set_ignore_time_scale().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide.tween_property(_bot, "position:y", bot, 0.4)
		_slide.tween_property(_bar, "position:y", bar, 0.4)
	else:
		_bot.position.y = bot
		_bar.position.y = bar

## True where the interface covers the board (screen position in viewport coordinates).
func blocks(pos: Vector2) -> bool:
	if _title and _title.visible: return true
	if _modal or story: return true
	if not _hud.visible: return false
	if pos.y < TOP_H + _safe_top: return true
	if _bot.get_global_rect().has_point(pos) or _bar.get_global_rect().has_point(pos): return true
	return false

# ---------------------------------------------------------------- refreshing

func refresh() -> void:
	if run == null: return
	var act := Db.act_for_round(run.round_no)
	var num := Db.scene_number(run.round_no)
	_act_name.text = act["name"]
	if run.duel: _act_name.text = "Friend battle"
	_act_name.add_theme_font_size_override("font_size", UiKit.fit(_act_name.text, UiKit.display, 38, 384))
	_act_deva.text = act["deva"] if run.duel else ("Endless   %s" % act["deva"] if run.is_endless() else "Act %s   %s" % [UiKit.roman(num), act["deva"]])
	_track.visible = not run.duel
	_life.visible = not run.duel
	_refresh_blessings()
	_refresh_chips()
	_b_astras.visible = not run.astras.is_empty()
	_b_astras.sub = "x%d" % run.astras.size()
	var bag := run.held_items()
	_b_items.visible = not bag.is_empty()
	_b_items.sub = "x%d" % bag.size()
	_b_items.active = not run.items.is_empty()          # something lies unused
	_b_items.position.x = 716 if _b_astras.visible else 592
	_b_start.position.x = 592 + 124 * (int(_b_astras.visible) + int(_b_items.visible))
	_b_start.caption = "Battle" if _b_astras.visible and _b_items.visible else "Begin Battle"
	_b_start.size.x = 1064 - _b_start.position.x
	for i in _cards.size():
		var id: String = run.shop[i] if i < run.shop.size() else ""
		var copies := 0; var held := false
		if id != "":
			for p: Dictionary in run.pieces.values():
				if p["id"] == id:
					held = true
					if p["star"] == 1: copies += 1
		_cards[i].show_offer(id, run.gold, copies, held)
	_b_reroll.sub = "Free x%d" % run.free_rerolls if run.free_rerolls > 0 else str(Db.REROLL_COST)
	_b_reroll.sub_icon = "" if run.free_rerolls > 0 else "coin"
	_b_reroll.dim = run.free_rerolls == 0 and run.gold < Db.REROLL_COST
	var maxed := run.level >= Db.MAX_LEVEL
	_b_xp.sub = "Highest" if maxed else str(Db.XP_COST)
	_b_xp.sub_icon = "" if maxed else "coin"
	_b_xp.dim = maxed or run.gold < Db.XP_COST
	_b_lock.icon_id = "lock" if run.shop_locked else "unlock"
	_b_lock.active = run.shop_locked
	_b_start.dim = run.board_pieces().is_empty()
	if run.level > _last_level and _last_level > 0 and _hud.visible:
		sfx.emit("level_up")
		toast("Level %d: %d heroes may take the field" % [run.level, run.team_size()])
	_last_level = run.level
	for d: UiDraw in [_life, _track, _gold, _level, _field]: d.queue_redraw()

func _refresh_blessings() -> void:
	if _bless_row.get_child_count() == run.blessings.size() and _bless_row.get_meta("ids", []) == run.blessings: return
	UiKit.clear(_bless_row)
	_bless_row.set_meta("ids", run.blessings.duplicate())
	for id: String in run.blessings:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for s in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
		b.custom_minimum_size = Vector2(88, 88)
		b.draw.connect(func() -> void: draw_emblem(b, id, b.size * 0.5, 36))
		b.pressed.connect(func() -> void:
			sfx.emit("tap")
			_show_blessing_detail(id))
		_bless_row.add_child(b)

static func draw_emblem(ci: CanvasItem, id: String, c: Vector2, r: float) -> void:
	var table: Dictionary = Db.ASTRAS if Db.ASTRAS.has(id) else (Db.ITEMS if Db.ITEMS.has(id) else Db.BLESSINGS)
	var icons: Dictionary = UiIcons.ASTRA_ICON if Db.ASTRAS.has(id) else (UiIcons.ITEM_ICON if Db.ITEMS.has(id) else UiIcons.BLESSING_ICON)
	var col: Color = table[id]["color"]
	ci.draw_circle(c, r, Color("1c1030").lerp(col, 0.22), true, -1, true)
	ci.draw_circle(c, r * 0.8, Color(col, 0.14), true, -1, true)
	ci.draw_arc(c, r, 0, TAU, 64, UiKit.GOLD, maxf(2.0, r * 0.045), true)
	if r > 60:
		ci.draw_arc(c, r * 0.88, 0, TAU, 64, Color(UiKit.GOLD, 0.5), 1.5, true)
		for i in 24: ci.draw_circle(c + Vector2.from_angle(TAU * i / 24) * r * 0.94, r * 0.018, UiKit.GOLD_HI, true, -1, true)
	UiIcons.draw(ci, icons[id], c, r * 0.60, col.lightened(0.28), col.darkened(0.42))

func _refresh_chips() -> void:
	var list := run.active_traits()
	var w := (W - 32 - 7 * 8) / 8.0
	while _chips.get_child_count() < list.size():
		var chip := UiChip.new()
		UiKit.place(_chips, chip, _chips.get_child_count() * (w + 8), 0, w, 88)
		chip.pressed.connect(func() -> void:
			sfx.emit("tap")
			_show_trait(chip.info))
	for i in _chips.get_child_count():
		var ch: UiChip = _chips.get_child(i)
		ch.visible = i < list.size()
		if ch.visible: ch.show_trait(list[i])
	var hint: Label = _chips.get_meta("hint") if _chips.has_meta("hint") else null
	if hint == null:
		hint = UiKit.label("Heroes of one kin or calling strengthen each other.", 28, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER)
		_top.get_node("In").add_child(hint)
		hint.position = Vector2(16, 126); hint.size = Vector2(W - 32, 88)
		_chips.set_meta("hint", hint)
	hint.visible = list.is_empty()

func _process(dt: float) -> void:
	if run == null or not _hud.visible: return
	var rd := dt / maxf(Engine.time_scale, 0.01)
	if _intro: _run_intro(rd)
	if absf(_shown_gold - run.gold) > 0.05:
		_shown_gold = move_toward(_shown_gold, run.gold, maxf(12.0, absf(run.gold - _shown_gold) * 6.0) * rd)
		_gold.queue_redraw()
	if run.phase == RunState.Phase.BATTLE:
		_timer.queue_redraw()
		_tick_astras()
		for b: UiDraw in _bosses: b.queue_redraw()

# ---------------------------------------------------------------- drawn parts

func _niche(c: Control, fill := 0.30) -> void:
	c.draw_style_box(UiKit.box(Color(0, 0, 0, fill), Color(UiKit.GOLD_LO, 0.7), 2, 18), Rect2(Vector2.ZERO, c.size))

func _draw_life(c: Control) -> void:
	if run == null: return
	_niche(c)
	UiIcons.draw(c, "flame", Vector2(44, 40), 30)
	var frac := clampf(run.life / float(Db.START_LIFE), 0, 1)
	UiKit.text(c, UiKit.bold, Rect2(80, 4, 100, 52), str(run.life), 44, UiKit.IVORY if frac > 0.3 else UiKit.RED)
	c.draw_style_box(UiKit.box(Color(0, 0, 0, 0.5), Color.TRANSPARENT, 0, 5), Rect2(84, 57, 92, 10))
	if frac > 0: c.draw_style_box(UiKit.box(Color("ff9a3c") if frac > 0.3 else UiKit.RED, Color.TRANSPARENT, 0, 5), Rect2(84, 57, maxf(10, 92 * frac), 10))

func _draw_track(c: Control) -> void:
	if run == null: return
	var n := Db.MAX_ROUND; var y := 17.0; var x0 := 26.0; var step := (c.size.x - 52) / (n - 1)
	c.draw_line(Vector2(x0, y), Vector2(x0 + step * (n - 1), y), Color(UiKit.GOLD_LO, 0.8), 3, true)
	c.draw_line(Vector2(x0, y), Vector2(x0 + step * ((run.round_no - 1) % n), y), UiKit.GOLD, 4, true)
	var first := run.round_no - (run.round_no - 1) % n          # the endless march turns to a new row of fifteen
	for r in range(first, first + n):
		var p := Vector2(x0 + step * (r - first), y); var boss := _has_boss(r)
		var col := UiKit.GOLD if r < run.round_no else (UiKit.GOLD_HI if r == run.round_no else Color("5b4048"))
		if r == run.round_no:
			c.draw_circle(p, 17, Color("a8432c"), true, -1, true)
			c.draw_arc(p, 17, 0, TAU, 32, UiKit.GOLD_HI, 2.5, true)
			UiKit.text(c, UiKit.bold, Rect2(p.x - 20, p.y - 17, 40, 34), str(r), 26, UiKit.IVORY)
			if boss:
				for s: float in [-1.0, 1.0]: UiIcons.draw(c, "diamond", p + Vector2(25 * s, 0), 7, UiKit.RED)
		elif boss:
			UiIcons.draw(c, "diamond", p, 15, UiKit.GOLD_LO if r < run.round_no else UiKit.RED)
			UiIcons.draw(c, "diamond", p, 7, UiKit.MAROON_LO)
		else:
			c.draw_circle(p, 7, col, true, -1, true)

static func _has_boss(r: int) -> bool:
	for w: Array in Db.wave(r):
		if Db.ENEMIES[w[0]].get("boss", false): return true
	return false

func _draw_gold(c: Control) -> void:
	if run == null: return
	_niche(c)
	UiIcons.draw(c, "coin", Vector2(42, 40), 28)
	var s := str(roundi(_shown_gold))
	UiKit.text(c, UiKit.bold, Rect2(82, 0, 90, 80), s, 48, UiKit.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT)
	var i := mini(RunState.MAX_INTEREST, run.gold / 10)
	UiKit.text(c, UiKit.body, Rect2(158, 6, 164, 36), "Interest +%d" % i, 26, UiKit.GOLD_HI if i > 0 else UiKit.DIM)
	for k in RunState.MAX_INTEREST: c.draw_circle(Vector2(188 + k * 26, 56), 8, UiKit.GOLD if k < i else Color(UiKit.GOLD_LO, 0.5), true, -1, true)

func _draw_level(c: Control) -> void:
	if run == null: return
	_niche(c)
	UiKit.text(c, UiKit.display, Rect2(18, 0, 150, 80), "Level %d" % run.level, 38, UiKit.IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	var need: int = Db.XP_TO_LEVEL.get(run.level, 0)
	var r := Rect2(176, 22, 240, 36)
	c.draw_style_box(UiKit.box(Color(0, 0, 0, 0.5), Color(UiKit.GOLD_LO, 0.8), 2, 18), r)
	var f := 1.0 if need == 0 else clampf(float(run.xp) / need, 0, 1)
	if f > 0: c.draw_style_box(UiKit.box(Color("6a55c8"), Color("a998ff"), 1, 15), Rect2(r.position + Vector2(3, 3), Vector2(maxf(30, (r.size.x - 6) * f), r.size.y - 6)))
	UiKit.text(c, UiKit.bold, r, "Highest" if need == 0 else "%d / %d xp" % [run.xp, need], 26, UiKit.IVORY)

func _draw_field(c: Control) -> void:
	if run == null: return
	_niche(c)
	var n := run.board_pieces().size(); var m := run.team_size()
	UiIcons.draw(c, "heroes", Vector2(38, 40), 24, UiKit.GOLD)
	UiKit.text(c, UiKit.bold, Rect2(72, 0, 80, 80), "%d/%d" % [n, m], 42, UiKit.GREEN if n == m else UiKit.GOLD_HI)
	UiKit.text(c, UiKit.body, Rect2(150, 0, 86, 80), "on field", 26, UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT)

func _draw_timer(c: Control) -> void:
	if run == null: return
	var t := _sim.time if _sim else 0.0
	var left := maxf(0.0, 40.0 - t)
	UiIcons.draw(c, "hourglass", Vector2(38, 50), 30, UiKit.GOLD if left > 10 else UiKit.RED)
	UiKit.text(c, UiKit.bold, Rect2(82, 0, 110, 100), "%d s" % ceili(left), 46, UiKit.IVORY if left > 10 else UiKit.RED, HORIZONTAL_ALIGNMENT_LEFT)
	var h := 0; var f := 0
	if _sim:
		for u: Dictionary in _sim.units.values():
			if u["alive"]:
				if u["team"] == 0: h += 1
				else: f += 1
	UiKit.text(c, UiKit.display, Rect2(210, 0, 240, 100), "Heroes %d" % h, 38, UiKit.GOLD_HI)
	UiKit.text(c, UiKit.display, Rect2(450, 0, 240, 100), ("Rivals %d" if run.duel else "Asuras %d") % f, 38, Color("e89a8a"))

func _draw_sell(c: Control) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	c.draw_style_box(UiKit.box(Color(0.5, 0.13, 0.12, 0.55), UiKit.GOLD_HI, 4, 30), r)
	c.draw_style_box(UiKit.box(Color.TRANSPARENT, Color(UiKit.GOLD_HI, 0.35), 2, 22), r.grow(-14))
	var mid := r.get_center()
	UiKit.text(c, UiKit.display, Rect2(0, mid.y - 150, r.size.x, 80), "Release to sell", 60, UiKit.IVORY)
	if _drag.has("id"): UiKit.text(c, UiKit.body, Rect2(0, mid.y - 70, r.size.x, 50), "%s, %d star%s" % [Db.def(_drag["id"])["name"], _drag["star"], "" if _drag["star"] == 1 else "s"], 34, UiKit.DIM)
	UiIcons.draw(c, "coin", mid + Vector2(-60, 60), 46)
	UiKit.text(c, UiKit.bold, Rect2(mid.x + 6, mid.y + 10, 200, 100), "+%d" % _drag_value, 76, UiKit.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT)

# ---------------------------------------------------------------- shop actions

func _on_card(i: int) -> void:
	if _cards[i].long_pressed: return
	if run.phase != RunState.Phase.PREP: return
	var id: String = run.shop[i]
	if run.buy(i):
		sfx.emit("buy")
		sfx.emit("vo_pick_" + id)
	else: _deny(_cards[i])

func _on_reroll() -> void:
	if run.reroll():
		sfx.emit("reroll")
		for i in _cards.size():
			var c := _cards[i]
			c.modulate.a = 0.0
			var tw := create_tween().set_ignore_time_scale()
			tw.tween_interval(0.04 * i)
			tw.tween_property(c, "modulate:a", 1.0, 0.16)
	else: _deny(_b_reroll)

func _on_xp() -> void:
	var before := run.level
	if run.buy_xp():
		if run.level == before: sfx.emit("coin")
	else: _deny(_b_xp)

func _deny(c: Control) -> void:
	sfx.emit("deny")
	if c.has_meta("shaking"): return
	c.set_meta("shaking", true)
	var x := c.position.x
	var tw := create_tween().set_ignore_time_scale()
	for d: float in [10.0, -8.0, 5.0, 0.0]: tw.tween_property(c, "position:x", x + d, 0.045)
	tw.tween_callback(func() -> void: c.remove_meta("shaking"))

func _on_drag(piece: Dictionary, active: bool) -> void:
	_drag = piece if active else {}
	if active: _drag_value = Db.sell_value(piece["id"], piece["star"])
	_sell.visible = active
	(_bot.get_node("In") as Control).visible = not active
	# While dragging, the pointer must keep reaching the board even above the sell zone.
	_hud.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if active else Control.MOUSE_BEHAVIOR_INHERITED
	_sell.queue_redraw()
	_update_sell_rect()

func _update_sell_rect() -> void:
	if board == null: return
	board.set("sell_rect", Rect2(0, _bot_y, W, BOT_H + _safe_bot) if run and run.phase == RunState.Phase.PREP else Rect2())

func _on_sell_dropped(key: int) -> void:
	if run.sell(key): sfx.emit("sell")

func _on_speed() -> void:
	set_speed(2.0 if _speed < 1.5 else 1.0)
	speed_toggled.emit(_speed)

func set_speed(s: float) -> void:
	_speed = s
	_b_speed.caption = "Speed x%d" % roundi(s)
	_b_speed.active = s > 1.5

# ---------------------------------------------------------------- phases

func _on_phase(p: int) -> void:
	_on_drag({}, false)
	_place_panels(_hud.visible)
	_update_sell_rect()
	if p == RunState.Phase.PREP:
		_sim = null
		_clear_bosses()
		close_modal()
		if _hud.visible: _maybe_act_intro()

## Called by main with the sim that BoardView is about to play.
func begin_battle(sim: BattleSim) -> void:
	_sim = sim
	close_modal()
	_build_astras()
	_clear_bosses()
	var y := TOP_H + _safe_top + 10
	for u: Dictionary in sim.units.values():
		if u["team"] == 1 and Db.def(u["id"]).get("boss", false):
			var b := UiDraw.make(_draw_boss.bind(u))
			UiKit.place(_boss, b, 90, y, W - 180, 76)
			_bosses.append(b)
			y += 82
	_boss.visible = not _bosses.is_empty()
	_size_bar()
	board.set("battle_top", y - 10.0); board.set("battle_bottom", _bar.size.y)      # the camera frames the fight between these

## The row of divine astras in battle.
func _build_astras() -> void:
	UiKit.clear(_astra_row)
	_astra_was.clear()
	var ids := _sim.astras
	var w := 258.0
	for i in ids.size():
		var id: String = ids[i]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for s: String in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
		b.name = id
		UiKit.place(_astra_row, b, W * 0.5 + (i - ids.size() * 0.5) * w, 0, w, ASTRA_H)
		b.draw.connect(_draw_astra.bind(b, id))
		b.pressed.connect(func() -> void: astra_invoked.emit(id))

func _tick_astras() -> void:
	for b: Button in _astra_row.get_children():
		var id: String = b.name
		var ready := _sim != null and _sim.can_invoke(id)
		if ready and not _astra_was.get(id, false):
			b.pivot_offset = Vector2(b.size.x * 0.5, 66)
			var tw := b.create_tween().set_ignore_time_scale()
			tw.tween_property(b, "scale", Vector2.ONE * 1.12, 0.1)
			tw.tween_property(b, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_astra_was[id] = ready
		b.queue_redraw()

func _draw_astra(b: Button, id: String) -> void:
	if _sim == null: return
	var a: Dictionary = Db.ASTRAS[id]; var col: Color = a["color"]
	var c := Vector2(b.size.x * 0.5, 68); var r := 58.0
	var used: bool = _sim.spent.has(id); var ready := _sim.can_invoke(id)
	if ready:
		var k := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
		for i in 3: b.draw_circle(c, r + 5 + i * 4 + k * 3, Color(col.lightened(0.2), 0.20 - i * 0.05), true, -1, true)
	draw_emblem(b, id, c, r)
	if ready: b.draw_arc(c, r + 3, 0, TAU, 64, UiKit.GOLD_HI, 5, true)
	else:
		b.draw_circle(c, r + 1, Color(0.07, 0.03, 0.09, 0.78 if used else 0.55), true, -1, true)
		if not used and not _sim.finished: b.draw_arc(c, r + 3, -PI / 2, -PI / 2 + TAU * _sim.astra_charge(), 64, col.lightened(0.3), 7, true)
	var ink := UiKit.GOLD_HI if ready else Color(UiKit.IVORY, 0.4 if used else 0.75)
	UiKit.text(b, UiKit.display, Rect2(4, 134, b.size.x - 8, 38), a["name"], UiKit.fit(a["name"], UiKit.display, 32, b.size.x - 12), ink)
	UiKit.text(b, UiKit.body, Rect2(4, 170, b.size.x - 8, 34), "Spent" if used else a["hint"], 26, Color(UiKit.IVORY, 0.45 if used else 0.85))

## The name of the astra across the field as it is invoked.
func announce(id: String) -> void:
	if _banner: _banner.queue_free()
	var a: Dictionary = Db.ASTRAS[id]; var col: Color = a["color"]
	var y := TOP_H + _safe_top + 20 + 82 * _bosses.size()
	_banner = UiKit.place(_hud, UiDraw.make(func(c: Control) -> void:
		var dark := Color(0.06, 0.02, 0.08, 0.72); var clear := Color(dark, 0)
		for half: Array in [[0.0, 0.5, clear, dark], [0.5, 1.0, dark, clear]]:
			var x0: float = half[0] * c.size.x; var x1: float = half[1] * c.size.x
			c.draw_polygon([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, c.size.y), Vector2(x0, c.size.y)], [half[2], half[3], half[3], half[2]])
		for ly: float in [3.0, c.size.y - 3.0]: c.draw_line(Vector2(190, ly), Vector2(c.size.x - 190, ly), UiKit.GOLD, 2, true)
		UiKit.text(c, UiKit.display, Rect2(0, 8, c.size.x, 92), a["deva"], 74, col.lightened(0.45))
		UiKit.text(c, UiKit.display, Rect2(0, 94, c.size.x, 48), a["name"], 38, UiKit.IVORY)), 0, y, W, 152)
	_banner.pivot_offset = _banner.size * 0.5
	_banner.scale = Vector2(1.25, 1.25)
	_banner.modulate.a = 0
	var b := _banner
	var tw := b.create_tween().set_ignore_time_scale()
	tw.tween_property(b, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(b, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.0)
	tw.tween_property(b, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func() -> void:
		if _banner == b: _banner = null
		b.queue_free())

func _clear_bosses() -> void:
	for b: Node in _bosses: b.queue_free()
	_bosses.clear()
	_boss.visible = false

func _draw_boss(c: Control, u: Dictionary) -> void:
	c.draw_style_box(UiKit.box(Color(0.10, 0.03, 0.07, 0.85), UiKit.GOLD, 2, 16, 0, 8), Rect2(Vector2.ZERO, c.size))
	var d: Dictionary = Db.ENEMIES[u["id"]]
	UiKit.text(c, UiKit.display, Rect2(24, 2, 420, 42), d["name"], 32, UiKit.IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.text(c, UiKit.display, Rect2(c.size.x - 324, 2, 300, 42), d["deva"], 30, UiKit.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	var r := Rect2(20, 46, c.size.x - 40, 18); var f := clampf(float(u["hp"]) / maxf(1.0, u["max_hp"]), 0, 1)
	c.draw_style_box(UiKit.box(Color(0, 0, 0, 0.6), Color(UiKit.GOLD_LO, 0.8), 1, 9), r)
	if f > 0: c.draw_style_box(UiKit.box(Color("d8402f"), Color("ff9a6a"), 1, 8), Rect2(r.position + Vector2(2, 2), Vector2(maxf(16, (r.size.x - 4) * f), 14)))

# ---------------------------------------------------------------- modals

func _open(kind: String, w: float, h: float, close: Callable, dim := 0.62, bottom := false) -> UiPanel:
	close_modal()
	_modal_kind = kind
	_modal_close = close
	_modal = Control.new()
	_modal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_modal)
	UiKit.full(_modal)
	root.move_child(_toasts, -1)
	var scrim := ColorRect.new()
	scrim.color = Color(0.05, 0.02, 0.07, dim)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal.add_child(scrim)
	UiKit.full(scrim)
	scrim.modulate.a = 0
	create_tween().set_ignore_time_scale().tween_property(scrim, "modulate:a", 1.0, 0.18)
	scrim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and not e.pressed and _modal_close.is_valid(): _modal_close.call())
	var p := UiPanel.make()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal.add_child(p)
	p.size = Vector2(w, h)
	p.position = Vector2((W - w) * 0.5, (root.size.y - h) * 0.5)
	if bottom:
		p.position.y = root.size.y - h - 24 - _safe_bot
		var y := p.position.y
		p.position.y = root.size.y
		create_tween().set_ignore_time_scale().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(p, "position:y", y, 0.26)
	else: UiKit.pop(p)
	return p

func close_modal() -> void:
	if _modal:
		_modal.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		var m := _modal
		_modal = null
		var tw := create_tween().set_ignore_time_scale()
		tw.tween_property(m, "modulate:a", 0.0, 0.14)
		tw.tween_callback(m.queue_free)
	_modal_kind = ""
	_modal_close = Callable()
	if is_inside_tree() and get_tree().paused: get_tree().paused = false

## Android back. Returns false when nothing handled it (the title is showing without a dialog).
func handle_back() -> bool:
	if story:
		story.skipped.emit()
		return true
	if _modal:
		if _modal_close.is_valid(): _modal_close.call()
		return true
	if _title and _title.visible: return false
	if _hud.visible: open_menu()
	return true

func open_menu() -> void:
	if run == null or _modal: return
	var p := _open("menu", 760, 984, close_modal)
	get_tree().paused = run.phase == RunState.Phase.BATTLE
	UiKit.place(p, UiKit.label("Paused" if get_tree().paused else "Menu", 60, UiKit.GOLD_HI, UiKit.display, HORIZONTAL_ALIGNMENT_CENTER), 40, 40, 680, 90)
	_btn(p, UiButton.make("Resume", "", true, 44), 90, 156, 580, 112, close_modal)
	_sound_button(p, 90, 288, 580, 112)
	_voice_button(p, 90, 420, 580, 112)
	var cu := UiButton.make("", "", false, 38)
	var upd := func() -> void: cu.caption = "Power close-ups %s" % ("on" if close_ups else "off")
	upd.call()
	_btn(p, cu, 90, 552, 580, 112, func() -> void:
		close_ups = not close_ups
		close_ups_toggled.emit(close_ups)
		upd.call())
	_btn(p, UiButton.make("How to play", "", false, 38), 90, 684, 580, 112, show_help)
	_btn(p, UiButton.make("Leave to title", "", false, 38), 90, 816, 580, 112, func() -> void:
		close_modal()
		title_pressed.emit())

func _sound_button(p: Control, x: float, y: float, w: float, h: float) -> void:
	var b := UiButton.make("", "sound", false, 38)
	var upd := func() -> void:
		b.icon_id = "muted" if muted else "sound"
		b.caption = "Sound off" if muted else "Sound on"
	upd.call()
	_btn(p, b, x, y, w, h, func() -> void:
		muted = not muted
		mute_toggled.emit(muted)
		upd.call())

func _voice_button(p: Control, x: float, y: float, w: float, h: float) -> void:
	var names := {"hi": "Voices: हिन्दी", "en": "Voices: English", "": "Voices off"}
	var b := UiButton.make(names[voice], "", false, 38)
	_btn(p, b, x, y, w, h, func() -> void:
		voice = Sfx.LANGS[(Sfx.LANGS.find(voice) + 1) % Sfx.LANGS.size()]
		b.caption = names[voice]
		voice_changed.emit(voice))

func _set_muted(v: bool) -> void: muted = v

func show_help() -> void:
	var p := _open("help", 960, 1424, close_modal)
	UiKit.place(p, UiKit.label("How to play", 60, UiKit.GOLD_HI, UiKit.display, HORIZONTAL_ALIGNMENT_CENTER), 40, 36, 880, 90)
	var rows := [["coin", "Tap a hero in the shop to recruit. Hold to read more."],
		["heroes", "Drag heroes from the bench onto your half of the field. Your level sets how many may fight."],
		["star", "Three copies of a hero join into one of a higher star."],
		["wheel", "Heroes who share a kin or a calling strengthen each other. Tap the chips above the field to see how."],
		["bow", "Battle runs by itself. Place sturdy warriors in front and archers behind."],
		["lotus", "After some rounds a blessing is offered. Choose one of three."],
		["blaze", "Other rounds grant a divine astra. Tap it in battle to invoke it, once in each battle."],
		["gem", "Treasures of the epics make one hero stronger, most of all their own bearer. Tap the gem to hand them out."],
		["flame", "Defeat costs life. Hold the flame through fifteen rounds, then march on without end."]]
	for i in rows.size():
		var y := 146.0 + i * 122
		UiKit.place(p, UiDraw.icon(rows[i][0], UiKit.GOLD), 56, y + 18, 72, 72)
		var l := UiKit.label(rows[i][1], 32)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_constant_override("line_spacing", -6)
		UiKit.place(p, l, 156, y, 748, 112)
	_btn(p, UiButton.make("Understood", "", true, 42), 280, 1268, 400, 112, close_modal)

func _rich(p: Control, bb: String, x: float, y: float, w: float, h: float, px := 30, center := false) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", px)
	r.add_theme_font_size_override("bold_font_size", px)
	r.add_theme_constant_override("line_separation", -4)
	r.text = "[center]%s[/center]" % bb if center else bb
	return UiKit.place(p, r, x, y, w, h)

func _show_trait(t: Dictionary) -> void:
	var tr: Dictionary = Db.TRAITS[t["id"]]; var col: Color = tr["color"]
	var tiers: Array = tr["tiers"]
	var members: Array = Db.UNITS.keys().filter(func(u: String) -> bool: return Db.UNITS[u]["origin"] == t["id"] or Db.UNITS[u]["cls"] == t["id"])
	var h := 330.0 + tiers.size() * 92 + (250 if members.size() > 4 else 224)
	var p := _open("trait", 960, h, close_modal)
	p.accent = col.lerp(UiKit.GOLD, 0.6)
	UiKit.place(p, UiDraw.make(func(c: Control) -> void:
		c.draw_circle(c.size * 0.5, 62, col.darkened(0.15), true, -1, true)
		c.draw_arc(c.size * 0.5, 62, 0, TAU, 48, UiKit.GOLD, 3, true)
		UiIcons.draw(c, UiIcons.TRAIT_ICON[t["id"]], c.size * 0.5, 40, UiKit.IVORY, col.darkened(0.45))), 56, 52, 130, 130)
	UiKit.place(p, UiKit.label(tr["name"], 54, UiKit.GOLD_HI, UiKit.display), 214, 46, 400, 76)
	UiKit.place(p, UiKit.label(tr["deva"], 40, UiKit.DIM, UiKit.display, HORIZONTAL_ALIGNMENT_RIGHT), 600, 50, 300, 70)
	UiKit.place(p, UiKit.label("%s, %d on the field" % ["Kin" if tr["kind"] == "origin" else "Calling", t["count"]], 30, UiKit.DIM), 214, 122, 680, 50)
	var ds := UiKit.label(tr["desc"], 32)
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiKit.place(p, ds, 56, 196, 848, 92)
	var y := 300.0
	for i in tiers.size():
		var on: bool = i == t["tier"]
		var row := UiDraw.make(func(c: Control) -> void:
			c.draw_style_box(UiKit.box(col.darkened(0.5) if on else Color(0, 0, 0, 0.3), UiKit.GOLD_HI if on else Color(UiKit.GOLD_LO, 0.5), 2, 16), Rect2(Vector2.ZERO, c.size))
			UiKit.text(c, UiKit.bold, Rect2(10, 0, 70, c.size.y), str(tiers[i][0]), 44, UiKit.GOLD_HI if on else UiKit.DIM)
			var s := UiKit.effect_text(tiers[i][1])
			UiKit.text(c, UiKit.body, Rect2(90, 0, c.size.x - 100, c.size.y), s.left(1).to_upper() + s.substr(1), UiKit.fit(s, UiKit.body, 32, c.size.x - 110), UiKit.IVORY if on else UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT))
		UiKit.place(p, row, 56, y, 848, 80)
		y += 92
	var n := members.size(); var s := minf(128, (848.0 - (n - 1) * 14) / n)
	var fielded := run.board_pieces().map(func(q: Dictionary) -> String: return q["id"])
	for i in n:
		var pt := UiPortrait.new()
		pt.ring = Db.TIER_COLORS[Db.UNITS[members[i]]["cost"]]
		pt.id = members[i]
		pt.modulate = Color.WHITE if fielded.has(members[i]) else Color(0.55, 0.5, 0.55)
		var x := 480 - (n * s + (n - 1) * 14) * 0.5 + i * (s + 14)
		UiKit.place(p, pt, x, y + 24, s, s)
		var nm: String = Db.UNITS[members[i]]["name"]
		var nl := UiKit.label(nm, 26, UiKit.IVORY if fielded.has(members[i]) else UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER)
		UiKit.place(p, nl, x - 30, y + 28 + s + (34 if n > 4 and i % 2 == 1 else 0), s + 60, 36)

func _show_blessing_detail(id: String) -> void:
	var b: Dictionary = Db.BLESSINGS[id]
	var p := _open("blessing_detail", 720, 640, close_modal)
	UiKit.place(p, UiDraw.make(func(c: Control) -> void: draw_emblem(c, id, c.size * 0.5, 112)), 240, 40, 240, 240)
	UiKit.place(p, UiKit.label("%s   %s" % [b["name"], b["deva"]], 48, UiKit.GOLD_HI, UiKit.display, HORIZONTAL_ALIGNMENT_CENTER), 30, 296, 660, 80)
	UiKit.place(p, UiKit.label(b["title"], 32, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER), 30, 374, 660, 48)
	var l := UiKit.label(b["desc"], 36, UiKit.IVORY, null, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiKit.place(p, l, 60, 440, 600, 150)

# ---------------------------------------------------------------- unit inspector

func inspect(piece: Dictionary) -> void:
	if not piece.has("id") or _modal_kind in ["result", "blessing", "astra", "item", "over"]: return
	var id: String = piece["id"]; var star: int = piece.get("star", 1)
	var d := Db.def(id); var hero := Db.is_hero(id)
	var own: bool = hero and not piece.get("shop", false) and run.phase == RunState.Phase.PREP and run.pieces.has(piece.get("key", -1))
	var p := _open("inspect", 1040, 800 if hero else 700, close_modal, 0.35, true)
	var ab: Dictionary = d["ability"]
	var pt := UiPortrait.new()
	pt.ring = Db.TIER_COLORS[d["cost"]] if hero else UiKit.RED
	pt.stars = star
	pt.id = id
	UiKit.place(p, pt, 44, 44, 250, 250)
	UiKit.place(p, UiKit.label(d["name"], UiKit.fit(d["name"], UiKit.display, 56, 420), UiKit.GOLD_HI, UiKit.display), 322, 36, 430, 76)
	UiKit.place(p, UiKit.label(d["deva"], 44, UiKit.DIM, UiKit.display), 322, 106, 430, 64)
	_btn(p, UiButton.make("Close", "", false, 32), 806, 52, 164, 92, close_modal)
	# traits, or allegiance for foes
	if hero:
		for i in 2:
			var tid: String = d["origin"] if i == 0 else d["cls"]; var tr: Dictionary = Db.TRAITS[tid]
			UiKit.place(p, UiDraw.make(func(c: Control) -> void:
				c.draw_circle(Vector2(30, 32), 28, (tr["color"] as Color).darkened(0.35), true, -1, true)
				c.draw_arc(Vector2(30, 32), 28, 0, TAU, 40, UiKit.GOLD, 2, true)
				UiIcons.draw(c, UiIcons.TRAIT_ICON[tid], Vector2(30, 32), 18, UiKit.IVORY, (tr["color"] as Color).darkened(0.5))
				UiKit.text(c, UiKit.body, Rect2(70, 0, 200, 64), tr["name"], 32, UiKit.IVORY, HORIZONTAL_ALIGNMENT_LEFT)), 322 + i * 250, 186, 250, 64)
	else:
		UiKit.place(p, UiKit.label("Lord of the asura host" if d.get("boss", false) else "Of the asura host", 32, UiKit.DIM), 322, 186, 600, 64)
	# stats
	var m: float = Db.STAR_MULT[star - 1]
	var hp := roundi(d["hp"] * m * (1.0 if hero else 1.0 + run.foe_vigour())); var hp_s := str(hp)
	if piece.has("max_hp"): hp_s = "%d/%d" % [maxi(0, roundi(piece["hp"])), roundi(piece["max_hp"])]
	var stats := [["Health", hp_s], ["Attack", str(roundi(d["atk"] * m))], ["Speed", "%.2f" % d["aspd"]], ["Range", str(d["range"])], ["Armor", str(d["armor"])], ["Ward", str(d["ward"])], ["Mana", str(d["mana"])]]
	var widths := [196.0, 130.0, 126.0, 120.0, 126.0, 120.0, 122.0]; var x := 44.0
	for i in stats.size():
		var st: Array = stats[i]
		UiKit.place(p, UiDraw.make(func(c: Control) -> void:
			_niche(c, 0.28)
			UiKit.text(c, UiKit.body, Rect2(0, 6, c.size.x, 36), st[0], 26, UiKit.DIM)
			UiKit.text(c, UiKit.bold, Rect2(4, 40, c.size.x - 8, 46), st[1], UiKit.fit(st[1], UiKit.bold, 36, c.size.x - 12), UiKit.IVORY)), x, 316, widths[i], 94)
		x += widths[i] + 2
	# ability
	UiKit.place(p, UiKit.label(ab["name"], 40, UiKit.GOLD_HI, UiKit.display), 48, 426, 940, 58)
	_rich(p, "%s\n%s" % [ab["desc"], ability_numbers(ab, star)], 48, 486, 944, 190, 31)
	if hero:
		if own:
			var v := Db.sell_value(id, star)
			var b := UiButton.make("Sell for %d" % v, "coin", false, 38)
			_btn(p, b, 48, 652, 460, 104, func() -> void:
				close_modal()
				if run.sell(piece["key"]): sfx.emit("sell"), "")
		var has: String = run.pieces[piece["key"]].get("item", "") if own else str(piece.get("item", ""))
		if own and not run.held_items().is_empty():
			var ib := UiButton.make(Db.ITEMS[has]["name"] if has != "" else "Give a treasure", UiIcons.ITEM_ICON.get(has, "gem"), false, 36)
			_btn(p, ib, 528, 652, 460, 104, func() -> void: show_items(piece["key"]))
			return
		var note := "Three alike rise a star" if star < Db.MAX_STAR else "Highest star"
		if not own and has != "": note = "Carries %s" % Db.ITEMS[has]["name"]
		if piece.get("shop", false): note = "Costs %d gold. Tap the card to recruit." % d["cost"]
		UiKit.place(p, UiKit.label(note, 30, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_RIGHT if own else HORIZONTAL_ALIGNMENT_CENTER), 520 if own else 44, 652, 456 if own else 952, 104)

static func ability_numbers(ab: Dictionary, star: int) -> String:
	var tri := func(a: Array) -> String:
		var o: Array[String] = []
		for i in a.size(): o.append("[color=#ffe2a0][b]%d[/b][/color]" % a[i] if i == star - 1 else "[color=#bfa98f]%d[/color]" % a[i])
		return " / ".join(o)
	var out: Array[String] = []
	if ab["power"][0] > 0: out.append("%s damage %s" % ["Astra" if ab["kind"] == "astra" else "Physical", tri.call(ab["power"])])
	if ab.has("heal"): out.append("Heals %s" % tri.call(ab["heal"]))
	if ab.has("shield"): out.append("Shield %s" % tri.call(ab["shield"]))
	if ab.has("burn"): out.append("Burns for %d over 3 s" % ab["burn"])
	if ab.has("stun"): out.append("Stuns %s s" % str(ab["stun"]))
	if ab.has("slow"): out.append("Slows for %s s" % str(ab["slow"]))
	if ab.get("drain", false): out.append("Empties its mana (a lord loses half)")
	match ab["shape"]:
		"volley": out.append("Strikes up to %d foes" % ab["count"])
		"line": out.append("Reaches %d cells" % ab["length"])
	return "[color=#f7ead0]" + ".  ".join(out) + ".[/color]"

# ---------------------------------------------------------------- result, blessing, over

func show_result() -> void:
	var r: Dictionary = run.last_result; var won: bool = r["won"]; var g: Dictionary = r["gold"]
	var rows := [["Tribute", g["base"]], ["Interest", g["interest"]], ["Streak of %d" % absi(run.streak) if absi(run.streak) > 1 else "Streak", g["streak"]]]
	if g["blessing"] > 0: rows.append(["Blessing", g["blessing"]])
	var last_stand: bool = not won and run.round_no == Db.MAX_ROUND and run.life > 0      # the final round may be fought again
	var note := "The asura host is broken." if won else "%s  -%d life" % ["Ravana still stands." if last_stand else "The heroes withdraw in light.", r["damage"]]
	_clear_bosses()
	var h := 676.0 + rows.size() * 66
	var p := _open("result", 860, h, Callable(), 0.5)
	if not won: p.accent = Color("b06a60")
	UiKit.place(p, UiDraw.icon("lotus" if won else "flame", UiKit.LOTUS, Color("a8446c")), 350, 34, 160, 130)
	UiKit.place(p, UiKit.label("Victory" if won else "Defeat", 88, UiKit.GOLD_HI if won else Color("f0a898"), UiKit.display, HORIZONTAL_ALIGNMENT_CENTER), 40, 160, 780, 116)
	UiKit.place(p, UiKit.label(note, 34, UiKit.DIM if won else UiKit.RED.lightened(0.2), null, HORIZONTAL_ALIGNMENT_CENTER), 40, 274, 780, 54)
	var y := 350.0
	for row: Array in rows:
		_gold_row(p, y, row[0], row[1], 34, UiKit.IVORY)
		y += 66
	UiKit.place(p, UiDraw.make(func(c: Control) -> void: c.draw_line(Vector2.ZERO, Vector2(c.size.x, 0), UiKit.GOLD_LO, 2)), 110, y + 6, 640, 4)
	_gold_row(p, y + 14, "Gold earned", g["total"], 42, UiKit.GOLD_HI)
	_btn(p, UiButton.make("Fight again" if last_stand else "Continue", "", true, 48), 180, h - 156, 500, 116, func() -> void: continue_pressed.emit())

func _gold_row(p: Control, y: float, name_: String, v: int, px: int, col: Color) -> void:
	UiKit.place(p, UiKit.label(name_, px, col), 120, y, 420, 62)
	UiKit.place(p, UiKit.label("+%d" % v, px + 4, col, UiKit.bold, HORIZONTAL_ALIGNMENT_RIGHT), 540, y, 140, 62)
	UiKit.place(p, UiDraw.icon("coin"), 694, y + 11, 42, 42)

## What an astra does in the given act, in numbers.
static func astra_numbers(id: String, act: int) -> String:
	var a: Dictionary = Db.ASTRAS[id]
	var out: Array[String] = []
	if a["power"][act - 1] > 0: out.append("%d damage" % a["power"][act - 1])
	if a.has("health"): out.append("+%d%% of health" % roundi(a["health"] * 100))
	if a.has("bane"):
		for e: String in a["bane"]: out.append("%s: %d damage" % [Db.ENEMIES[e]["name"], a["bane"][e][act - 1]])
	if a.has("burn"): out.append("Burn %d" % a["burn"])
	if a.has("stun"): out.append("Stun %s s" % ("%.1f" % a["stun"]).trim_suffix(".0"))
	if a.has("slow"): out.append("Slow %d s" % a["slow"])
	if a.has("mend"): out.append("Heal %d%%" % roundi(a["mend"] * 100))
	if a.has("guard"): out.append("Shield %d%%" % roundi(a["guard"] * 100))
	return ", ".join(out)

func _foe_note() -> String: return "For each astra you hold, the asuras gain %d%% health." % roundi(Db.ASTRA_FOE_HP * 100)

## The astras held, opened from the shop bar.
func show_astras() -> void:
	var n := run.astras.size()
	var row := 212.0
	var p := _open("astras", 980, 400 + n * row, close_modal)
	UiKit.place(p, UiKit.label("Divine Astras", 60, UiKit.GOLD_HI, UiKit.display, HORIZONTAL_ALIGNMENT_CENTER), 40, 30, 900, 84)
	UiKit.place(p, UiKit.label("Tap one in battle to invoke it. Each answers once in a battle.", 30, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER), 40, 110, 900, 44)
	for i in n:
		var id: String = run.astras[i]; var a: Dictionary = Db.ASTRAS[id]; var y := 178.0 + i * row
		UiKit.place(p, UiDraw.make(func(c: Control) -> void: draw_emblem(c, id, c.size * 0.5, 70)), 44, y + 8, 160, 160)
		UiKit.place(p, UiKit.label("%s   %s" % [a["name"], a["deva"]], 36, UiKit.GOLD_HI, UiKit.display), 226, y, 710, 52)
		var l := UiKit.label(a["desc"], 29)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_constant_override("line_spacing", -8)
		UiKit.place(p, l, 226, y + 50, 710, 96)
		UiKit.place(p, UiKit.label(astra_numbers(id, Db.act_number(run.round_no)), 28, (a["color"] as Color).lightened(0.35), UiKit.bold), 226, y + 146, 710, 40)
	UiKit.place(p, UiKit.label(_foe_note(), 28, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER), 40, 178 + n * row, 900, 44)
	_btn(p, UiButton.make("Close", "", true, 40), 300, 238 + n * row, 380, 112, close_modal)

func show_astra_choice(ids: Array) -> void:
	_show_choice("astra", ids, Db.ASTRAS, "Receive a Divine Astra", "Choose one. Tap it in battle to invoke it, once in each battle.", astra_chosen)

func show_item_choice(ids: Array) -> void:
	_show_choice("item", ids, Db.ITEMS, "Receive a Treasure", "Choose one. A single hero will carry it.", item_chosen)

## Every treasure of this run. With a hero's key, tapping one hands it to that hero; otherwise it asks who shall carry it.
func show_items(key := -1) -> void:
	var ids := run.held_items(); var n := ids.size(); var row := 196.0
	var p := _open("items", 980, 400 + n * row, close_modal)
	var who: String = Db.UNITS[run.pieces[key]["id"]]["name"] if run.pieces.has(key) else ""
	UiKit.place(p, UiKit.label("Treasures", 60, UiKit.GOLD_HI, UiKit.display, HORIZONTAL_ALIGNMENT_CENTER), 40, 30, 900, 84)
	UiKit.place(p, UiKit.label("Tap one to give it to %s." % who if who != "" else "Tap one to choose who carries it.", 30, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER), 40, 110, 900, 44)
	for i in n:
		var id: String = ids[i]; var it: Dictionary = Db.ITEMS[id]
		var by := run.carrier(id)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for s: String in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(s, UiKit.box(UiKit.INDIGO.lerp(it["color"], 0.12 if s != "pressed" else 0.3), UiKit.GOLD_LO, 2, 20))
		_place_btn(p, b, 34, 170 + i * row, 912, row - 14, func() -> void:
			if key < 0: show_carriers(id)
			else:
				run.give_item(id, key)
				sfx.emit("blessing")
				inspect(run.pieces[key]))
		UiKit.place(b, UiDraw.make(func(c: Control) -> void: draw_emblem(c, id, c.size * 0.5, 62)), 14, 20, 142, 142)
		UiKit.place(b, UiKit.label("%s   %s" % [it["name"], it["deva"]], 36, UiKit.GOLD_HI, UiKit.display), 174, 8, 600, 54)
		_item_lines(b, id, 174, 60, 590, by.get("id", ""))
		if not by.is_empty():
			var pt := UiPortrait.new()
			pt.ring = Db.TIER_COLORS[Db.UNITS[by["id"]]["cost"]]; pt.stars = by["star"]; pt.id = by["id"]
			UiKit.place(b, pt, 772, 26, 124, 124)
	_btn(p, UiButton.make("Close", "", true, 40), 300, 206 + n * row, 380, 112, close_modal)

func _place_btn(parent: Control, b: Button, x: float, y: float, w: float, h: float, fn: Callable) -> void:
	UiKit.place(parent, b, x, y, w, h)
	b.pressed.connect(func() -> void:
		sfx.emit("tap")
		fn.call())

## What the treasure does, and in whose hands it does more.
func _item_lines(p: Control, id: String, x: float, y: float, w: float, holder := "") -> void:
	var own: String = Db.ITEMS[id]["bearer"]
	var l := UiKit.label(_cap(UiKit.effect_text(Db.item_effect(id, holder))), 28, UiKit.IVORY)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -8)
	UiKit.place(p, l, x, y, w, 74)
	UiKit.place(p, UiKit.label(_bearer_note(id), 27, (Db.ITEMS[id]["color"] as Color).lightened(0.35) if own != holder or own == "" else UiKit.GOLD_HI, UiKit.bold), x, y + 74, w, 40)

static func _cap(s: String) -> String: return s.left(1).to_upper() + s.substr(1)

static func _bearer_note(id: String) -> String:
	var own: String = Db.ITEMS[id]["bearer"]
	return "The same for every hero" if own == "" else "x1.5 for %s" % Db.UNITS[own]["name"]

func show_carriers(id: String) -> void:
	if run.phase != RunState.Phase.PREP: return
	var team := run.pieces.values()
	team.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (a["slot"] < 0) != (b["slot"] < 0): return a["slot"] < 0
		if a["star"] != b["star"]: return a["star"] > b["star"]
		return a["key"] < b["key"])
	var rows := ceili(team.size() / 5.0); var it: Dictionary = Db.ITEMS[id]
	var p := _open("carriers", 980, 520 + rows * 206, close_modal)
	UiKit.place(p, UiDraw.make(func(c: Control) -> void: draw_emblem(c, id, c.size * 0.5, 78)), 40, 36, 176, 176)
	UiKit.place(p, UiKit.label("Who shall carry it?", 50, UiKit.GOLD_HI, UiKit.display), 240, 26, 700, 72)
	UiKit.place(p, UiKit.label("%s   %s" % [it["name"], it["deva"]], 36, (it["color"] as Color).lightened(0.35), UiKit.display), 240, 92, 700, 50)
	_item_lines(p, id, 240, 140, 700)
	for i in team.size():
		var u: Dictionary = team[i]; var mine: bool = u["id"] == it["bearer"]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for s: String in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(s, UiKit.box(Color(UiKit.GOLD, 0.30) if mine else Color.TRANSPARENT, UiKit.GOLD_HI if mine else Color.TRANSPARENT, 3, 20))
		_place_btn(p, b, 40 + (i % 5) * 182, 290 + (i / 5) * 206, 172, 196, func() -> void:
			run.give_item(id, u["key"])
			sfx.emit("blessing")
			close_modal()
			toast("%s carries %s" % [Db.UNITS[u["id"]]["name"], it["name"]]))
		UiDuel.row(b, [u], 10, 172, 136, 30)
		UiKit.place(b, UiKit.label(Db.UNITS[u["id"]]["name"] if u["slot"] < 0 else "Bench", 26, UiKit.IVORY if u["slot"] < 0 else UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER), 0, 150, 172, 40)
	_btn(p, UiButton.make("Keep it for later", "", false, 38), 270, 340 + rows * 206, 440, 112, func() -> void:
		run.stow_item(id)
		close_modal())

# ---------------------------------------------------------------- friend battle

func show_duel(note := "") -> void:
	UiDuel.build(self, _open("duel", UiDuel.W, UiDuel.H, close_modal, 0.75), note)

func show_duel_result(won: bool, mine: Dictionary, rival: Dictionary) -> void:
	_clear_bosses()
	var p := _open("result", 940, 980, Callable(), 0.6)
	if not won: p.accent = Color("b06a60")
	UiKit.place(p, UiKit.label("Victory" if won else "Defeat", 92, UiKit.GOLD_HI if won else Color("f0a898"), UiKit.display, HORIZONTAL_ALIGNMENT_CENTER), 40, 40, 860, 120)
	UiKit.place(p, UiKit.label("Your heroes hold the field." if won else "Your friend's heroes hold the field.", 36, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER), 40, 160, 860, 54)
	for t: Array in [["Your team", mine, 240.0], ["Your friend's team", rival, 460.0]]:
		UiKit.place(p, UiKit.label(t[0], 34, UiKit.GOLD_HI, UiKit.display, HORIZONTAL_ALIGNMENT_CENTER), 40, t[2], 860, 50)
		UiDuel.row(p, t[1]["pieces"], t[2] + 60, 940)
	_btn(p, UiButton.make("Send your team back", "", true, 42), 170, 690, 600, 112, func() -> void:
		OS.shell_open("https://wa.me/?text=" + UiDuel.message(mine["code"]).uri_encode()))
	_btn(p, UiButton.make("Return to title", "", false, 38), 170, 826, 600, 112, func() -> void: title_pressed.emit())

# ---------------------------------------------------------------- close-up of a special power

func show_power(id: String) -> void:
	if _power: _power.queue_free()
	var d := Db.def(id); var col: Color = d["color"]; var foe := not Db.is_hero(id)
	var pic := UiPortrait.texture(id)
	_power = UiKit.place(_hud, UiDraw.make(func(c: Control) -> void:
		var h := c.size.y; var w := c.size.x
		var a := Color(col.darkened(0.55), 0.94); var b := Color(UiKit.MAROON_LO, 0.94)
		c.draw_polygon([Vector2(0, 34), Vector2(w, 0), Vector2(w, h - 34), Vector2(0, h)], [a, b, b, a])
		for e: Array in [[34.0, 0.0], [h, h - 34.0]]: c.draw_line(Vector2(0, e[0]), Vector2(w, e[1]), UiKit.RED if foe else UiKit.GOLD_HI, 5, true)
		if pic: c.draw_texture_rect(pic, Rect2(44, 0, h - 14, h - 14), false)
		UiKit.text(c, UiKit.display, Rect2(300, 30, w - 330, 64), "%s   %s" % [d["deva"], d["name"]], 42, UiKit.IVORY, HORIZONTAL_ALIGNMENT_LEFT)
		var name_: String = d["ability"]["name"]
		UiKit.text(c, UiKit.display, Rect2(300, 88, w - 330, 96), name_, UiKit.fit(name_, UiKit.display, 72, w - 340), col.lightened(0.55), HORIZONTAL_ALIGNMENT_LEFT)),
		-W, root.size.y - _bar.size.y - 250, W, 224)
	_power.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var p := _power
	var tw := p.create_tween().set_ignore_time_scale().set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(p, "position:x", 0.0, 0.2).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.9)
	tw.tween_property(p, "position:x", W, 0.22).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if _power == p: _power = null
		p.queue_free())

# ---------------------------------------------------------------- story

func begin_story() -> UiStory:
	close_modal()
	_hud.visible = false
	story = UiStory.make(_safe_top, _safe_bot)
	root.add_child(story)
	return story

func end_story(show_hud := true) -> void:
	if story: story.queue_free()
	story = null
	_hud.visible = true
	if show_hud:
		_last_act = ""
		_maybe_act_intro()

func show_blessings(ids: Array) -> void:
	_show_choice("blessing", ids, Db.BLESSINGS, "Receive a Blessing", "Choose one. It stays with you to the end of the campaign.", blessing_chosen)

func _show_choice(kind: String, ids: Array, table: Dictionary, heading: String, note: String, chosen: Signal) -> void:
	var astra := kind == "astra"; var item := kind == "item"
	var p := _open(kind, 1056, 1226 if astra or item else 1084, Callable(), 0.7)
	UiKit.place(p, UiKit.label(heading, 62, UiKit.GOLD_HI, UiKit.display, HORIZONTAL_ALIGNMENT_CENTER), 40, 34, 976, 90)
	UiKit.place(p, UiKit.label(note, 30, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER), 40, 120, 976, 48)
	sfx.emit("blessing")
	var n := ids.size(); var w := 324.0; var h := 880.0 if astra or item else 790.0
	for i in n:
		var id: String = ids[i]; var b: Dictionary = table[id]; var col: Color = b["color"]
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		for s: String in ["normal", "hover", "pressed", "focus"]:
			card.add_theme_stylebox_override(s, UiKit.box(UiKit.INDIGO.lerp(col, 0.16 if s != "pressed" else 0.32), UiKit.GOLD, 3, 24, 0, 10))
		UiKit.place(p, card, 528 - (n * w + (n - 1) * 14) * 0.5 + i * (w + 14), 190, w, h)
		UiKit.place(card, UiDraw.make(func(c: Control) -> void:
			c.draw_style_box(UiKit.box(Color.TRANSPARENT, Color(UiKit.GOLD, 0.4), 1, 17), Rect2(10, 10, c.size.x - 20, c.size.y - 20))
			draw_emblem(c, id, Vector2(c.size.x * 0.5, 166), 122)
			c.draw_line(Vector2(60, 512), Vector2(c.size.x - 60, 512), Color(UiKit.GOLD, 0.5), 2)
			UiIcons.draw(c, "diamond", Vector2(c.size.x * 0.5, 512), 9, UiKit.GOLD)), 0, 0, w, h)
		UiKit.place(card, UiKit.label(b["name"], UiKit.fit(b["name"], UiKit.display, 46, w - 40), UiKit.GOLD_HI, UiKit.display, HORIZONTAL_ALIGNMENT_CENTER), 10, 300, w - 20, 64)
		UiKit.place(card, UiKit.label(b["deva"], 38, col.lightened(0.35), UiKit.display, HORIZONTAL_ALIGNMENT_CENTER), 10, 358, w - 20, 58)
		var tl := UiKit.label(b["title"], 28, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.add_theme_constant_override("line_spacing", -6)
		UiKit.place(card, tl, 14, 410, w - 28, 98)
		var dl := UiKit.label(b["desc"], 33, UiKit.IVORY, null, HORIZONTAL_ALIGNMENT_CENTER)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiKit.place(card, dl, 24, 530, w - 48, 230)
		if astra or item:
			dl.add_theme_font_size_override("font_size", 30)
			dl.add_theme_constant_override("line_spacing", -6)
			dl.position.y = 526; dl.size.y = 226
			var facts := astra_numbers(id, Db.act_number(run.round_no + 1)) if astra else "%s.\n%s" % [_cap(UiKit.effect_text(b["effect"])), _bearer_note(id)]
			if item: dl.size.y = 172
			var nl := UiKit.label(facts, 27, col.lightened(0.4), UiKit.bold, HORIZONTAL_ALIGNMENT_CENTER)
			nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nl.add_theme_constant_override("line_spacing", -8)
			UiKit.place(card, nl, 14, 758 if astra else 700, w - 28, 104 if astra else 166)
		card.pressed.connect(func() -> void:
			sfx.emit("tap")
			chosen.emit(id))
		card.modulate.a = 0
		var tw := create_tween().set_ignore_time_scale()
		tw.tween_interval(0.12 + 0.1 * i)
		tw.tween_property(card, "modulate:a", 1.0, 0.25)
	if astra or item: UiKit.place(p, UiKit.label(_foe_note() if astra else "For each treasure carried into battle, the asuras gain %d%% health." % roundi(Db.ITEM_FOE_HP * 100), 28, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER), 40, 1092, 976, 48)

func show_over(won: bool) -> void:
	var far := run.is_endless()          # the march is over: no defeat, a record
	var p := _open("over", 940, 1316 if won else 1180, Callable(), 0.75)
	sfx.emit("victory" if won else "lose")
	if not won: p.accent = Color("b06a60")
	UiKit.place(p, UiDraw.make(func(c: Control) -> void:
		var m := c.size * 0.5
		for i in 6: c.draw_circle(m, 130 - i * 14, Color(1.0, 0.7, 0.35, 0.06))
		UiIcons.draw(c, "sun" if won else "flame", m, 104, Color("ffd27a"), Color("b8662a"))), 330, 40, 280, 270)
	UiKit.place(p, UiKit.label("विजय" if won else "युद्धान्त", 60, UiKit.DIM, UiKit.display, HORIZONTAL_ALIGNMENT_CENTER), 40, 306, 860, 90)
	UiKit.place(p, UiKit.label("Dharma Prevails" if won else ("The March Ends" if far else "The Field Falls Silent"), 72, UiKit.GOLD_HI, UiKit.display, HORIZONTAL_ALIGNMENT_CENTER), 30, 390, 880, 104)
	var tx := UiKit.label("The shores of Lanka are free, and the heroes return home in song. More hosts gather." if won else "Ravana fell, and still they marched on. The bards will sing of round %d." % run.round_no if far else "The heroes withdraw in light. Gather them, and rise again.", 34, UiKit.IVORY, null, HORIZONTAL_ALIGNMENT_CENTER)
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.add_theme_constant_override("line_spacing", -8)
	UiKit.place(p, tx, 90, 490, 760, 124)
	UiKit.place(p, UiKit.label(("Round %d     Farthest won: %s     Level %d" % [run.round_no, str(Record.best()) if Record.best() > 0 else "none yet", run.level]) if far else "Round %d of %d     Level %d     Life %d" % [run.round_no, Db.MAX_ROUND, run.level, run.life], 34, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_CENTER), 40, 612, 860, 54)
	var team := run.board_pieces()
	var n := team.size(); var s := minf(124, (848.0 - maxi(0, n - 1) * 12) / maxi(1, n))
	for i in n:
		var pt := UiPortrait.new()
		pt.ring = Db.TIER_COLORS[Db.UNITS[team[i]["id"]]["cost"]]
		pt.stars = team[i]["star"]
		pt.id = team[i]["id"]
		UiKit.place(p, pt, 470 - (n * s + (n - 1) * 12) * 0.5 + i * (s + 12), 690, s, s)
	var y := 866.0
	if won:
		_btn(p, UiButton.make("March on without end", "", true, 46), 150, y, 640, 124, func() -> void: march_pressed.emit())
		y += 144
	_btn(p, UiButton.make("New Campaign", "", not won, 46 if not won else 38), 190, y, 560, 118, func() -> void: restart_pressed.emit())
	_btn(p, UiButton.make("Return to title", "", false, 38), 190, y + 138, 560, 112, func() -> void: title_pressed.emit())

func _maybe_act_intro() -> void:
	var act := Db.act_for_round(run.round_no)
	if act["name"] == _last_act: return
	_last_act = act["name"]
	var num := Db.scene_number(run.round_no); var line := "The endless march" if run.is_endless() else "Act %s" % UiKit.roman(num)
	var b := UiDraw.make(func(c: Control) -> void:
		var clear := Color(UiKit.MAROON_LO, 0.0); var solid := Color(UiKit.MAROON_LO, 0.94); var w := c.size.x; var h := c.size.y
		for seg: Array in [[0.0, 0.18, clear, solid], [0.18, 0.82, solid, solid], [0.82, 1.0, solid, clear]]:
			c.draw_polygon([Vector2(w * seg[0], 0), Vector2(w * seg[1], 0), Vector2(w * seg[1], h), Vector2(w * seg[0], h)], [seg[2], seg[3], seg[3], seg[2]])
		for y: float in [6.0, h - 6.0]:
			c.draw_line(Vector2(w * 0.12, y), Vector2(w * 0.88, y), UiKit.GOLD, 3, true)
			UiIcons.draw(c, "diamond", Vector2(w * 0.5, y), 12, UiKit.GOLD_HI)
		UiKit.text(c, UiKit.body, Rect2(0, 24, w, 50), line, 36, UiKit.DIM)
		UiKit.text(c, UiKit.display, Rect2(0, 70, w, 120), act["deva"], 92, UiKit.GOLD_HI)
		UiKit.text(c, UiKit.display, Rect2(0, 194, w, 70), act["name"], 50, UiKit.IVORY))
	_hud.add_child(b)
	b.size = Vector2(W, 290)
	b.position = Vector2(0, root.size.y * 0.30)
	b.modulate.a = 0
	if _intro: _intro.queue_free()
	_intro = b
	_intro_t = 0.0

func _run_intro(rd: float) -> void:
	_intro_t += minf(rd, 0.05)          # scenery loads in one long frame here: that frame must not swallow the banner
	_intro.modulate.a = clampf(_intro_t / 0.35, 0, 1) * clampf((2.6 - _intro_t) / 0.5, 0, 1)
	if _intro_t >= 2.6 or run.phase != RunState.Phase.PREP:
		_intro.queue_free()
		_intro = null

# ---------------------------------------------------------------- title

func show_title(has_save: bool) -> void:
	_build()
	close_modal()
	_hud.visible = false
	_last_act = ""
	if _title: _title.queue_free()
	_title = UiTitleArt.new()
	root.add_child(_title)
	root.move_child(_title, 1)
	UiKit.full(_title)
	var c := _pane(_title)
	var h := maxf(root.size.y, 1920.0)
	var y := h * 0.085 + _safe_top
	var dv := UiKit.label("धर्मक्षेत्र", 172, UiKit.GOLD_HI, UiKit.display, HORIZONTAL_ALIGNMENT_CENTER)
	dv.add_theme_color_override("font_shadow_color", Color(0.1, 0.02, 0.08, 0.7))
	dv.add_theme_constant_override("shadow_offset_y", 6)
	UiKit.place(c, dv, 0, y, W, 230)
	var en := UiKit.label("Dharmakshetra", 84, UiKit.IVORY, UiKit.display, HORIZONTAL_ALIGNMENT_CENTER)
	en.add_theme_color_override("font_shadow_color", Color(0.1, 0.02, 0.08, 0.7))
	en.add_theme_constant_override("shadow_offset_y", 4)
	UiKit.place(c, en, 0, y + 216, W, 110)
	UiKit.place(c, UiKit.label("Heroes of the epics against the asura hosts", 34, Color("f3cfa0"), null, HORIZONTAL_ALIGNMENT_CENTER), 0, y + 322, W, 54)
	if Record.best() > 0: UiKit.place(c, UiKit.label("Endless march: round %d" % Record.best(), 34, UiKit.GOLD_HI, UiKit.bold, HORIZONTAL_ALIGNMENT_CENTER), 0, y + 374, W, 52)
	var by := h * 0.645
	if has_save:
		_btn(c, UiButton.make("Continue", "", true, 54), 210, by, 660, 132, func() -> void: load_run_pressed.emit())
		_btn(c, UiButton.make("New Campaign", "", false, 44), 210, by + 152, 660, 116, _confirm_new)
	else:
		_btn(c, UiButton.make("New Campaign", "", true, 54), 210, by + 60, 660, 140, func() -> void: new_run_pressed.emit())
	_btn(c, UiButton.make("Friend battle", "heroes", false, 40), 210, by + 284, 660, 108, show_duel)
	_btn(c, UiButton.make("How to play", "", false, 36), 210, by + 408, 320, 100, show_help)
	_sound_button(c, 550, by + 408, 320, 100)
	_voice_button(c, 210, by + 524, 660, 96)
	if is_inside_tree():
		c.modulate.a = 0
		create_tween().set_ignore_time_scale().tween_property(c, "modulate:a", 1.0, 0.5)

func _confirm_new() -> void:
	var p := _open("confirm", 860, 560, close_modal)
	UiKit.place(p, UiKit.label("Begin anew?", 60, UiKit.GOLD_HI, UiKit.display, HORIZONTAL_ALIGNMENT_CENTER), 40, 50, 780, 90)
	var l := UiKit.label("Your current campaign will be replaced.", 36, UiKit.IVORY, null, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.place(p, l, 60, 160, 740, 100)
	_btn(p, UiButton.make("Begin", "", true, 44), 60, 350, 360, 124, func() -> void:
		close_modal()
		new_run_pressed.emit())
	_btn(p, UiButton.make("Keep playing", "", false, 38), 440, 350, 360, 124, close_modal)

func hide_title() -> void:
	close_modal()
	if _title:
		var t := _title
		_title = null
		t.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		var tw := create_tween().set_ignore_time_scale()
		tw.tween_property(t, "modulate:a", 0.0, 0.35)
		tw.tween_callback(t.queue_free)
	_hud.visible = true
	_last_act = ""
	_last_level = run.level
	_shown_gold = run.gold
	refresh()
	_place_panels(false)
	_update_sell_rect()
	_maybe_act_intro()

# ---------------------------------------------------------------- toasts

func toast(text: String) -> void:
	if not _hud or not _hud.visible: return
	while _toasts.get_child_count() >= 3:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var l := UiKit.label(text, 34, UiKit.IVORY, null, HORIZONTAL_ALIGNMENT_CENTER)
	var sb := UiKit.box(Color(0.13, 0.05, 0.12, 0.92), UiKit.GOLD, 2, 22, 14, 8)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	l.add_theme_stylebox_override("normal", sb)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.custom_minimum_size.x = 420
	_toasts.add_child(l)
	l.modulate.a = 0
	var tw := l.create_tween().set_ignore_time_scale()
	tw.tween_property(l, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.35)
	tw.tween_callback(l.queue_free)
