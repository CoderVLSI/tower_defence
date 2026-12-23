class_name BoardView
extends Node3D
## The 3D stage: camera, light, scenery, pieces, drag and drop, and playback of BattleSim events.

signal battle_done(sim: BattleSim)
signal piece_tapped(piece: Dictionary)
signal piece_drag(piece: Dictionary, active: bool)
signal sell_dropped(key: int)
signal power(id: String)          # the camera closes in on a hero or lord using their special power
signal sfx(name: String)      # battle_start, victory and lose are left to main.gd, which plays them itself

const GRID_SHADER := preload("res://scripts/view/shaders/grid.gdshader")
const UI_TOP := 240.0
const UI_BOTTOM := 560.0
const FOV := 36.0                  # a long lens: the far rows stay nearly as big as the near ones
const FOLLOW_MIN := 0.70            # in battle the camera may come this much closer than the view of the whole field
const BENCH_Z := 5.0
const DRAG_START := 18.0            # px of travel before a press becomes a drag
const INTRO := 0.75
const INTRO_BOSS := 1.35
const OUTRO := 1.5
const SPOT_HOLD := 1.15             # close-up of a special power (seconds)
const SPOT_OUT := 0.35              # then time gathers speed again
const SPOT_PACE := 0.30             # speed of the battle meanwhile
const SPOT_FROM := [Vector2(35, 14), Vector2(-35, 14), Vector2(60, 16), Vector2(-60, 16), Vector2(35, 28), Vector2(-35, 28), Vector2(85, 20), Vector2(-85, 20), Vector2(20, 42), Vector2(-20, 42), Vector2(60, 42), Vector2(-60, 42)]
const SPOT_REST := 4.0              # quiet between two close-ups
const NO_CELL := Vector2i(-1, -1)

## Per act: scenery, sky for metal reflections (top, horizon, ground), fog, key light, fill light, ambient. Light and fog follow tools/env_shot.gd.
const LOOKS := [
	{"path": "res://assets/env/act1.glb", "sky": [Color("6fa7c9"), Color("ffe9c0"), Color("31452a")], "fog": Color(0.55, 0.72, 0.62),
		"key": Color(1.0, 0.90, 0.68), "key_e": 1.1, "key_rot": Vector3(-50, -38, 0), "fill": Color("9fd0e8"), "fill_e": 0.12, "amb": Color(0.62, 0.80, 0.78), "amb_e": 0.48, "floor": Color("48602f")},
	{"path": "res://assets/env/act2.glb", "sky": [Color("8a7a9f"), Color("ffd0a0"), Color("5a3b26")], "fog": Color(0.86, 0.60, 0.48),
		"key": Color(1.0, 0.84, 0.64), "key_e": 1.1, "key_rot": Vector3(-42, -48, 0), "fill": Color("a89fe0"), "fill_e": 0.12, "amb": Color(0.72, 0.68, 0.88), "amb_e": 0.48, "floor": Color("9a6f42")},
	{"path": "res://assets/env/act3.glb", "sky": [Color("2b2a63"), Color("ffa878"), Color("143a4a")], "fog": Color(0.36, 0.34, 0.58),
		"key": Color(1.0, 0.80, 0.58), "key_e": 1.0, "key_rot": Vector3(-46, 40, 0), "fill": Color("6a90ff"), "fill_e": 0.15, "amb": Color(0.50, 0.58, 0.92), "amb_e": 0.55, "floor": Color("1f5566")},
]

var speed := 1.0
var sell_rect := Rect2()
var ui_blocker := Callable()
var close_ups := true

var camera: Camera3D
var vfx: BoardVfx

var _run: RunState
var _act := -1
var _act_root: Node3D
var _board: Node3D
var _env: Environment
var _sky: ProceduralSkyMaterial
var _key: DirectionalLight3D
var _fill: DirectionalLight3D
var _fade: ColorRect
var _fade_a := 0.0
var _act_wait := -1
var _grid: MeshInstance3D
var _grid_mat: ShaderMaterial
var _slot_mark: MeshInstance3D
var _slot_mat: ShaderMaterial
var _grid_a := 0.0
var _flicker: Array = []             # [material, colour, energy, phase] of fires and glints

var _cam_pos := Vector3.ZERO
var _cam_basis := Basis.IDENTITY
var _cam_size := Vector2.ZERO
var _view := Vector3.ZERO           # where the camera is now, on its way to _view_to
var _view_to := Vector3.ZERO
var _field_dist := 0.0              # distance at which the whole field fits in battle
var _follow_beat := 0.0
var _spot: UnitView                 # whose power is being shown
var _spot_t := -1.0
var _spot_at := Vector2(35, 14)
var _spot_wait := 0.0
var _spot_seen := {}                # uids shown in this battle
var _spot_from := Transform3D.IDENTITY
var _cast: Array[UnitView] = []     # actors of the story scene on stage
var _scene: Array = []              # its camera path; empty while no story is told
var _scene_t := 0.0
var _benched: Array = []            # views hidden while a battle runs
var battle_top := UI_TOP            # screen kept free for the interface during a battle, set by the UI
var battle_bottom := 160.0
var _shake := 0.0
var _dusk := 0.0                     # 1 = the field darkens while a divine astra falls
var _dusk_to := 0.0
var _push := 0.0
var _push_to := 0.0
var _time := 0.0

var _views: Dictionary = {}          # piece key -> UnitView
var _foes: Array[UnitView] = []
var _all: Array[UnitView] = []       # everything that ticks
var _by_uid: Dictionary = {}         # sim uid -> UnitView
var _merge_fx: Array = []
var _shown_round := -1

var _sim: BattleSim
var _wait := 0.0
var _outro := -1.0
var _later: Array = []               # [seconds left, cast event]
var _burn_beat := 0.0

var _press: UnitView
var _press_pos := Vector2.ZERO
var _drag: UnitView
var _drag_piece: Dictionary = {}
var _warm_queue: Array = []

static func cell_to_world(cell: Vector2i) -> Vector3:
	return Vector3(cell.x - 2.5, 0.0, 3.5 - cell.y)

static func slot_to_world(slot: int) -> Vector3:
	return Vector3(slot - 3.0, 0.0, BENCH_Z)

static func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x + 2.5), roundi(3.5 - p.z))

# ------------------------------------------------------------------ stage

func _ready() -> void:
	camera = Camera3D.new(); camera.fov = FOV; camera.keep_aspect = Camera3D.KEEP_HEIGHT; camera.near = 0.3; camera.far = 90.0; add_child(camera); camera.make_current()
	_env = Environment.new()
	_sky = ProceduralSkyMaterial.new(); _sky.sun_angle_max = 1.0; _sky.sky_energy_multiplier = 1.0
	var sky := Sky.new(); sky.sky_material = _sky; sky.radiance_size = Sky.RADIANCE_SIZE_64; sky.process_mode = Sky.PROCESS_MODE_QUALITY
	_env.background_mode = Environment.BG_COLOR; _env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.fog_enabled = true; _env.fog_mode = Environment.FOG_MODE_DEPTH; _env.fog_depth_curve = 1.0; _env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new(); we.environment = _env; add_child(we)
	_key = DirectionalLight3D.new(); _key.shadow_enabled = true
	_key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_key.directional_shadow_fade_start = 1.0; _key.shadow_bias = 0.05; _key.shadow_normal_bias = 1.2; _key.shadow_blur = 1.2; _key.shadow_opacity = 0.82
	add_child(_key)
	_fill = DirectionalLight3D.new(); _fill.shadow_enabled = false; _fill.rotation_degrees = Vector3(-24, 150, 0); _fill.light_specular = 0.3; add_child(_fill)
	_build_board(); _build_grid()
	vfx = BoardVfx.new(); add_child(vfx); vfx.setup(camera)
	var layer := CanvasLayer.new(); layer.layer = 0; add_child(layer)
	_fade = ColorRect.new(); _fade.color = Color(0.05, 0.03, 0.06, 0.0); _fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; _fade.visible = false
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT); layer.add_child(_fade)
	set_act(1)
	_fit_camera()
	for id: String in Db.UNITS: _warm_queue.append(id)
	for id: String in Db.ENEMIES: _warm_queue.append(id)

