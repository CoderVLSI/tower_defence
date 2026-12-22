extends SceneTree
## Contact sheet straight from .glb files (no import step needed).
## Usage: tools/sheet.sh OUT.png a.glb [b.glb ...]
## Columns: idle front, idle 3/4 back, walk, attack@35%, attack@60%, cast@50%, victory, defeat end.
const CELL := Vector2i(240, 300)
const SHOTS := [["idle",0.0,0.0],["idle",0.2,150.0],["walk",0.25,-35.0],["attack",0.35,-35.0],["attack",0.6,-35.0],["cast",0.5,0.0],["victory",0.25,0.0],["defeat",0.99,-35.0]]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var files := a.slice(1)
	var sheet := Image.create(CELL.x * SHOTS.size(), CELL.y * files.size(), false, Image.FORMAT_RGB8)
	var vp := SubViewport.new(); vp.size = CELL; vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.42, 0.40, 0.50)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.85, 0.85, 1.0); e.ambient_light_energy = 0.55
	we.environment = e; vp.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, 28, 0); sun.light_color = Color(1, 0.94, 0.82); sun.light_energy = 1.0; vp.add_child(sun)
	var cam := Camera3D.new(); cam.fov = 28; vp.add_child(cam)
	for r in files.size():
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		if doc.append_from_file(files[r], st) != OK: printerr("cannot load ", files[r]); continue
		var m: Node3D = doc.generate_scene(st)
		for n in m.find_children("*", "", true, false):
			if n is Light3D or n is Camera3D: n.get_parent().remove_child(n); n.free()
		vp.add_child(m)
		var box := AABB(); var tris := 0; var surfs := 0
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			box = box.merge(mi.get_aabb())
			for s in mi.mesh.get_surface_count():
				surfs += 1; tris += mi.mesh.surface_get_array_index_len(s) / 3
		var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		var h: float = max(1.25, box.size.y)
		print(files[r].get_file(), " tris=", tris, " surfaces=", surfs, " rest_bbox=", box, " clips=", ap.get_animation_list() if ap else "NONE")
		cam.look_at_from_position(Vector3(0, h * 0.85, h * 3.0), Vector3(0, h * 0.45, 0))
		for c in SHOTS.size():
			var s: Array = SHOTS[c]
			m.rotation_degrees.y = s[2]
			if ap and ap.has_animation(s[0]):
				for sk in m.find_children("*", "Skeleton3D", true, false): sk.reset_bone_poses()  # as ModelLoader: unkeyed bones rest
				ap.play(s[0]); ap.seek(s[1] * ap.get_animation(s[0]).length, true); ap.pause()
			else: printerr("MISSING CLIP ", s[0])
			await process_frame; await process_frame; await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image(); img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(c * CELL.x, r * CELL.y))
		m.free()
	sheet.save_png(a[0]); print("wrote ", a[0]); quit()
