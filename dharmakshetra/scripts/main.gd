extends Node
## Wires the run, the board, the interface and the sound together. `-- --autoplay [--endless] [--rounds=N] [--seed=N]` plays by itself.

const SETTINGS := "user://settings.cfg"

var run: RunState
var board: BoardView
var hud: Hud
var sfx: Sfx
var _auto := false
var _auto_rounds := 0
var _auto_seed := 7
var _endless := false
var _auto_log: Array[String] = []
var _started := false
var _sim: BattleSim                           # the battle being fought
var _duel: Array = []                         # [my team, my friend's team] while a friend battle is fought
var _story_on := false
var _story_next := false
var _fresh := true                            # false while a saved run is being opened: its scene was told already
var _act := 0                                 # last act announced

func _ready() -> void:
	get_tree().quit_on_go_back = false
	for a in OS.get_cmdline_user_args():
		if a == "--autoplay": _auto = true
		elif a == "--endless": _endless = true
		elif a.begins_with("--rounds="): _auto_rounds = a.get_slice("=", 1).to_int()
		elif a.begins_with("--seed="): _auto_seed = a.get_slice("=", 1).to_int()
	run = RunState.new(); run.name = "Run"
	if _auto: run.save_path = "user://autoplay.json"
	board = BoardView.new(); board.name = "Board"
	hud = Hud.new(); hud.name = "Hud"
	sfx = Sfx.new(); sfx.name = "Sfx"
	for n: Node in [sfx, run, board, hud]: add_child(n)
	board.bind(run)
	hud.bind(run, board)

	hud.sfx.connect(sfx.play)
	board.sfx.connect(sfx.play)
	hud.new_run_pressed.connect(_new_run)
	hud.restart_pressed.connect(_new_run)
	hud.march_pressed.connect(_march_on)
	hud.load_run_pressed.connect(_load_run)
	hud.start_pressed.connect(_start_battle)
	hud.continue_pressed.connect(func() -> void:
		hud.close_modal()
		run.next_round())
	hud.blessing_chosen.connect(func(id: String) -> void:
		hud.close_modal()
		run.choose_blessing(id))
	hud.astra_chosen.connect(func(id: String) -> void:
		hud.close_modal()
		run.choose_astra(id))
	hud.item_chosen.connect(func(id: String) -> void:
		hud.close_modal()
		run.choose_item(id)
		if not _auto: hud.show_carriers(id))
	hud.duel_pressed.connect(_start_duel)
	hud.close_ups_toggled.connect(func(on: bool) -> void:
		board.close_ups = on
		_save_settings())
	hud.astra_invoked.connect(_invoke)
	hud.speed_toggled.connect(func(s: float) -> void:
		board.speed = s
		_save_settings())
	hud.mute_toggled.connect(func(m: bool) -> void:
		sfx.muted = m
		_save_settings())
	hud.voice_changed.connect(func(l: String) -> void:
		sfx.language = l
		sfx.play("vo_pick_arjuna")              # a short sample of the chosen language
		_save_settings())
	hud.title_pressed.connect(_to_title)
	run.phase_changed.connect(_on_phase)
	run.run_over.connect(_on_over)
	board.battle_done.connect(_on_battle_done)

	_load_settings()
	if _auto:
		_autoplay()
		return
	board.visible = false
	hud.show_title(run.has_save())
	sfx.music("music_title")

# ---------------------------------------------------------------- flow

func _new_run() -> void:
	_started = true
	board.visible = true
	run.new_run(_auto_seed if _auto else 0)
	hud.hide_title()

func _march_on() -> void:
	hud.close_modal()
	if run.march_on(): _started = true

func _load_run() -> void:
	_fresh = false
	var ok := run.load_run()
	_fresh = true
	if not ok:
		hud.show_title(false)
		return
	_started = true
	board.visible = true
	hud.hide_title()

func _to_title() -> void:
	run.save_run()                              # does nothing outside PREP: the last round start is kept
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()

func _on_phase(p: int) -> void:
	if p != RunState.Phase.PREP: return
	board.set_act(run.round_no)
	var act := Db.scene_number(run.round_no)
	sfx.ambience("amb_act%d" % act)
	var turned := act != _act
	_act = act
	run.save_run()
	sfx.music("music_prep")
	if not turned: return
	if _fresh and not _auto and not run.is_endless(): _tell("act%d" % act)
	else: sfx.narrate(["act%d" % act], 0.5)