func _build_board() -> void:
	_board = UnitModels.scenery("res://assets/env/board.glb")
	if _board:
		add_child(_board)
		for n in _board.find_children("*", "MeshInstance3D", true, false): (n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF     # flat: it only receives
		return
	_board = Node3D.new(); add_child(_board)
	var mats: Array[StandardMaterial3D] = []
	for c: String in ["b99a6c", "a3845a", "8d7a72", "7c6a66", "6a4a34"]:
		var m := StandardMaterial3D.new(); m.albedo_color = Color(c); m.roughness = 0.9; mats.append(m)
	var tile := BoxMesh.new(); tile.size = Vector3(0.97, 0.3, 0.97)
	for x in Db.BOARD_COLS:
		for y in Db.BOARD_ROWS:
			var t := MeshInstance3D.new(); t.mesh = tile; t.position = cell_to_world(Vector2i(x, y)) - Vector3(0, 0.15, 0)
			t.material_override = mats[(x + y) % 2 + (0 if y < Db.PLAYER_ROWS else 2)]; _board.add_child(t)
	for b: Array in [[Vector3(6.4, 0.3, 8.4), Vector3(0, -0.17, 0)], [Vector3(7.4, 0.3, 1.1), Vector3(0, -0.15, BENCH_Z)]]:
		var bm := BoxMesh.new(); bm.size = b[0]
		var mi := MeshInstance3D.new(); mi.mesh = bm; mi.position = b[1]; mi.material_override = mats[4]; _board.add_child(mi)

func _build_grid() -> void:
	_grid_mat = ShaderMaterial.new(); _grid_mat.shader = GRID_SHADER; _grid_mat.render_priority = 1
	var pm := PlaneMesh.new(); pm.size = Vector2(6, 4)
	_grid = MeshInstance3D.new(); _grid.mesh = pm; _grid.material_override = _grid_mat; _grid.position = Vector3(0, 0.02, 2.0)
	_grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _grid.visible = false; add_child(_grid)
	_slot_mat = ShaderMaterial.new(); _slot_mat.shader = GRID_SHADER; _slot_mat.render_priority = 1
	_slot_mat.set_shader_parameter("cells", Vector2(7, 1))
	var sm := PlaneMesh.new(); sm.size = Vector2(7, 1)
	_slot_mark = MeshInstance3D.new(); _slot_mark.mesh = sm; _slot_mark.material_override = _slot_mat; _slot_mark.position = Vector3(0, 0.02, BENCH_Z)
	_slot_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _slot_mark.visible = false; add_child(_slot_mark)

func set_act(round_no: int) -> void:
	var a := Db.scene_number(round_no) - 1
	if a == _act: return
	var first := _act < 0
	_act = a
	if first: _apply_act()
	else: _fade_a = 1.0; _act_wait = 2; _fade.visible = true; _fade.color.a = 1.0     # drop the curtain, swap behind it, lift

func _apply_act() -> void:
	var l: Dictionary = LOOKS[_act]
	if _act_root: _act_root.queue_free(); _act_root = null
	_act_root = UnitModels.scenery(l["path"])
	_flicker.clear()
	if _act_root:
		for n in _act_root.find_children("*", "MeshInstance3D", true, false):
			if UnitModels.is_flame(n.name):
				var fm := (n as MeshInstance3D).get_active_material(0) as BaseMaterial3D
				if fm: fm.emission_enabled = true; _flicker.append([fm, fm.albedo_color, fm.emission_energy_multiplier, _flicker.size() * 2.1])
	if _act_root == null:
		_act_root = Node3D.new()
		var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); g.mesh = pm; g.position.y = -0.32
		var m := StandardMaterial3D.new(); m.albedo_color = l["floor"]; m.roughness = 1.0; g.material_override = m; _act_root.add_child(g)
	add_child(_act_root)
	_sky.sky_top_color = l["sky"][0]; _sky.sky_horizon_color = l["sky"][1]
	_sky.ground_horizon_color = (l["sky"][1] as Color).lerp(l["sky"][2], 0.5); _sky.ground_bottom_color = l["sky"][2]
	_env.fog_light_color = l["fog"]; _env.fog_density = 0.85; _env.background_color = l["fog"]
	_env.ambient_light_color = l["amb"]; _env.ambient_light_energy = l["amb_e"]
	_key.light_color = l["key"]; _key.light_energy = l["key_e"]; _key.rotation_degrees = l["key_rot"]
	_fill.light_color = l["fill"]; _fill.light_energy = l["fill_e"]
	_set_fog()

func _set_fog() -> void:
	var back := maxf(_cam_pos.distance_to(Vector3(0, 0, 1.9)) - 17.7, 0.0)       # 17.7: the distance the scenery was lit for
	_env.fog_depth_begin = 19.0 + back; _env.fog_depth_end = 46.0 + back
	_key.directional_shadow_max_distance = 27.0 + back

## Smallest view that holds the board, the bench and the heads of the back row inside the area the UI leaves free.
func _fit_camera() -> void:
	_cam_size = get_viewport().get_visible_rect().size
	var pts: Array[Vector3] = [Vector3(-3.15, 0, 4.0), Vector3(3.15, 0, 4.0), Vector3(-3.5, 0, 5.52), Vector3(3.5, 0, 5.52),
		Vector3(-3.15, 0, -4.1), Vector3(3.15, 0, -4.1), Vector3(-3.4, 1.2, 5.0), Vector3(3.4, 1.2, 5.0), Vector3(-2.9, 2.4, -3.5), Vector3(2.9, 2.4, -3.5)]
	for pitch in range(44, 66, 1):
		var b := Basis(Vector3.RIGHT, deg_to_rad(-pitch))
		var fit := _frame(b, pts, UI_TOP, UI_BOTTOM)
		if pitch > 44 and fit[1] > fit[2]: break          # steeper views would only shrink the board
		_cam_basis = b; _cam_pos = fit[0]
	_view = _cam_pos; _view_to = _cam_pos
	camera.transform = Transform3D(_cam_basis, _cam_pos)
	if _act >= 0: _set_fog()

## Camera position that holds the points between the two bars, at least min_dist away.
## Returns [position, distance needed by the height, distance needed by the width].
func _frame(b: Basis, pts: Array[Vector3], top_px: float, bottom_px: float, min_dist := 0.0, max_dist := INF) -> Array:
	var half := _cam_size * 0.5
	var px := half.y / tan(deg_to_rad(FOV * 0.5))                        # pixels per unit slope
	var top := (half.y - top_px - 6.0) / px; var bottom := (bottom_px + 2.0 - half.y) / px
	var side := (half.x - 8.0) / px
	var f := -b.z; var u := b.y
	var a_t := -INF; var b_b := INF; var a_r := -INF; var b_l := INF
	for p in pts:
		var d := p.dot(f); var y := p.dot(u)
		a_t = maxf(a_t, y - top * d); b_b = minf(b_b, y - bottom * d)
		a_r = maxf(a_r, p.x - side * d); b_l = minf(b_l, p.x + side * d)
	var dv := (a_t - b_b) / (top - bottom); var dh := (a_r - b_l) / (2.0 * side)
	var dist := clampf(maxf(dv, dh), min_dist, max_dist)
	return [Vector3((a_r + b_l) * 0.5, 0, 0) + u * ((a_t - top * dist + b_b - bottom * dist) * 0.5) - f * dist, dv, dh]

## The bench is out of the fight and the shop is away: show the field alone, as large as it goes.
func _frame_field() -> void:
	var pts: Array[Vector3] = [Vector3(-3.05, 0, 4.0), Vector3(3.05, 0, 4.0), Vector3(-3.05, 0, -4.0), Vector3(3.05, 0, -4.0), Vector3(-2.9, 2.0, -3.5), Vector3(2.9, 2.0, -3.5)]
	var fit := _frame(_cam_basis, pts, battle_top, battle_bottom)
	_view_to = fit[0]; _field_dist = maxf(fit[1], fit[2])

