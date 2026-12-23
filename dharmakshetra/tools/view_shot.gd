extends SceneTree
## Scripted look at BoardView with the real RunState and BattleSim. Run from the project after an import:
##   xvfb-run -a godot --audio-driver Dummy --path . --resolution 540x960 -s tools/view_shot.gd -- OUTDIR [scene ...]
## Scenes: prep drag battle boss act2 act3 tall leak fx fx2 states cost (default: prep drag battle boss). Prints a line per screenshot.

var out := "."
var run: Node
var board: Node
var done := false

func _initialize() -> void:
	_main.call_deferred()

func _main() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var scenes := a.slice(1) if a.size() > 1 else PackedStringArray(["prep", "drag", "battle", "boss"])
	Engine.max_fps = 0
	board = load("res://scripts/view/board_view.gd").new()
	run = load("res://scripts/core/run_state.gd").new()
	run.save_path = "user://view_shot.json"
	root.add_child(run); root.add_child(board)
	board.battle_done.connect(func(sim: Object) -> void:
		done = true
		if run.phase == 1: run.finish_battle(sim))
	board.piece_tapped.connect(func(p: Dictionary) -> void: print("tapped ", p))
	board.sell_dropped.connect(func(k: int) -> void: print("sell ", k); run.sell(k))
	board.sfx.connect(func(n: String) -> void: sounds[n] = sounds.get(n, 0) + 1)
	for s in scenes:
		print("== ", s); await call("scene_" + s)
	print("sounds ", sounds)
	quit()

var sounds := {}

func frames(n: int) -> void:
	for i in n: await process_frame

func secs(t: float) -> void:
	var acc := 0.0
	while acc < t: await process_frame; acc += minf(root.get_process_delta_time(), 0.1)

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name, " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " tris=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " nodes=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))

## team: [[id, star, col, row]...]; bench: ids
func stage(round_no: int, team: Array, bench: Array = [], bless: Array = []) -> void:
	run.new_run(7)
	run.round_no = round_no; run.level = 8; run.blessings = bless
	run.pieces = {}
	var k := 1
	for t: Array in team:
		run.pieces[k] = {"key": k, "id": t[0], "star": t[1], "cell": Vector2i(t[2], t[3]), "slot": -1}; k += 1
	for i in bench.size():
		run.pieces[k] = {"key": k, "id": bench[i], "star": 1 + i % 2, "cell": Vector2i(-1, -1), "slot": i}; k += 1
	run._next_key = k
	board.bind(run)

const TEAM := [["bhima", 2, 2, 3], ["abhimanyu", 1, 3, 3], ["nakula", 2, 1, 3], ["arjuna", 2, 3, 0], ["drona", 1, 2, 1], ["jambavan", 1, 4, 2], ["nila", 1, 1, 1], ["eklavya", 3, 5, 0]]
const BENCH := ["karna", "bhishma", "agastya", "angada", "jatayu"]

func mouse(pos: Vector2, pressed: Variant = null) -> void:
	var e: InputEvent
	if pressed == null: e = InputEventMouseMotion.new(); e.button_mask = MOUSE_BUTTON_MASK_LEFT
	else: e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pressed
	# parse_input_event takes window pixels
	var p := root.get_final_transform() * pos
	e.position = p; e.global_position = p
	Input.parse_input_event(e); Input.flush_buffered_events()

func at(p: Vector3) -> Vector2: return board.camera.unproject_position(p)

func scene_prep() -> void:
	stage(6, TEAM, BENCH); await secs(1.0); await shot("prep")