## Tells a story scene; returns when it has ended or was skipped.
func _tell(scene: String) -> void:
	_story_on = true
	await get_tree().process_frame                # the board and the interface finish turning to the new round
	var page := hud.begin_story()
	page.skipped.connect(func() -> void: _story_on = false)
	page.advanced.connect(func() -> void: _story_next = true)
	var shots: Array = Story.SCENES[scene]
	for i in shots.size():
		_story_next = false
		board.story_shot(shots[i])
		page.show_line(shots[i]["hi"], shots[i]["en"], sfx.language)
		sfx.hush()
		sfx.narrate(["story_%s_%d" % [scene, i + 1]], 0.3)
		var shown := 0.0; var quiet := 0.0
		while _story_on and not _story_next and (shown < 4.5 or quiet < 0.9):
			await get_tree().process_frame
			var dt := minf(get_process_delta_time(), 0.1)
			shown += dt
			quiet = 0.0 if sfx.is_speaking() else quiet + dt
		if not _story_on: break
	_story_on = false
	sfx.hush()
	board.end_story()
	hud.end_story(run.phase == RunState.Phase.PREP)

func _start_battle() -> void:
	var sim := run.start_battle()
	if sim == null:
		sfx.play("deny")
		return
	sfx.music("music_boss" if _boss_id() != "" else "music_battle")
	var boss := _boss_id()
	sfx.play("boss_roar" if boss != "" else "battle_start")
	if boss != "": sfx.narrate(["boss_" + boss, "pick_" + boss], 1.4)
	else: sfx.hush()
	if not _auto: UiDuel.remember(run)
	_sim = sim
	hud.begin_battle(sim)
	board.play_battle(sim)

func _start_duel(mine: Dictionary, rival: Dictionary) -> void:
	_duel = [mine, rival]
	board.visible = true
	var sim := run.start_duel(mine, rival)
	board.set_act(run.round_no)
	hud.hide_title()
	sfx.ambience("amb_act2")
	sfx.music("music_battle")
	sfx.play("battle_start")
	_sim = sim
	hud.begin_battle(sim)
	board.play_battle(sim)

func _invoke(id: String) -> void:
	if _sim == null: return
	if not _sim.invoke(id):
		sfx.play("deny")
		return
	hud.announce(id)
	sfx.play("vo_astra_" + id)

func _boss_id() -> String:
	for w: Array in Db.wave(run.round_no):
		if Db.ENEMIES[w[0]].get("boss", false): return w[0]
	return ""

func _on_battle_done(sim: BattleSim) -> void:
	if run.phase != RunState.Phase.BATTLE: return
	_sim = null
	if run.duel:
		run.end_duel()
		sfx.play("victory" if sim.winner == 0 else "lose")
		hud.show_duel_result(sim.winner == 0, _duel[0], _duel[1])
		return
	run.finish_battle(sim)
	if run.last_result["won"] and not _auto and Record.won(run.round_no): hud.toast("The farthest round yet: %d" % run.round_no)
	sfx.music("music_prep")
	sfx.play("victory" if run.last_result["won"] else "lose")
	hud.show_result()

func _on_over(won: bool) -> void:
	_started = false
	if _auto and won and _endless:
		run.march_on.call_deferred()
		return
	if _auto:
		_auto_finish("endless march ended" if run.is_endless() else "campaign won" if won else "campaign lost")
		return
	if won:
		sfx.music("music_title")
		await _tell("end")
	hud.show_over(won)
	sfx.narrate(["won" if won else "lost"], 1.0)

# ---------------------------------------------------------------- system

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if hud and not hud.handle_back(): get_tree().quit()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			if _started: run.save_run()
		NOTIFICATION_APPLICATION_RESUMED:
			if run.phase == RunState.Phase.BATTLE: hud.open_menu()

func _load_settings() -> void:
	var c := ConfigFile.new()
	if _auto or c.load(SETTINGS) != OK: return
	sfx.muted = bool(c.get_value("audio", "muted", false))
	hud.muted = sfx.muted
	sfx.language = str(c.get_value("audio", "voice", "hi"))
	hud.voice = sfx.language
	board.close_ups = bool(c.get_value("battle", "close_ups", true))
	hud.close_ups = board.close_ups
	var s := 2.0 if float(c.get_value("battle", "speed", 1.0)) > 1.5 else 1.0
	board.speed = s
	hud.set_speed(s)

func _save_settings() -> void:
	var c := ConfigFile.new()
	c.set_value("audio", "muted", sfx.muted)
	c.set_value("audio", "voice", sfx.language)
	c.set_value("battle", "speed", board.speed)
	c.set_value("battle", "close_ups", board.close_ups)
	c.save(SETTINGS)

