extends SceneTree
## Screenshots of every screen, driven through the real RunState (and the real BoardView when it exists).
## xvfb-run -a godot --path . --audio-driver Dummy --resolution 540x960 -s tools/ui_shot.gd -- OUT_DIR [prefix] [only,these]
var dir := ""; var prefix := ""; var only: PackedStringArray = []
var hud: CanvasLayer; var run: Node; var board: Node

func _initialize() -> void: _go.call_deferred()

func shot(name_: String, secs := 0.7) -> void:
	if not only.is_empty() and not only.has(name_): return
	await create_timer(secs).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s%s.png" % [dir, prefix, name_])
	print("shot ", name_)

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	dir = a[0]; prefix = a[1] if a.size() > 1 else ""
	if a.size() > 2: only = a[2].split(",")
	run = load("res://scripts/core/run_state.gd").new(); run.save_path = "user://ui_shot.json"
	board = load("res://scripts/view/board_view.gd").new()
	hud = load("res://scripts/ui/hud.gd").new()
	for n: Node in [run, board, hud]: root.add_child(n)
	board.bind(run); hud.bind(run, board)
	board.visible = false
	hud.show_title(false); await shot("title_new")
	hud.show_title(true); await shot("title_save")
	hud.show_help(); await shot("help")
	board.visible = true
	run.new_run(5); hud.hide_title(); board.set_act(1); await shot("act_intro", 0.8)
	await shot("prep_first", 2.6)
	# a rich mid-campaign position
	run.round_no = 10; run.level = 7; run.xp = 21; run.gold = 37; run.life = 64; run.streak = 4
	run.blessings = ["vishnu", "saraswati", "hanuman"]
	run.astras = ["brahmastra", "varunastra", "sammohanastra", "prajnastra"]
	var k := 100
	for u: Array in [["arjuna", 2, 2, 0], ["nakula", 2, 1, 3], ["bhima", 2, 3, 3], ["abhimanyu", 1, 4, 3], ["drona", 1, 1, 1], ["ashwatthama", 2, 4, 0], ["jambavan", 1, 2, 2]]:
		run.pieces[k] = {"key": k, "id": u[0], "star": u[1], "cell": Vector2i(u[2], u[3]), "slot": -1}; k += 1
	var s := 0
	for u: String in ["karna", "karna", "nila", "abhimanyu"]:
		run.pieces[k] = {"key": k, "id": u, "star": 1, "cell": Vector2i(-1, -1), "slot": s}; k += 1; s += 1
	run.shop = ["karna", "abhimanyu", "ashwatthama", "", "bhishma"]
	run.roster_changed.emit(); run.shop_changed.emit(); run.phase_changed.emit(0); run.changed.emit(); board.set_act(10)
	await shot("prep_mid", 3.0)
	run.gold = 2; run.changed.emit(); await shot("prep_poor", 1.2)
	run.gold = 37; run.changed.emit()
	hud.toast("Only 7 heroes may take the field"); await shot("toast", 0.5)
	hud._on_drag(run.pieces[102], true); await shot("sell"); hud._on_drag(run.pieces[102], false)
	hud.inspect(run.pieces[102]); await shot("inspect_hero")
	hud.inspect({"id": "ravana", "star": 1, "hp": 8300.0, "max_hp": 11000.0}); await shot("inspect_foe")
	hud._show_trait(run.active_traits()[0]); await shot("trait")
	hud._show_trait(run.active_traits()[-1]); await shot("trait_low")
	hud._show_blessing_detail("saraswati"); await shot("blessing_detail")
	hud.show_astras(); await shot("astras")
	hud.close_modal(); hud.open_menu(); await shot("menu"); hud.close_modal()
	if only.is_empty() or Array(only).any(func(n: String) -> bool: return n.begins_with("battle") or n.begins_with("result")): await _battle()
	hud.show_blessings(["saraswati", "durga", "vishnu"]); await shot("blessing", 1.0)
	hud.show_blessings(["ganesha", "shiva", "kartikeya"]); await shot("blessing2", 1.0)
	hud.show_blessings(["lakshmi", "surya", "vayu"]); await shot("blessing3", 1.0)
	hud.show_astra_choice(["brahmastra", "pashupatastra", "narayanastra"]); await shot("astra", 1.0)
	hud.show_astra_choice(["varunastra", "vayavyastra", "sammohanastra"]); await shot("astra2", 1.0)
	hud.show_astra_choice(["prajnastra", "garudastra"]); await shot("astra3", 1.0)
	run.phase = 0; run.items = ["gandiva", "sanjivani"]; run.pieces[102]["item"] = "gada"; run.pieces[106]["item"] = "kavacha"; run.changed.emit()
	hud.show_item_choice(["kavacha", "gandiva", "gada"]); await shot("item", 1.0)
	hud.show_item_choice(["mani", "tunira", "khadga"]); await shot("item2", 1.0)
	hud.show_item_choice(["kamandalu", "keyura", "taladhvaja"]); await shot("item3", 1.0)
	hud.close_modal(); hud.show_carriers("gandiva"); await shot("carriers", 1.0)
	hud.show_items(); await shot("items", 1.0)
	hud.inspect(run.pieces[102]); await shot("inspect_item", 1.0)
	hud.close_modal(); board.set_act(10); await shot("prep_items", 1.5)
	hud.show_over(true); await shot("over_won")
	hud.show_over(false); await shot("over_lost")
	quit()

func _battle() -> void:
	var sim: RefCounted = run.start_battle()
	hud.begin_battle(sim); board.play_battle(sim); await shot("battle", 2.5)
	while sim.time < 5.4: await process_frame
	await shot("battle_ready", 0.1)
	if sim.invoke("varunastra"): hud.announce("varunastra")
	for i in 4: await process_frame
	await shot("battle_invoke", 0.35)
	while not sim.finished: sim.step(0.25)
	run.finish_battle(sim); hud.show_result(); await shot("result")
	run.last_result = {"won": not run.last_result.won, "damage": 17, "gold": {"base": 5, "interest": 3, "streak": 2, "blessing": 2, "total": 12}}
	hud.show_result(); await shot("result_other")
