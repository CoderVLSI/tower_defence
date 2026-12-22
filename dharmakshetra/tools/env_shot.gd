extends SceneTree
## Renders board.glb + actN.glb from the portrait game camera, straight from the GLBs (no import step).
## Run from the project root (args: PROJECT_DIR OUT.png ACT[1-3, 0 = board only] [units] [wide|fit]):
##   t=$(mktemp -d); printf 'config_version=5\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n' >$t/project.godot; cp tools/env_shot.gd $t/; timeout 50 xvfb-run -a godot --path $t --audio-driver Dummy -s env_shot.gd -- $PWD /abs/OUT.png 1 units; rm -rf $t
## `units` adds nakula.glb on some cells and the bench; `wide` is a high overview for layout checks (not the game view),
## `fit` a pulled-back camera that keeps all seven bench slots inside the width and above the shop panel.
const SIZE := Vector2i(540, 960)
## Recommended look per act (index 0: neutral, for the board alone).
const LOOK := [
	{"sun": Color(1.0, 0.94, 0.82), "sun_e": 1.0, "rot": Vector3(-50, -38, 0), "amb": Color(0.72, 0.74, 0.92), "amb_e": 0.48, "fog": Color(0.45, 0.43, 0.50)},
	{"sun": Color(1.0, 0.90, 0.68), "sun_e": 1.1, "rot": Vector3(-50, -38, 0), "amb": Color(0.62, 0.80, 0.78), "amb_e": 0.48, "fog": Color(0.55, 0.72, 0.62)},
	{"sun": Color(1.0, 0.84, 0.64), "sun_e": 1.1, "rot": Vector3(-42, -48, 0), "amb": Color(0.72, 0.68, 0.88), "amb_e": 0.48, "fog": Color(0.86, 0.60, 0.48)},
	{"sun": Color(1.0, 0.80, 0.58), "sun_e": 1.0, "rot": Vector3(-46, 40, 0), "amb": Color(0.50, 0.58, 0.92), "amb_e": 0.55, "fog": Color(0.36, 0.34, 0.58)},
]

func _initialize() -> void:
	_run.call_deferred()

func _load(path: String, report: bool) -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		printerr("cannot load ", path)
		return Node3D.new()
	var m: Node3D = doc.generate_scene(st)
	for n in m.find_children("*", "", true, false):
		if n is Light3D or n is Camera3D:
			n.get_parent().remove_child(n)
			n.free()
	if report:
		_report(path, m)
	return m

func _report(path: String, m: Node3D) -> void:
	var tris := 0
	var surfs := 0
	var zone_top := -INF
	var zone_part := ""
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		var xf := mi.transform
		var p := mi.get_parent()
		while p is Node3D and p != m:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		for s in mi.mesh.get_surface_count():
			surfs += 1
			tris += mi.mesh.surface_get_array_index_len(s) / 3
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var w := xf * v
				if absf(w.x) < 4.2 and w.z > -4.6 and w.z < 6.2 and w.y > zone_top:
					zone_top = w.y
					zone_part = mi.name
	print(path.get_file(), " tris=", tris, " surfaces=", surfs, " low_zone_max_y=%.3f (%s)" % [zone_top, zone_part])

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var act := int(a[2])
	var look: Dictionary = LOOK[act]
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = look.fog
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = look.amb
	e.ambient_light_energy = look.amb_e
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = look.fog
	e.fog_depth_begin = 19.0
	e.fog_depth_end = 46.0
	e.fog_density = 0.85
	var we := WorldEnvironment.new()
	we.environment = e
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = look.rot
	sun.light_color = look.sun
	sun.light_energy = look.sun_e
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.8
	sun.directional_shadow_max_distance = 40.0
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 50.0
	vp.add_child(cam)
	if a.has("wide"):
		cam.look_at_from_position(Vector3(0, 26, 24), Vector3(0, 0, -5))
	elif a.has("fit"):
		cam.look_at_from_position(Vector3(0, 13.4, 13.4), Vector3(0, 0, 1.9))
	else:
		cam.look_at_from_position(Vector3(0, 11.5, 11.0), Vector3(0, 0, 0.3))
	vp.add_child(_load(a[0] + "/assets/env/board.glb", true))
	if act > 0:
		vp.add_child(_load(a[0] + "/assets/env/act%d.glb" % act, true))
	if a.has("units"):
		# z > 0 cells face away from the camera (heroes), z < 0 face it
		for p: Vector3 in [Vector3(-1.5, 0, 0.5), Vector3(0.5, 0, 0.5), Vector3(1.5, 0, 2.5), Vector3(-0.5, 0, 3.5), Vector3(-0.5, 0, -0.5), Vector3(1.5, 0, -2.5), Vector3(-2.5, 0, -3.5), Vector3(-2, 0, 5), Vector3(0, 0, 5)]:
			var u := _load(a[0] + "/assets/models/nakula.glb", false)
			u.position = p
			if p.z > 0 and p.z < 4:
				u.rotation_degrees.y = 180.0
			vp.add_child(u)
			var ap: AnimationPlayer = u.find_child("AnimationPlayer", true, false)
			if ap:
				ap.play("idle")
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(a[1])
	print("wrote ", a[1])
	quit()