## Closes in on whoever is still fighting.
func _follow() -> void:
	var pts: Array[Vector3] = []
	for uid: int in _by_uid:
		var v: UnitView = _by_uid[uid]
		if v.dead or v.falling: continue
		var h := v.height * maxf(v.base_scale, 1.0) + 0.45
		for x: float in [-0.75, 0.75]:
			pts.append(v.position + Vector3(x, 0, 0.6)); pts.append(v.position + Vector3(x, h, 0))
	if not pts.is_empty(): _view_to = _frame(_cam_basis, pts, battle_top, battle_bottom, _field_dist * FOLLOW_MIN, _field_dist)[0]

func _tick_dusk(dt: float) -> void:
	if _dusk == _dusk_to or _act < 0: return
	_dusk = move_toward(_dusk, _dusk_to, dt * (4.0 if _dusk_to > _dusk else 1.6))
	var l: Dictionary = LOOKS[_act]
	_key.light_energy = l["key_e"] * (1.0 - 0.72 * _dusk)
	_env.ambient_light_energy = l["amb_e"] * (1.0 - 0.45 * _dusk)
	_env.background_color = (l["fog"] as Color).darkened(0.5 * _dusk)
	_env.fog_light_color = _env.background_color

func shake(amount: float) -> void:
	_shake = minf(maxf(_shake, amount), 1.0)

func _tick_camera(dt: float) -> void:
	if get_viewport().get_visible_rect().size != _cam_size: _fit_camera()
	if _sim == null: _view_to = _cam_pos
	elif _wait <= 0.0:
		_follow_beat -= dt
		if _follow_beat <= 0.0: _follow_beat = 0.2; _follow()
	_view = _view.lerp(_view_to, 1.0 - exp(-dt * (1.3 if _sim and _wait <= 0.0 else 4.0)))
	_push = lerpf(_push, _push_to, 1.0 - exp(-dt * 3.0))
	_shake = maxf(_shake - dt * 2.2, 0.0)
	var s := _shake * _shake * 0.16
	var off := _cam_basis.x * (sin(_time * 47.0) * s) + _cam_basis.y * (sin(_time * 39.0 + 1.3) * s)
	camera.transform = Transform3D(_cam_basis, _view - _cam_basis.z * _push + off)
	if not _scene.is_empty():
		_scene_t += dt
		var k := smoothstep(0.0, 1.0, minf(_scene_t / 7.0, 1.0))
		camera.position = (_scene[0] as Vector3).lerp(_scene[2], k)
		camera.look_at((_scene[1] as Vector3).lerp(_scene[3], k))
	elif _spot_t >= 0.0: _tick_spot(dt)

## How far time is slowed for the close-up, 0..1.
func _spot_amount() -> float:
	if _spot_t < 0.0: return 0.0
	return 1.0 - smoothstep(SPOT_HOLD, SPOT_HOLD + SPOT_OUT, _spot_t)

## The picture cuts to the caster's face and creeps closer, then cuts back to the field.
func _tick_spot(dt: float) -> void:
	_spot_t += dt
	var lost := _sim == null or _dusk_to > 0.0 or not is_instance_valid(_spot) or _spot.falling
	if lost or _spot_t > SPOT_HOLD + SPOT_OUT:
		_spot_t = -1.0; _spot = null; _spot_wait = SPOT_REST
		camera.cull_mask |= UnitView.INFO_LAYER
		return
	if _spot_t > SPOT_HOLD:
		camera.cull_mask |= UnitView.INFO_LAYER
		return
	camera.cull_mask &= ~UnitView.INFO_LAYER
	camera.transform = _spot_pose(_spot, _spot_at, 1.0 - 0.14 * _spot_t / SPOT_HOLD)

## Three quarters from the front; `at` is the turn away from the front and the steepness, in degrees. A little below the middle of
## the picture, above the banner.
func _spot_pose(v: UnitView, at: Vector2, k: float) -> Transform3D:
	var tall := v.height
	var b := Basis(Vector3.UP, v.yaw + deg_to_rad(at.x)) * Basis(Vector3.RIGHT, deg_to_rad(-at.y))
	return Transform3D(b, v.position + Vector3(0, tall * 0.50, 0) + b.z * (tall * 2.5 + 1.0) * k)

## The first of the places in SPOT_FROM, best liked first, from which nobody stands in the way; else the one with the most room.
func _clear_spot(v: UnitView) -> Vector2:
	var best: Vector2 = SPOT_FROM[0]; var most := -INF
	var face := v.position + Vector3(0, v.height * 0.6, 0)
	for at: Vector2 in SPOT_FROM:
		var eye := _spot_pose(v, at, 0.93).origin; var room := 9.0
		for o: UnitView in _by_uid.values():
			if o == v or o.dead: continue
			var head := o.position + Vector3(0, o.height, 0)            # a standing figure against the line of sight
			var p := Geometry3D.get_closest_points_between_segments(o.position, head, face, eye)
			room = minf(room, p[0].distance_to(p[1]) - o.height * 0.3)
		if room > 0.12: return at
		if room > most: most = room; best = at
	return best

func _try_spot(v: UnitView) -> void:
	if not close_ups or _spot_t >= 0.0 or _spot_wait > 0.0 or _spot_seen.has(v.uid): return
	if not (v.boss or int(v.def.get("cost", 0)) >= 3 or v.star >= 3 and not v.foe): return
	if _dusk_to > 0.0: return                      # a divine astra is falling: the whole field must be seen
	_spot_seen[v.uid] = true
	_spot = v; _spot_t = 0.0; _spot_at = _clear_spot(v)
	power.emit(v.id)

# ------------------------------------------------------------------ story

## Puts the actors of one story shot on the empty stage. See Story for the format.
func story_shot(s: Dictionary) -> void:
	_clear_cast()
	for v in _all: v.visible = false
	for a: Array in s["cast"]:
		var v := UnitView.new(); add_child(v)
		v.setup(a[0], 1, not Db.is_hero(a[0]))
		v.place(Vector3(a[1], 0, a[2]))
		v.yaw = deg_to_rad(a[3])
		v.as_actor(a[4])
		_cast.append(v)
	# the horizon is in view here: a haze instead of the dark ground half of the sky
	_env.background_mode = Environment.BG_SKY
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_sky.ground_bottom_color = _sky.sky_horizon_color.lerp(_env.fog_light_color, 0.6)
	var cam: Array = s["cam"]
	_scene = [_fit_shot(cam[0], cam[1]) + (cam[0] - cam[1]).normalized() * 0.5, cam[1], _fit_shot(cam[2], cam[3]), cam[3]]; _scene_t = 0.0

## Steps back from the wished place until every actor, down to the knees, stands in the open part of the picture.
func _fit_shot(from: Vector3, look: Vector3) -> Vector3:
	var back := (from - look).normalized()
	var size := get_viewport().get_visible_rect().size
	for i in 60:
		camera.position = from; camera.look_at(look)
		var fits := true
		for v in _cast:
			for y: float in [v.height * 0.25, v.height * 1.05]:
				for x: float in [-0.42, 0.42]:
					var p := camera.unproject_position(v.position + camera.basis.x * x * v.height * 0.6 + Vector3(0, y, 0))
					if p.x < 0.0 or p.x > size.x or p.y < 190.0 or p.y > size.y - 480.0: fits = false
		if fits: break
		from += back * 0.2
	return from

func end_story() -> void:
	_clear_cast()
	var c: Array = LOOKS[_act]["sky"]
	_env.background_mode = Environment.BG_COLOR
	_sky.ground_horizon_color = (c[1] as Color).lerp(c[2], 0.5); _sky.ground_bottom_color = c[2]
	_scene = []
	for v in _all: v.visible = true
	_view = _cam_pos; _view_to = _cam_pos

func _clear_cast() -> void:
	for v in _cast: v.queue_free()
	_cast.clear()

# ------------------------------------------------------------------ roster

func bind(run: RunState) -> void:
	if _run and is_instance_valid(_run):
		_run.roster_changed.disconnect(_sync_roster); _run.phase_changed.disconnect(_on_phase); _run.merged.disconnect(_on_merged)
	_clear_pieces()
	_run = run
	if _run == null: return
	_run.roster_changed.connect(_sync_roster); _run.phase_changed.connect(_on_phase); _run.merged.connect(_on_merged)
	_on_phase(_run.phase)