# ---------------------------------------------------------------- autoplay

func _autoplay() -> void:
	Engine.time_scale = 6.0
	board.speed = 2.0
	hud.set_speed(2.0)
	_new_run()
	while is_inside_tree():
		await get_tree().process_frame
		match run.phase:
			RunState.Phase.PREP:
				var r := run.round_no
				if _auto_rounds > 0 and _auto_log.size() >= _auto_rounds:
					_auto_finish("stopped after %d rounds" % _auto_rounds)
					return
				_bot_prep()
				await get_tree().process_frame
				var team := run.board_pieces().map(func(p: Dictionary) -> String: return "%s%d" % [p["id"], p["star"]])
				_start_battle()
				if run.phase != RunState.Phase.BATTLE:
					_auto_finish("could not start round %d" % r)
					return
				while run.phase == RunState.Phase.BATTLE:
					for id: String in run.astras: if _sim and _sim.can_invoke(id): hud.astra_invoked.emit(id)
					await get_tree().process_frame
				_auto_log.append("round %d %s life=%d gold=%d level=%d %s" % [r, "won" if run.last_result["won"] else "lost", run.life, run.gold, run.level, " ".join(team)])
				print(_auto_log[-1])
			RunState.Phase.RESULT: hud.continue_pressed.emit()
			RunState.Phase.BLESSING: hud.blessing_chosen.emit(run.offered[0])
			RunState.Phase.ASTRA: hud.astra_chosen.emit(run.offered[0])
			RunState.Phase.ITEM: hud.item_chosen.emit(run.offered[0])
			RunState.Phase.OVER:
				if not _endless or run.is_endless(): return

func _bot_prep() -> void:
	for spin in 12:
		for i in run.shop.size():
			var id: String = run.shop[i]
			if id == "" or Db.UNITS[id]["cost"] > run.gold: continue
			var copies := run.pieces.values().filter(func(p: Dictionary) -> bool: return p["id"] == id).size()
			var full := run.pieces.size() - run.board_pieces().size() >= Db.BENCH_SLOTS
			if copies > 0 or (run.pieces.size() < run.team_size() + 3 and not full): run.buy(i)
		if run.gold >= Db.XP_COST and run.level < 2 + run.round_no / 2 and run.level < Db.MAX_LEVEL: run.buy_xp()
		elif run.gold >= 12: run.reroll()
		else: break
		# a crowded bench gives way: sell the weakest lone hero
		if run.pieces.size() - run.board_pieces().size() >= Db.BENCH_SLOTS:
			var worst := _ranked().back() as Dictionary
			run.sell(worst["key"])
	var best := _ranked().slice(0, run.team_size())
	for it: String in run.items.duplicate():
		for p: Dictionary in best:
			if p.get("item", "") == "" and run.give_item(it, p["key"]): break
	var keep := best.map(func(p: Dictionary) -> int: return p["key"])
	for p: Dictionary in run.board_pieces():
		if keep.has(p["key"]): continue
		var used := run.pieces.values().map(func(q: Dictionary) -> int: return q["slot"])
		for s in Db.BENCH_SLOTS:
			if not used.has(s):
				run.move_piece(p["key"], RunState.NO_CELL, s)
				break
	for p: Dictionary in best:
		if p["slot"] < 0: continue
		var rows := [3, 2, 1, 0] if Db.UNITS[p["id"]]["range"] == 1 else [0, 1, 2, 3]
		var taken := run.board_pieces().map(func(q: Dictionary) -> Vector2i: return q["cell"])
		var done := false
		for row: int in rows:
			for col: int in [2, 3, 1, 4, 0, 5]:
				if not taken.has(Vector2i(col, row)):
					run.move_piece(p["key"], Vector2i(col, row), -1)
					done = true
					break
			if done: break

func _ranked() -> Array:
	var all := run.pieces.values()
	var score := func(p: Dictionary) -> int: return p["star"] * 10 + Db.UNITS[p["id"]]["cost"] * 3
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return score.call(a) > score.call(b))
	return all

func _auto_finish(why: String) -> void:
	Engine.time_scale = 1.0
	print("AUTOPLAY %s: rounds=%d reached=%d life=%d gold=%d level=%d blessings=%s astras=%s items=%s heroes=%d" % [why, _auto_log.size(), run.round_no, run.life, run.gold, run.level, run.blessings, run.astras, run.held_items(), run.pieces.size()])
	if FileAccess.file_exists(run.save_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(run.save_path))
	get_tree().quit()