func scene_drag() -> void:
	stage(3, TEAM.slice(0, 4), BENCH); await secs(0.8)
	mouse(at(Vector3(-2, 0.5, 5)), true); await frames(2)
	mouse(at(Vector3(-2, 0.5, 5)), false); await frames(2)                     # tap a bench piece
	mouse(at(Vector3(-0.5, 0.5, -0.5)), true); await frames(1); mouse(at(Vector3(-0.5, 0.5, -0.5)), false); await frames(2)   # tap a foe
	mouse(at(Vector3(-3, 0.4, 5)), true)
	for i in 10: mouse(at(Vector3(-3, 0.4, 5).lerp(Vector3(1.5, 0, 1.5), (i + 1) / 10.0))); await frames(1)
	await secs(0.4); await shot("drag_valid")
	mouse(at(Vector3(1.5, 0, 1.5)), false); await secs(0.4)
	print("moved to ", run.pieces[5])
	await shot("dropped")
	mouse(at(Vector3(-0.5, 0.4, 0.5)), true); mouse(at(Vector3(0.5, 0, -1.5))); await secs(0.3); await shot("drag_invalid")
	mouse(at(Vector3(0.5, 0, -1.5)), false); await secs(0.5); print("refused, still ", run.pieces[1])
	board.sell_rect = Rect2(0, 1400, 1080, 200)
	mouse(at(Vector3(-0.5, 0.4, 0.5)), true); mouse(Vector2(500, 1450)); await frames(3); mouse(Vector2(500, 1450), false); await secs(0.2)
	print("sold: ", not run.pieces.has(1))
	run.gold = 50; run.pieces[90] = {"key": 90, "id": "nakula", "star": 2, "cell": Vector2i(-1, -1), "slot": 5}
	run.pieces[91] = {"key": 91, "id": "nakula", "star": 1, "cell": Vector2i(-1, -1), "slot": 6}
	run.pieces[92] = {"key": 92, "id": "nakula", "star": 1, "cell": Vector2i(-1, -1), "slot": 0}
	run.roster_changed.emit(); await secs(0.4)
	run.shop[0] = "nakula"; run.buy(0); await secs(0.35); await shot("merge")

func fight(prefix: String, times: Array, limit := 45.0) -> void:
	done = false
	var sim: Object = run.start_battle()
	board.play_battle(sim)
	var t := 0.0
	var i := 0
	while not done and t < limit:
		await process_frame; t += minf(root.get_process_delta_time(), 0.1)
		if i < times.size() and sim.time >= times[i]: await shot("%s_%02d" % [prefix, i]); i += 1
	print("winner ", sim.winner, " at ", sim.time, " view time ", t, " done ", done)

func scene_battle() -> void:
	stage(9, TEAM, BENCH); await secs(0.6)
	await fight("battle", [0.1, 1.5, 2.6, 3.6, 4.6, 6.0]); await shot("battle_end")

func scene_boss() -> void:
	stage(15, [["bhishma", 2, 2, 3], ["karna", 2, 1, 0], ["agastya", 2, 3, 1], ["bhima", 2, 3, 3], ["ashwatthama", 2, 4, 0], ["angada", 2, 1, 3], ["jatayu", 2, 4, 3], ["drona", 2, 2, 1]])
	await secs(1.0); await shot("boss_prep"); board.speed = 1.0
	await fight("boss", [0.05, 1.5, 3.0, 5.0, 8.0], 25.0); await shot("boss_end")

func scene_act2() -> void: stage(8, TEAM, BENCH); await secs(1.5); await shot("act2")
func scene_act3() -> void: stage(12, TEAM, BENCH); await secs(1.5); await shot("act3")

func scene_tall() -> void:
	stage(5, TEAM, BENCH)
	for s: Vector2i in [Vector2i(540, 1200), Vector2i(540, 1260)]:
		DisplayServer.window_set_size(s); await secs(1.2); await shot("tall_%d" % s.y)
	DisplayServer.window_set_size(Vector2i(540, 960)); await secs(0.5)

## Every ability once, for looking at effects.
func scene_fx() -> void: await casts(["angada", "nila", "abhimanyu", "ashwatthama", "bhima", "drona"])
func scene_fx2() -> void: await casts(["arjuna", "karna", "bhishma", "agastya", "jambavan", "nakula"])
func scene_fx3() -> void: await casts(["shikhandi", "sugriva", "ghatotkacha"])