func _clear_pieces() -> void:
	_stop_battle(); _cancel_press()
	for v in _all: v.queue_free()
	_all.clear(); _views.clear(); _foes.clear(); _merge_fx.clear()
	_shown_round = -1
	if vfx: vfx.clear()

func _on_phase(phase: int) -> void:
	if phase == RunState.Phase.PREP: _enter_prep()
	else: _cancel_press()

func _enter_prep() -> void:
	_stop_battle()
	set_act(_run.round_no)
	_push_to = 0.0
	# drop everything that is not one of our pieces, then put our pieces back where they belong
	for v in _all.duplicate():
		if v.foe or not _views.has(v.key) or _views[v.key] != v: _free_view(v)
	for k in _views:
		var v: UnitView = _views[k]
		v.uid = -1; v.restore(); v.show_bars(false)
	_sync_roster(true)
	_show_wave()

func _show_wave() -> void:
	for v in _foes: _free_view(v)
	_foes.clear()
	_shown_round = _run.round_no
	for w: Array in Db.wave(_run.round_no):
		var v := _make_view(w[0], w[1], true)
		v.place(cell_to_world(Vector2i(w[2], w[3])))
		v.spawn(0.7 if v.boss else 0.35)
		if v.boss:
			vfx.ground(BoardVfx.SHOCK, v.position, 2.4, 0.9, v.color.lightened(0.3), 1.2, 0.35)
			shake(0.6)
		_foes.append(v)

func _make_view(id: String, star: int, foe: bool) -> UnitView:
	var v := UnitView.new(); add_child(v)
	v.setup(id, star, foe)
	_all.append(v)
	return v

func _free_view(v: UnitView) -> void:
	_all.erase(v)
	if _press == v: _press = null
	if _drag == v: _end_drag()
	v.queue_free()

func _piece_home(p: Dictionary) -> Vector3:
	return cell_to_world(p["cell"]) if int(p["slot"]) < 0 else slot_to_world(p["slot"])

func _sync_roster(snap := false) -> void:
	if _run == null or _sim != null: return
	if _run.phase != RunState.Phase.PREP: return
	for k: int in _views.keys():
		if not _run.pieces.has(k):
			var gone: UnitView = _views[k]
			vfx.burst("motes", gone.center(), BoardVfx.GOLD, 0.25)
			_views.erase(k); _free_view(gone)
	for k: int in _run.pieces:
		var p: Dictionary = _run.pieces[k]
		var v: UnitView = _views.get(k)
		var at := _piece_home(p)
		if v and (v.id != p["id"] or v.star != p["star"]):
			at = v.position if not snap else at
			_views.erase(k); _free_view(v); v = null
		if v == null:
			v = _make_view(p["id"], p["star"], false)
			v.key = k; _views[k] = v; v.place(at)
			v.spawn(0.35)
			if not snap: vfx.burst("dust", at + Vector3(0, 0.1, 0), Color(0.95, 0.85, 0.65, 0.5), 0.25)
		at = _piece_home(p)
		v.yaw = 0.0 if int(p["slot"]) >= 0 else PI          # the bench looks at the player
		if v == _drag: continue
		if snap: v.place(at)
		elif not v.position.is_equal_approx(at): v.slide(at)

func _on_merged(piece: Dictionary) -> void:
	_merge_fx.append(piece["key"])

func _play_merge(key: int) -> void:
	var v: UnitView = _views.get(key)
	if v == null: return
	var at := v.home(); var c: Color = BoardVfx.GOLD
	v.spawn(0.55); v.play("cast"); v.hit_flash(0.9)
	vfx.spawn(BoardVfx.PILLAR, at, 0.5, 1.1, c, 1.1)
	vfx.ground(BoardVfx.SHOCK, at, 1.3, 0.7, c, 1.3)
	vfx.spawn(BoardVfx.STAR, at + Vector3(0, 0.7, 0), 1.1, 0.5, c, 1.2)
	vfx.burst("motes", at + Vector3(0, 0.3, 0), c, 0.4)
	vfx.burst("spark", at + Vector3(0, 0.8, 0), Color("fff0b0"), 0.2)
	sfx.emit("merge")

# ------------------------------------------------------------------ battle

func play_battle(sim: BattleSim) -> void:
	if sim == null: return
	_cancel_press()
	_stop_battle()
	_sim = sim; _outro = -1.0
	var boss := false
	var spare := _foes.duplicate()
	for uid: int in sim.units:
		var u: Dictionary = sim.units[uid]
		var v: UnitView = null
		if int(u["team"]) == 0:
			v = _views.get(int(u["key"]))
			if v and (v.id != u["id"] or v.star != u["star"]): v = null
		else:
			for f: UnitView in spare:
				if f.id == u["id"] and f.star == int(u["star"]) and f.home().is_equal_approx(cell_to_world(u["cell"])): v = f; break
			if v: spare.erase(v)
		if v == null: v = _bring_in(u)
		_adopt(uid, u, v)
		boss = boss or (v.boss and v.foe)
		if v.boss: v.play("cast", 1.1); v.cast_glow(true, v.color)
	for f: UnitView in spare: _foes.erase(f); _free_view(f)
	_wait = INTRO_BOSS if boss else INTRO
	_push_to = 0.0; _frame_field(); _show_bench(false)
	vfx.ground(BoardVfx.SHOCK, Vector3.ZERO, 4.2, 0.9, BoardVfx.GOLD, 0.8)
	if boss: shake(0.8)

func _bring_in(u: Dictionary) -> UnitView:
	var v := _make_view(u["id"], u["star"], int(u["team"]) == 1)
	v.place(cell_to_world(u["cell"])); v.spawn()
	if v.foe: _foes.append(v)
	return v

func _adopt(uid: int, u: Dictionary, v: UnitView) -> void:
	v.uid = uid; _by_uid[uid] = v
	v.show_bars(true); v.yaw = 0.0 if v.foe else PI
	v.set_vitals(u["hp"], u["max_hp"], u["shield"], u["mana"], u["max_mana"])

## Those on the bench step out of sight while the others fight: the camera is too close to show them whole.
func _show_bench(on: bool) -> void:
	for v: Variant in _benched:
		if is_instance_valid(v): v.visible = true
	_benched.clear()
	if on: return
	for v: UnitView in _views.values():
		if v.visible and not _by_uid.values().has(v): v.visible = false; _benched.append(v)

func _stop_battle() -> void:
	_show_bench(true)
	_sim = null; _outro = -1.0; _wait = 0.0; _dusk_to = 0.0
	_by_uid.clear(); _later.clear()
	_spot = null; _spot_t = -1.0; _spot_wait = 0.0; camera.cull_mask |= UnitView.INFO_LAYER; _spot_seen.clear()

func _process(delta: float) -> void:
	var dt := minf(delta, 0.1); var pace := lerpf(speed, SPOT_PACE, _spot_amount()); var sdt := dt * pace
	_time += dt
	if _run and _sim == null and _shown_round >= 0 and not _merge_fx.is_empty():
		for k: int in _merge_fx: _play_merge(k)
		_merge_fx.clear()
	if _sim: _tick_battle(dt, sdt)
	var fighting := _sim != null
	var udt := sdt if fighting else dt
	var rate := pace if fighting else 1.0
	_spot_wait = maxf(_spot_wait - dt, 0.0)
	for v in _cast: v.tick(dt, 1.0)
	for v in _all:
		if v.falling and not v.dead:
			var before := v.fall_started()
			v.tick(udt, rate)
			if not before and v.fall_started(): _depart(v)
		else: v.tick(udt, rate)
	vfx.tick(udt)
	_tick_drag(dt)
	_tick_camera(dt)
	_tick_dusk(udt)
	_tick_curtain(dt)
	for f: Array in _flicker:
		var k := 0.8 + 0.2 * sin(_time * 7.0 + float(f[3])) + 0.12 * sin(_time * 17.3 + float(f[3]))
		(f[0] as BaseMaterial3D).emission_energy_multiplier = float(f[2]) * k
	if not fighting and not _warm_queue.is_empty() and Engine.get_process_frames() % 6 == 0:
		UnitModels.warm(Db.model_path(_warm_queue.pop_front()))

