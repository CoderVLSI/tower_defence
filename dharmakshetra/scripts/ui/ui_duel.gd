class_name UiDuel
extends RefCounted
## The friend battle sheet: your team and its code, your friend's code, and the march. Built into a panel of the Hud.

const FILE := "user://duel.cfg"
const W := 1000.0
const H := 1290.0

## Remembers the team of the farthest battle fought so far. Codes hold no round beyond the last of the campaign.
static func remember(run: RunState) -> void:
	var at := mini(run.round_no, Db.MAX_ROUND)
	var c := ConfigFile.new()
	c.load(FILE)
	var old := TeamCode.decode(str(c.get_value("duel", "mine", "")))
	if not old.is_empty() and old["round"] > at: return
	var code := TeamCode.encode(run.board_pieces(), run.blessings, at)
	if code == "": return
	c.set_value("duel", "mine", code)
	c.save(FILE)

static func recall(which: String) -> Dictionary:
	var c := ConfigFile.new()
	return TeamCode.decode(str(c.get_value("duel", which, ""))) if c.load(FILE) == OK else {}

static func keep_rival(code: String) -> void:
	var c := ConfigFile.new()
	c.load(FILE)
	c.set_value("duel", "rival", code)
	c.save(FILE)

static func message(code: String) -> String:
	return "My heroes challenge yours in Dharmakshetra! Copy this whole message, then open Friend battle and tap Paste.\n" + code

static func build(hud: Hud, p: UiPanel, note := "") -> void:
	var mine := recall("mine"); var rival := recall("rival")
	var mid := HORIZONTAL_ALIGNMENT_CENTER
	UiKit.place(p, UiKit.label("Friend battle", 62, UiKit.GOLD_HI, UiKit.display, mid), 40, 34, W - 80, 88)
	UiKit.place(p, UiKit.label("Your team marches against a friend's team.", 32, UiKit.DIM, null, mid), 40, 118, W - 80, 48)
	_team(p, 190, "Your team", mine, "Fight a battle in a campaign first. The team of your farthest round stands here.")
	if not mine.is_empty():
		hud._btn(p, UiButton.make("Send on WhatsApp", "", true, 38), 50, 510, 530, 108, func() -> void:
			OS.shell_open("https://wa.me/?text=" + message(mine["code"]).uri_encode()))
		var copy := UiButton.make("Copy code", "", false, 38)
		hud._btn(p, copy, 600, 510, 350, 108, func() -> void:
			DisplayServer.clipboard_set(message(mine["code"]))
			copy.caption = "Copied")
	_team(p, 660, "Your friend's team", rival, "Copy the message your friend sent you, then tap Paste.")
	hud._btn(p, UiButton.make("Paste friend's code", "", rival.is_empty(), 38), 50, 980, 900, 108, func() -> void:
		var got := TeamCode.decode(DisplayServer.clipboard_get())
		if not got.is_empty(): keep_rival(got["code"])
		hud.show_duel("" if not got.is_empty() else "No team code found. Copy the whole message and try again."))
	if note != "": UiKit.place(p, UiKit.label(note, 30, UiKit.RED.lightened(0.25), null, mid), 40, 1088, W - 80, 44)
	hud._btn(p, UiButton.make("Back", "", false, 38), 50, 1140, 300, 112, hud.close_modal)
	var go := UiButton.make("March to battle", "", true, 44)
	go.dim = mine.is_empty() or rival.is_empty()
	hud._btn(p, go, 370, 1140, 580, 112, func() -> void:
		if not go.dim: hud.duel_pressed.emit(mine, rival))

static func _team(p: Control, y: float, title: String, t: Dictionary, missing: String) -> void:
	UiKit.place(p, UiKit.label(title, 42, UiKit.GOLD_HI, UiKit.display), 50, y, 560, 60)
	if t.is_empty():
		var l := UiKit.label(missing, 34, UiKit.IVORY, null, HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiKit.place(p, l, 110, y + 80, W - 220, 160)
		return
	UiKit.place(p, UiKit.label("From round %d" % t["round"], 32, UiKit.DIM, null, HORIZONTAL_ALIGNMENT_RIGHT), 610, y, 340, 60)
	row(p, t["pieces"], y + 68, W)
	var ids: Array = t["blessings"]
	for i in ids.size():
		UiKit.place(p, UiDraw.make(func(c: Control) -> void: Hud.draw_emblem(c, ids[i], c.size * 0.5, 34)), W * 0.5 + (i - ids.size() * 0.5) * 84, y + 206, 84, 84)

## Portraits side by side, each with the item it carries.
static func row(p: Control, team: Array, y: float, w: float, most := 124.0, margin := 92.0) -> void:
	var n := team.size(); var s := minf(most, (w - margin - maxi(0, n - 1) * 10) / maxi(1, n))
	for i in n:
		var pt := UiPortrait.new()
		pt.ring = Db.TIER_COLORS[Db.UNITS[team[i]["id"]]["cost"]]
		pt.stars = team[i]["star"]
		pt.id = team[i]["id"]
		UiKit.place(p, pt, w * 0.5 - (n * s + (n - 1) * 10) * 0.5 + i * (s + 10), y, s, s)
		var it: String = team[i].get("item", "")
		if it != "": UiKit.place(pt, UiDraw.make(func(c: Control) -> void: Hud.draw_emblem(c, it, c.size * 0.5, c.size.x * 0.5)), s - 42, -8, 50, 50)
