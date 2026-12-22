extends SceneTree
## Renders assets/portraits/<id>.png (256x256, transparent, head and shoulders) for every model that exists.
## xvfb-run -a godot --path . --audio-driver Dummy -s tools/portraits.gd [-- id ...]
const SIZE := 512          # rendered at 2x, then scaled down

func _initialize() -> void: _run.call_deferred()

func _light(vp: Node, rot: Vector3, col: Color, energy: float) -> void:
	var l := DirectionalLight3D.new(); l.rotation_degrees = rot; l.light_color = col; l.light_energy = energy; vp.add_child(l)

func _run() -> void:
	var Data: GDScript = load("res://scripts/core/db.gd")
	var ids: Array = OS.get_cmdline_user_args()
	if ids.is_empty(): ids = Data.UNITS.keys() + Data.ENEMIES.keys()
	var out := ProjectSettings.globalize_path("res://assets/portraits")
	DirAccess.make_dir_recursive_absolute(out)
	var vp := SubViewport.new(); vp.size = Vector2i(SIZE, SIZE); vp.own_world_3d = true; vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.msaa_3d = Viewport.MSAA_4X; root.add_child(vp)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.80, 0.78, 1.0); e.ambient_light_energy = 0.50
	we.environment = e; vp.add_child(we)
	_light(vp, Vector3(-32, 32, 0), Color(1, 0.95, 0.86), 1.05)
	_light(vp, Vector3(-18, 205, 0), Color(1.0, 0.62, 0.25), 3.2)     # warm rim from behind
	_light(vp, Vector3(-10, 150, 0), Color(1.0, 0.72, 0.40), 2.2)
	var cam := Camera3D.new(); cam.fov = 24; vp.add_child(cam)
	for id: String in ids:
		var path := ProjectSettings.globalize_path("res://assets/models/%s.glb" % id)
		if not FileAccess.file_exists(path): print("skip ", id); continue
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		if doc.append_from_file(path, st) != OK: printerr("cannot load ", id); continue
		var m: Node3D = doc.generate_scene(st)
		for n in m.find_children("*", "", true, false):
			if n is Light3D or n is Camera3D: n.get_parent().remove_child(n); n.free()
		vp.add_child(m)
		var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		if ap and ap.has_animation("idle"): ap.play("idle"); ap.seek(0.0, true); ap.pause()
		m.rotation_degrees.y = -20
		# The head: joint position when the rig names one, else the top of the model.
		var top := 1.1
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false): top = maxf(top, mi.get_aabb().end.y)
		var head := Vector3(0, top * 0.80, 0)
		for sk: Skeleton3D in m.find_children("*", "Skeleton3D", true, false):
			for b in sk.get_bone_count():
				if sk.get_bone_name(b).to_lower() in ["head", "head_1"]:
					head = m.quaternion * (sk.get_bone_global_pose(b).origin)
		var boss: bool = Data.ENEMIES.has(id) and Data.ENEMIES[id].get("boss", false)
		var span := 0.98 if boss else 0.82
		var aim := Vector3(head.x, minf(top, head.y + 0.70) + 0.035 - span * 0.5, head.z)   # crown just inside the frame
		cam.look_at_from_position(aim + Vector3(0, 0.10, 1.0) * (span * 0.5 / tan(deg_to_rad(12))), aim)
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image(); img.convert(Image.FORMAT_RGBA8)
		img.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		img.save_png("%s/%s.png" % [out, id]); print("portrait ", id, " head=", head, " top=", top)
		m.free()
	quit()