## Every divine astra: as it is invoked and just after it lands.
func scene_astra() -> void: await astras(["brahmastra", "pashupatastra", "narayanastra", "varunastra"])
func scene_astra2() -> void: await astras(["vayavyastra", "sammohanastra", "prajnastra", "garudastra"])

func astras(ids: Array) -> void:
	for id: String in ids:
		stage(9, TEAM, BENCH); run.astras = [id]; await secs(0.3)
		var sim: Object = run.start_battle()
		for u: Dictionary in sim.units.values(): u.hp = int(u.max_hp * 0.6) if u.team == 0 else u.hp
		board.play_battle(sim)
		while not sim.invoke(id) and not sim.finished: await process_frame
		await secs(0.55); await shot("astra_%s_0" % id)
		while not sim._falling.is_empty(): await process_frame
		await secs(0.12); await shot("astra_%s_1" % id)
		await secs(0.35); await shot("astra_%s_2" % id)
		board._stop_battle()

func casts(ids: Array) -> void:
	for id: String in ids:
		stage(8, [[id, 2, 2, 3], ["angada", 1, 3, 3], ["eklavya", 1, 1, 2]], [], ["surya", "vishnu"]); await secs(0.3)
		var sim: Object = run.start_battle()
		for u: Dictionary in sim.units.values():
			if u.id == id: u.mana = u.max_mana
			else: u.hp = int(u.hp * 0.8)
		board.play_battle(sim)
		var seen := [false]; var t := 0.0; var wait := -1.0
		while t < 8.0:
			await process_frame; t += minf(root.get_process_delta_time(), 0.1)
			for v in board._later: if board._by_uid.has(v[1].uid) and board._by_uid[v[1].uid].id == id: seen[0] = true; wait = float(v[0])
			if seen[0]:
				await secs(wait + (0.14 if id != "abhimanyu" else 0.5)); break
		await shot("fx_" + id)
		if board._spot_t >= 0.0:
			while board._spot_t >= 0.0: await process_frame
			await shot("fx_%s_after" % id)

func scene_leak() -> void:
	board.speed = 2.0; Engine.max_fps = 0
	for r in 6:
		stage([4, 8, 12, 9, 13, 15][r], TEAM, BENCH); await frames(3)
		await fight("leak", [], 14.0)
		run.phase = 2; run.last_result = {"won": true}; run.phase_changed.emit(2)
		run.round_no = 3; run.next_round(); await frames(5)
		print("after ", r, " nodes=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " orphans=", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), " objects=", Performance.get_monitor(Performance.OBJECT_COUNT), " res=", Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	board.speed = 1.0; Engine.max_fps = 0

func scene_cost() -> void:
	stage(9, TEAM, BENCH); await secs(1.0)
	await shot("cost_all")
	for v in board._all: v.visible = false
	await frames(3); await shot("cost_env")
	board._key.shadow_enabled = false; await frames(3); await shot("cost_env_noshadow")
	for v in board._all: v.visible = true
	await frames(3); await shot("cost_all_noshadow"); board._key.shadow_enabled = true

## Status looks, withdrawal in light, crumbling to ash and a revival, forced by hand.
func scene_states() -> void:
	stage(8, TEAM, []); await secs(0.6)
	var sim: Object = run.start_battle(); board.play_battle(sim); await secs(0.9)
	var i := 0
	for uid: int in board._by_uid:
		var foe: bool = sim.units[uid].team == 1
		if i in [0, 3, 8, 11]: board._on_event({"t": "status", "target": uid, "status": "stun", "dur": 3.0})
		elif i in [1, 9]: board._on_event({"t": "status", "target": uid, "status": "slow", "dur": 3.0})
		elif i in [2, 10]: board._on_event({"t": "status", "target": uid, "status": "burn", "dur": 3.0})
		elif i == 4: board._on_event({"t": "revive", "uid": uid})
		elif i in [5, 6, 12]: board._on_event({"t": "defeat", "uid": uid})
		i += 1
	await secs(0.3); await shot("states_0"); await secs(0.45); await shot("states_1"); await secs(0.3); await shot("states_2")
	board._stop_battle()