func _tick_curtain(dt: float) -> void:
	if not _fade.visible: return
	if _act_wait >= 0:
		_act_wait -= 1
		if _act_wait == 0: _apply_act()
		return
	_fade_a = maxf(_fade_a - dt * 2.2, 0.0)
	_fade.color.a = _fade_a * _fade_a * (3.0 - 2.0 * _fade_a)
	if _fade_a <= 0.0: _fade.visible = false

func _tick_battle(dt: float, sdt: float) -> void:
	if _outro >= 0.0:
		_outro -= dt
		if _outro < 0.0:
			var done := _sim
			_sim = null; _by_uid.clear(); _later.clear(); _push_to = 0.0; _show_bench(true)
			battle_done.emit(done)
		return
	if _wait > 0.0:
		_wait -= sdt
		if _wait <= 0.0:
			for v in _all: if v.boss: v.cast_glow(false)
		return
	for ev: Dictionary in _sim.step(sdt): _on_event(ev)
	var i := 0
	while i < _later.size():
		_later[i][0] -= sdt
		if _later[i][0] <= 0.0:
			var ev: Dictionary = _later[i][1]
			_later.remove_at(i); _land_cast(ev)
		else: i += 1
	for uid: int in _by_uid:
		var u: Dictionary = _sim.units.get(uid, {})
		if not u.is_empty(): (_by_uid[uid] as UnitView).set_vitals(u["hp"], u["max_hp"], u["shield"], u["mana"], u["max_mana"])
	_burn_beat -= sdt
	if _burn_beat <= 0.0:
		_burn_beat = 0.3
		for v in _all:
			if v.burning(): vfx.burst("flame", v.center() - Vector3(0, v.height * 0.2, 0), BoardVfx.FIRE, 0.18, speed)
	if _sim.finished: _finish(_sim.winner)

func _finish(winner: int) -> void:
	if _outro >= 0.0: return
	_outro = OUTRO; _push_to = 0.4; _dusk_to = 0.0
	for uid: int in _by_uid:
		var v: UnitView = _by_uid[uid]
		v.cast_glow(false)
		if v.falling: continue
		if v.foe == (winner == 1): v.play("victory"); v.yaw = 0.0
		elif v.walk_done: v.play("idle")
	if winner == 0:
		for uid: int in _by_uid:
			var v: UnitView = _by_uid[uid]
			if not v.foe and not v.falling: vfx.burst("motes", v.position + Vector3(0, 0.2, 0), BoardVfx.GOLD, 0.35)

func _depart(v: UnitView) -> void:
	if v.foe:
		vfx.burst("ash", v.center(), Color(0.07, 0.05, 0.06, 0.85), 0.3 * v.base_scale, speed)
		vfx.burst("spark", v.center(), Color(1.0, 0.35, 0.1, 0.8), 0.25 * v.base_scale, speed * 0.6)
		if v.boss:
			shake(1.0)
			vfx.ground(BoardVfx.SHOCK, v.position, 3.2, 0.9, Color("ff7a3a"), 1.4)
			vfx.burst("ash", v.center(), Color(0.07, 0.05, 0.06, 0.85), 0.8, speed)
	else:
		vfx.spawn(BoardVfx.PILLAR, v.position, 0.32, 1.1, BoardVfx.GOLD, 0.7)
		vfx.burst("motes", v.center(), BoardVfx.GOLD, 0.35, speed)
		vfx.burst("motes", v.center() + Vector3(0, 0.3, 0), Color("fff2c8"), 0.25, speed)

func _on_event(ev: Dictionary) -> void:
	match ev["t"]:
		"move":
			var v: UnitView = _by_uid.get(ev["uid"])
			if v: v.walk(cell_to_world(ev["to"]), ev["dur"])
		"attack":
			var v: UnitView = _by_uid.get(ev["uid"]); var o: UnitView = _by_uid.get(ev["target"])
			if v:
				if o: v.face(o.position)
				v.attack(ev["dur"], ev["ranged"])
				if not ev["ranged"]: sfx.emit("swing")
		"projectile": _on_projectile(ev)
		"hit": _on_hit(ev)
		"cast": _on_cast(ev)
		"leap":
			var v: UnitView = _by_uid.get(ev["uid"])
			if v:
				vfx.burst("dust", v.position + Vector3(0, 0.1, 0), Color(0.9, 0.8, 0.65, 0.5), 0.25, speed)
				v.leap(cell_to_world(ev["to"]), ev["dur"], 0.9 if v.id == "ghatotkacha" else 0.0)
		"heal":
			var v: UnitView = _by_uid.get(ev["target"])
			if v and int(ev["amount"]) >= 1:
				if int(ev["amount"]) >= 60:
					vfx.ground(BoardVfx.DISC, v.position, 0.6, 0.7, Color("5cff8a"), 0.8, 0.0, v)
					vfx.burst("motes", v.position + Vector3(0, 0.25, 0), Color("8dffa0"), 0.3, speed)
					sfx.emit("heal")
				if int(ev["amount"]) >= 12: vfx.number(v, ev["amount"], "heal")
		"shield":
			var v: UnitView = _by_uid.get(ev["target"])
			if v:
				vfx.spawn(BoardVfx.BUBBLE, v.center(), v.height * 0.5, 0.8, Color("7fb4ff"), 0.55, 0.0, v)
				sfx.emit("shield")
		"status":
			var v: UnitView = _by_uid.get(ev["target"])
			if v:
				v.status(ev["status"], ev["dur"])
				if ev["status"] == "stun": sfx.emit("stun")
				elif ev["status"] == "slow": vfx.ground(BoardVfx.CIRCLE, v.position, 0.5, 0.8, Color("5aa8ff"), 0.7, 0.0, v)
		"summon":
			var u: Dictionary = _sim.units.get(ev["uid"], {})
			if not u.is_empty() and not _by_uid.has(ev["uid"]):
				var v := _bring_in(u); _adopt(ev["uid"], u, v)
				vfx.burst("ash", v.center(), Color(0.12, 0.06, 0.15, 0.8), 0.3, speed)
				vfx.ground(BoardVfx.SHOCK, v.position, 0.9, 0.5, v.color.lightened(0.3))
		"revive":
			var v: UnitView = _by_uid.get(ev["uid"])
			if v:
				v.restore(); v.show_bars(true); v.hit_flash(1.0)
				vfx.spawn(BoardVfx.PILLAR, v.position, 0.6, 1.3, Color("ffe6a0"), 1.2)
				vfx.ground(BoardVfx.SHOCK, v.position, 1.3, 0.8, Color("ffe6a0"), 1.2)
				vfx.burst("motes", v.position + Vector3(0, 0.3, 0), Color("fff2c8"), 0.4, speed)
				sfx.emit("heal")
		"defeat":
			var v: UnitView = _by_uid.get(ev["uid"])
			if v:
				v.fall()
				sfx.emit("defeat")
		"astra": _on_astra(ev)
		"astra_land": _land_astra(ev)
		"cleanse":
			var v: UnitView = _by_uid.get(ev["target"])
			if v: v.status("clear", 0.0)
		"end": _finish(ev["winner"])

## A divine astra is invoked: the field darkens and power gathers where it will fall.
func _on_astra(ev: Dictionary) -> void:
	var id: String = ev["id"]; var a: Dictionary = Db.ASTRAS[id]; var c: Color = a["color"]; var dur: float = ev["dur"]
	_dusk_to = 1.0
	sfx.emit("astra_call")
	var spots: Array = _middle(ev["cells"]) if a["aim"] == "cluster" else ev["cells"]
	var r: float = {"mightiest": 1.0, "cluster": float(a.get("radius", 1.0)) + 0.45}.get(a["aim"], 0.55)
	for i in mini(spots.size(), 12):
		var p := cell_to_world(spots[i])
		vfx.ground(BoardVfx.CIRCLE, p, r, dur + 0.1, c.lightened(0.15), 1.1)
		if i < 5: vfx.burst("motes", p + Vector3(0, 0.1, 0), c.lightened(0.3), r * 0.5, speed)
	match id:
		"brahmastra":
			var o := _foe_near(spots)
			if o: vfx.shoot(o.position + Vector3(0.6, 11.0, -3.0), o, dur, Color("ffd070"), false, 3.4)
		"narayanastra":
			var n := 0
			for v: UnitView in _by_uid.values():
				if not v.foe or v.falling: continue
				for k in 2:
					if n >= 14: break
					vfx.shoot(v.position + Vector3(sin(n * 2.4) * 2.2, 8.0 + (n % 3) * 1.6, -1.0 + cos(n * 1.7) * 1.8), v, dur * (0.86 + 0.07 * (n % 3)), c.lightened(0.35), true, 1.9)
					n += 1

func _foe_near(cells: Array) -> UnitView:
	if cells.is_empty(): return null
	var best: UnitView = null
	for v: UnitView in _by_uid.values():
		if v.foe and not v.falling and (best == null or v.position.distance_squared_to(cell_to_world(cells[0])) < best.position.distance_squared_to(cell_to_world(cells[0]))): best = v
	return best

func _land_astra(ev: Dictionary) -> void:
	var id: String = ev["id"]; var cells: Array = ev["cells"]; var c: Color = Db.ASTRAS[id]["color"]
	_dusk_to = 0.0
	sfx.emit("astra_" + id)
	var spots: Array[Vector3] = []
	for cell: Vector2i in cells: spots.append(cell_to_world(cell))
	var m := Vector3.ZERO
	for p in spots: m += p / spots.size()
	match id:
		"brahmastra":
			vfx.spawn(BoardVfx.PILLAR, m, 0.75, 1.1, Color("ffd27a"), 1.6)
			vfx.spawn(BoardVfx.PILLAR, m, 0.4, 0.8, Color("fff3d0"), 1.6)
			vfx.spawn(BoardVfx.GLOW, m + Vector3(0, 0.7, 0), 3.0, 0.6, Color("ffb040"), 1.4)
			vfx.spawn(BoardVfx.STAR, m + Vector3(0, 0.8, 0), 2.6, 0.45, Color("ffe2a0"), 1.4)
			vfx.ground(BoardVfx.DISC, m, 2.4, 1.0, BoardVfx.FIRE, 1.6)
			vfx.ground(BoardVfx.SHOCK, m, 3.4, 0.8, Color("ffc24a"), 2.0)
			vfx.ground(BoardVfx.SHOCK, m, 2.2, 0.7, Color("fff0c0"), 1.6, 0.12)
			for i in 4: vfx.burst("flame", m + Vector3(cos(i * 1.57) * 0.6, 0.2, sin(i * 1.57) * 0.6), BoardVfx.FIRE, 0.4, speed)
			for i in 3: vfx.burst("spark", m + Vector3(0, 0.4 + i * 0.4, 0), Color("ffe0a0"), 0.3, speed)
			shake(1.0)
		"pashupatastra":
			vfx.ground(BoardVfx.DISC, m, 2.6, 1.2, Color("3a2690"), 2.2)
			vfx.spawn(BoardVfx.BUBBLE, m + Vector3(0, 0.3, 0), 1.9, 0.8, c, 1.3)
			vfx.spawn(BoardVfx.PILLAR, m, 1.3, 1.2, c, 1.1)
			vfx.spawn(BoardVfx.PILLAR, m, 0.55, 1.0, Color("e4dcff"), 1.3)
			for i in 3: vfx.ground(BoardVfx.SHOCK, m, 2.2 + i * 0.7, 0.8, c.lightened(0.2 * i), 2.0, i * 0.14)
			for i in 4:
				var q := m + Vector3(cos(i * 1.57 + 0.4), 0.2, sin(i * 1.57 + 0.4)) * Vector3(1.1, 1, 1.1)
				vfx.burst("ash", q, Color(0.16, 0.08, 0.34, 0.9), 0.5, speed)
				vfx.burst("spark", q + Vector3(0, 0.3, 0), c.lightened(0.3), 0.3, speed)
			shake(1.0)
		"narayanastra":
			for i in spots.size():
				vfx.ground(BoardVfx.SHOCK, spots[i], 1.0, 0.5, c.lightened(0.2), 1.6, (i % 4) * 0.05)
				vfx.spawn(BoardVfx.STAR, spots[i] + Vector3(0, 0.6, 0), 0.9, 0.35, Color("cfe0ff"), 1.3, (i % 4) * 0.05)
				if i < 6: vfx.burst("spark", spots[i] + Vector3(0, 0.5, 0), Color("bcd4ff"), 0.2, speed)
			vfx.ground(BoardVfx.DISC, m, 3.6, 0.7, c, 0.8)
			shake(0.8)
		"varunastra":
			for i in 3: vfx.ground(BoardVfx.WATER, m, 4.6 - i * 1.1, 1.5, [Color("2a8fd0"), Color("5cc4f0"), Color("bff0ff")][i], 1.7 - i * 0.3, i * 0.16)
			for i in 7:
				var q := m + Vector3(cos(i * 0.9), 0.05, sin(i * 0.9)) * Vector3(0.9 + 0.35 * i, 1, 0.5 + 0.22 * i)
				vfx.burst("splash", q, Color("9fe2ff"), 0.6, speed)
			shake(0.7)
		"vayavyastra":
			for i in 2: vfx.ground(BoardVfx.SHOCK, m, 4.4 - i * 1.2, 0.8, Color("d8fff6"), 0.9, i * 0.2)
			for i in 6:             # gusts racing up the field
				var x := -2.6 + i * 1.05
				vfx.strip(Vector3(x, 0, 3.4), Vector3(x + 0.5, 0, -3.6), 0.38, 0.7 + 0.08 * (i % 3), Color(0.80, 1.0, 0.95, 0.55))
			for i in 7: vfx.burst("dust", Vector3(-3.0 + i, 0.3, m.z + 0.8 * sin(i * 2.1)), Color(0.82, 0.95, 0.90, 0.6), 0.5, speed)
			for i in mini(spots.size(), 8): vfx.spawn(BoardVfx.PILLAR, spots[i], 0.45, 0.8, c, 0.7, 0.1 + (i % 3) * 0.06)
			shake(0.6)
		"sammohanastra":
			vfx.ground(BoardVfx.DISC, m, 4.2, 1.6, c, 1.0)
			vfx.ground(BoardVfx.SHOCK, m, 4.0, 1.2, c.lightened(0.3), 1.0)
			for i in spots.size():
				vfx.spawn(BoardVfx.BUBBLE, spots[i] + Vector3(0, 0.5, 0), 0.6, 1.3, c.lightened(0.2), 0.8, (i % 4) * 0.06)
				if i < 7: vfx.burst("motes", spots[i] + Vector3(0, 0.8, 0), Color("e6b8ff"), 0.35, speed)
		"prajnastra", "garudastra":
			vfx.ground(BoardVfx.SHOCK, m, 3.6, 1.0, c, 1.4)
			vfx.ground(BoardVfx.DISC, m, 3.2, 1.2, c, 0.8)
			for i in mini(spots.size(), 9):
				vfx.spawn(BoardVfx.PILLAR, spots[i], 0.42, 1.2, c, 0.9, i * 0.04)
				if i < 7: vfx.burst("motes", spots[i] + Vector3(0, 0.3, 0), c.lightened(0.3), 0.3, speed)
			if id == "garudastra": vfx.spawn(BoardVfx.STAR, m + Vector3(0, 1.4, 0), 3.0, 0.6, Color("ffd890"), 0.8)

func _on_projectile(ev: Dictionary) -> void:
	var v: UnitView = _by_uid.get(ev["uid"]); var o: UnitView = _by_uid.get(ev["target"])
	if v == null or o == null: return
	var from := v.position + Vector3(0, v.height * 0.62, 0) + (o.position - v.position).normalized() * 0.3
	var bow: bool = v.def.get("cls", "") == "dhanurdhara"
	var astra: bool = ev["kind"] == "astra"
	var c := v.color.lightened(0.25)
	if v.id == "karna" and astra: vfx.shoot(from, o, ev["dur"], Color("ffd870"), false, 2.1); shake(0.35)
	elif bow and not astra: vfx.shoot(from, o, ev["dur"], Color("ffe2a8"), true)
	else: vfx.shoot(from, o, ev["dur"], c, bow, 1.0 if not bow else 1.25)
	sfx.emit("astra" if astra else "arrow")

func _on_hit(ev: Dictionary) -> void:
	var o: UnitView = _by_uid.get(ev["target"]); var v: UnitView = _by_uid.get(ev["uid"])
	if o == null: return
	var kind: String = ev["kind"]; var crit: bool = ev["crit"]
	vfx.number(o, ev["amount"], kind, crit)
	if kind == "burn": return
	o.hit_flash(0.75 if crit else 0.4)
	var at := o.center()
	if v: at += (v.position - o.position).normalized() * 0.22 * o.base_scale
	if kind == "astra":
		var c: Color = v.color.lightened(0.3) if v else Color("9fd8ff")
		vfx.spawn(BoardVfx.STAR, at, 0.6, 0.28, c, 1.0)
		vfx.burst("spark", at, c, 0.1, speed)
	else:
		vfx.spawn(BoardVfx.STAR, at, 0.62 if crit else 0.38, 0.2, Color("ffd890") if not crit else Color("ffb040"), 1.0)
		if crit: vfx.burst("spark", at, Color("ffc870"), 0.08, speed)
		if v and int(v.def.get("range", 1)) == 1:
			sfx.emit("hit_mace" if v.def.get("cls", "") == "gadadhara" or v.boss else "hit_blade")
	var part := float(ev["amount"]) / maxf(float((_sim.units.get(ev["target"], {}) as Dictionary).get("max_hp", 1000)), 1.0)
	if part > 0.3 or (v and v.boss): shake(clampf(part * 1.4, 0.3, 0.7))

func _on_cast(ev: Dictionary) -> void:
	var v: UnitView = _by_uid.get(ev["uid"])
	if v == null: return
	var o: UnitView = _by_uid.get(ev["target"])
	if o and o != v: v.face(o.position)
	var dur: float = ev["dur"]; var c := v.color.lightened(0.2)
	if v.boss or not v.foe: sfx.emit("vo_cast_" + v.id)
	v.play("cast", (dur + (0.4 if ev["shape"] == "leap" else 0.0)) / 0.55)     # the clip peaks a little past its middle; v.cast_glow(true, v.color)
	vfx.ground(BoardVfx.CIRCLE, v.position, 0.62 * maxf(v.base_scale, 1.0), dur + 0.25, c, 1.1, 0.0, v)
	_try_spot(v)
	if _spot != v and (v.boss or int(v.def.get("cost", 0)) >= 4): vfx.shout(v, v.def["ability"]["name"], v.color)
	if ev["shape"] == "aoe":           # show where it will fall
		for cell: Vector2i in _middle(ev["cells"]): vfx.ground(BoardVfx.CIRCLE, cell_to_world(cell), _radius(v), dur + 0.1, c, 0.6)
	_later.append([dur, ev])

func _radius(v: UnitView) -> float:
	return float(v.def["ability"].get("radius", 1.0)) + 0.45

## The cell nearest the centroid, as a one-element array (empty when there are no cells).
func _middle(cells: Array) -> Array:
	if cells.is_empty(): return []
	var m := Vector2.ZERO
	for c: Vector2i in cells: m += Vector2(c)
	return [Vector2i((m / cells.size()).round())]

func _land_cast(ev: Dictionary) -> void:
	var v: UnitView = _by_uid.get(ev["uid"])
	if v == null: return
	v.cast_glow(false)
	if v.falling: return
	var ab: Dictionary = v.def["ability"]; var c := v.color.lightened(0.08); var r := _radius(v)
	var burn := ab.has("burn"); var cells: Array = ev["cells"]
	match ev["shape"]:
		"self_aoe":
			vfx.ground(BoardVfx.SHOCK, v.position, r, 0.55, c, 2.2)
			vfx.ground(BoardVfx.DISC, v.position, r * 0.9, 0.35, c, 0.7)
			vfx.burst("dust", v.position + Vector3(0, 0.1, 0), Color(0.9, 0.8, 0.65, 0.45), r * 0.5, speed)
			shake(0.75 if v.boss or v.def.get("cls", "") == "gadadhara" else 0.4)
			sfx.emit("hit_mace" if ab["kind"] == "phys" and v.id != "nakula" else ("hit_blade" if ab["kind"] == "phys" else "astra"))
		"aoe":
			for cell: Vector2i in _middle(cells):
				var p := cell_to_world(cell)
				if v.id == "agastya":
					vfx.ground(BoardVfx.WATER, p, r, 1.1, Color("3fa8ff"), 1.7)
					vfx.ground(BoardVfx.WATER, p, r * 0.7, 0.9, Color("8fe0ff"), 1.0, 0.15)
					for i in 5: vfx.burst("splash", p + Vector3(cos(i * 1.257), 0.1, sin(i * 1.257)) * Vector3(r * 0.55, 1, r * 0.55), Color("7fd0ff"), 0.4, speed)
					shake(0.7)
				elif burn:
					var f := BoardVfx.FIRE if not v.foe else c
					vfx.ground(BoardVfx.DISC, p, r, 0.6, f, 1.5)
					vfx.ground(BoardVfx.SHOCK, p, r, 0.5, f, 1.2)
					vfx.spawn(BoardVfx.GLOW, p + Vector3(0, 0.5, 0), r * 0.8, 0.45, f, 1.0)
					vfx.burst("flame", p + Vector3(0, 0.15, 0), f, r * 0.55, speed)
					vfx.burst("flame", p + Vector3(0, 0.3, 0), f.lightened(0.3), r * 0.35, speed)
					if v.def.get("cls", "") == "dhanurdhara":
						for i in 4: vfx.burst("spark", p + Vector3(cos(i * 1.57 + 0.5), 0.3, sin(i * 1.57 + 0.5)) * Vector3(r * 0.5, 1, r * 0.5), Color("ffd890"), 0.15, speed)
					shake(0.4)
				else:
					vfx.ground(BoardVfx.DISC, p, r, 0.6, c, 1.2)
					vfx.ground(BoardVfx.SHOCK, p, r, 0.6, c, 1.2)
					vfx.spawn(BoardVfx.PILLAR, p, r * 0.45, 0.7, c, 0.6)
			sfx.emit("fire" if burn else "astra")
		"line":
			if not cells.is_empty():
				var a := v.position; var b := a
				for cell: Vector2i in cells:
					var w := cell_to_world(cell)
					if w.distance_squared_to(a) > b.distance_squared_to(a): b = w
				var dir := (b - a).normalized()
				var n := mini(cells.size(), 6)
				if burn:
					vfx.strip(a + dir * 0.3, b + dir * 0.6, 0.75, 0.85, BoardVfx.FIRE)
					for i in n: vfx.burst("flame", a.lerp(b, (i + 1.0) / n) + Vector3(0, 0.15, 0), BoardVfx.FIRE, 0.3, speed)
				else:             # a tree tearing through the ranks: earth and leaves
					vfx.strip(a + dir * 0.3, b + dir * 0.6, 0.6, 0.5, Color("ffc890"))
					for i in n:
						var w := a.lerp(b, (i + 1.0) / n)
						vfx.burst("dust", w + Vector3(0, 0.1, 0), Color(0.85, 0.72, 0.52, 0.6), 0.35, speed)
						vfx.burst("spark", w + Vector3(0, 0.5, 0), Color("7ed04a"), 0.35, speed)
				shake(0.5); sfx.emit("fire" if burn else "hit_mace")
		"allies":
			vfx.ground(BoardVfx.SHOCK, v.position, r, 0.8, Color("9dffa8"), 1.0)
			vfx.ground(BoardVfx.DISC, v.position, r, 0.8, Color("ffe08a"), 0.5)
			sfx.emit("heal")
		"leap": _later.append([0.4, {"t": "land", "uid": ev["uid"], "shape": "land", "cells": cells}])
		"land":
			vfx.ground(BoardVfx.SHOCK, v.home(), r, 0.55, c, 2.2)
			vfx.burst("dust", v.home() + Vector3(0, 0.1, 0), Color(0.9, 0.8, 0.65, 0.55), r * 0.4, speed)
			vfx.burst("spark", v.home() + Vector3(0, 0.3, 0), c, 0.3, speed)
			shake(0.85 if v.boss or v.id == "ghatotkacha" else 0.45); sfx.emit("hit_mace")
		"strike":
			var o: UnitView = _by_uid.get(ev["target"])
			if o and int(v.def.get("range", 1)) == 1: vfx.spawn(BoardVfx.STAR, o.center(), 0.9, 0.3, c, 1.2)

# ------------------------------------------------------------------ input
# Only mouse events are read: Godot turns the first finger into a mouse on touch screens (and the project also emulates touch from
# the mouse, so listening to both would act twice). A press arrives through _unhandled_input, so the UI always wins; once a piece
# is held, _input follows it everywhere, over UI too.

func screen_blocked(pos: Vector2) -> bool:
	return ui_blocker.is_valid() and bool(ui_blocker.call(pos))

func _unhandled_input(e: InputEvent) -> void:
	var b := e as InputEventMouseButton
	if b == null or b.button_index != MOUSE_BUTTON_LEFT or not b.pressed or _press or _drag: return
	if screen_blocked(b.position): return
	_press = _pick(b.position)
	if _press:
		_press_pos = b.position
		get_viewport().set_input_as_handled()

func _input(e: InputEvent) -> void:
	if _press == null and _drag == null: return
	if e is InputEventMouseMotion:
		var p := (e as InputEventMouseMotion).position
		if _drag == null and p.distance_to(_press_pos) > DRAG_START: _begin_drag()
		if _drag: _drag_to(p); get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not (e as InputEventMouseButton).pressed:
		var p := (e as InputEventMouseButton).position
		if _drag: _drop(p)
		elif _press:
			var v := _press; _press = null
			sfx.emit("tap"); piece_tapped.emit(_describe(v))
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED: _cancel_press()

func _describe(v: UnitView) -> Dictionary:
	if not v.foe and _run and _run.pieces.has(v.key): return _run.pieces[v.key]
	return {"id": v.id, "star": v.star, "foe": v.foe}

func _pick(pos: Vector2) -> UnitView:
	var best: UnitView = null; var best_d := 1.0
	for v in _all:
		if v.dead or v.falling or not v.visible: continue
		var a := camera.unproject_position(v.position); var b := camera.unproject_position(v.position + Vector3(0, v.height, 0))
		var d := pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, a, b))
		var reach := a.distance_to(b) * 0.42 / maxf(v.base_scale * 0.8, 0.8)
		if d / reach < best_d: best_d = d / reach; best = v
	return best

func _ground_point(pos: Vector2) -> Vector3:
	var o := camera.project_ray_origin(pos); var n := camera.project_ray_normal(pos)
	return o + n * (-o.y / n.y) if n.y < -0.01 else Vector3.ZERO

func _begin_drag() -> void:
	var v := _press; _press = null
	if v == null or v.foe or _run == null or _run.phase != RunState.Phase.PREP or not _run.pieces.has(v.key): return
	_drag = v; _drag_piece = _run.pieces[v.key]
	v.lifted = true; v.cast_glow(true, Color("ffd890"))
	_grid.visible = true; _slot_mark.visible = true
	var none := Vector2(-1, -1); var slot := int(_drag_piece["slot"]); var cell: Vector2i = _drag_piece["cell"]
	_grid_mat.set_shader_parameter("origin", _grid_cell(cell) if slot < 0 else none)
	_slot_mat.set_shader_parameter("origin", Vector2(slot, 0) if slot >= 0 else none)
	sfx.emit("drag"); piece_drag.emit(_drag_piece, true)

func _grid_cell(c: Vector2i) -> Vector2:
	return Vector2(c.x, 3 - c.y)

## Where a drop at this point goes: [cell, slot]; both empty when nowhere.
func _target_of(p: Vector3) -> Array:
	if p.z > 4.25 and p.z < 6.3 and absf(p.x) < 4.1: return [NO_CELL, clampi(roundi(p.x + 3.0), 0, Db.BENCH_SLOTS - 1)]
	var c := world_to_cell(p)
	if p.z >= 4.0 and p.z <= 4.25: c.y = 0
	if c.y >= 0 and c.y < Db.BOARD_ROWS and c.x >= 0 and c.x < Db.BOARD_COLS: return [c, -1]
	return [NO_CELL, -1]

func _can_drop(cell: Vector2i, slot: int) -> bool:
	if slot >= 0: return true
	if cell == NO_CELL or cell.y >= Db.PLAYER_ROWS: return false
	if int(_drag_piece["slot"]) < 0: return true
	var n := 0
	for k in _run.pieces:
		var p: Dictionary = _run.pieces[k]
		if int(p["slot"]) < 0:
			n += 1
			if p["cell"] == cell: return true
	return n < _run.team_size()

func _drag_to(pos: Vector2) -> void:
	var p := _ground_point(pos)
	p.x = clampf(p.x, -4.0, 4.0); p.z = clampf(p.z, -4.0, 7.5); p.y = 0.0
	_drag.slide(p, 0.05)
	var t := _target_of(p); var none := Vector2(-1, -1)
	var cell: Vector2i = t[0]; var slot: int = t[1]
	var ok := 1.0 if _can_drop(cell, slot) else 0.0
	_drag.cast_glow(true, Color("ffd890") if ok > 0.5 else Color("ff3010"))
	if _over_sell(pos): cell = NO_CELL; slot = -1
	_grid_mat.set_shader_parameter("hover", _grid_cell(cell) if cell != NO_CELL and cell.y < Db.PLAYER_ROWS else none)
	_grid_mat.set_shader_parameter("valid", ok)
	_slot_mat.set_shader_parameter("hover", Vector2(slot, 0) if slot >= 0 else none)

func _over_sell(pos: Vector2) -> bool:
	return sell_rect.has_area() and sell_rect.has_point(pos)

func _drop(pos: Vector2) -> void:
	var v := _drag; var p := _drag_piece
	_end_drag()
	if _over_sell(pos):
		piece_drag.emit(p, false)
		sell_dropped.emit(int(p["key"]))
		if is_instance_valid(v) and _run.pieces.has(v.key) and _views.get(v.key) == v: v.slide(_piece_home(_run.pieces[v.key]), 0.2)
		return
	var g := _ground_point(pos)
	var t := _target_of(g)
	var cell: Vector2i = t[0]; var slot: int = t[1]
	var same: bool = (slot >= 0 and slot == int(p["slot"])) or (slot < 0 and cell != NO_CELL and cell == p["cell"])
	var ok := false
	if not same and (slot >= 0 or cell != NO_CELL) and not screen_blocked(pos): ok = _run.move_piece(int(p["key"]), cell, slot)
	var at := _piece_home(p)
	if _views.get(int(p["key"])) == v: v.slide(at, 0.12 if ok or same else 0.25)
	if ok:
		vfx.ground(BoardVfx.SHOCK, at, 0.65, 0.35, BoardVfx.GOLD, 0.8, 0.08)
		vfx.burst("dust", at + Vector3(0, 0.08, 0), Color(0.95, 0.85, 0.65, 0.45), 0.25)
	sfx.emit("drop" if ok or same else "deny")
	piece_drag.emit(p, false)

func _end_drag() -> void:
	if _drag: _drag.lifted = false; _drag.cast_glow(false)
	_drag = null; _drag_piece = {}
	_grid_mat.set_shader_parameter("hover", Vector2(-1, -1)); _slot_mat.set_shader_parameter("hover", Vector2(-1, -1))

func _cancel_press() -> void:
	_press = null
	if _drag == null: return
	var v := _drag; var p := _drag_piece
	_end_drag()
	v.slide(_piece_home(p), 0.2)
	piece_drag.emit(p, false)

func _tick_drag(dt: float) -> void:
	var want := 1.0 if _drag else 0.0
	if _grid_a == want: return
	_grid_a = move_toward(_grid_a, want, dt * 7.0)
	_grid_mat.set_shader_parameter("alpha", _grid_a); _slot_mat.set_shader_parameter("alpha", _grid_a)
	if _grid_a <= 0.0: _grid.visible = false; _slot_mark.visible = false
