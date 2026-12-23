class_name UnitView
extends Node3D
## One piece on the board: model, ring, bar, clip blending, movement and status looks. Driven by BoardView via tick().

const DISSOLVE_SHADER := preload("res://scripts/view/shaders/unit_dissolve.gdshader")
const BAR_SHADER := preload("res://scripts/view/shaders/bar.gdshader")
const RING_SHADER := preload("res://scripts/view/shaders/ring.gdshader")
const FX_SHADER := preload("res://scripts/view/shaders/fx.gdshader")
const BLEND := 0.14
const HIT_POINT := 0.52      # fraction of the attack clip where the blow lands
const LOOSE_POINT := 0.45    # ... and where an archer lets go
const VIEW_SCALE := 1.3       # characters are drawn larger than life so they read on a phone
const BOSS_SCALE := 2.0
const STAR_SCALE := [1.0, 1.1, 1.22]
const LIGHT_EDGE := Color(1.0, 0.78, 0.35)
const ASH_EDGE := Color(1.0, 0.28, 0.08)

static var _ring_mats: Dictionary = {}
const INFO_LAYER := 2            # bars and numbers: hidden from the camera during a close-up
static var _bar_mesh: QuadMesh
static var _ring_mesh: PlaneMesh
static var _stun_mat: ShaderMaterial

var key := -1
var uid := -1
var id := ""
var star := 1
var foe := false
var boss := false
var def: Dictionary
var color := Color.WHITE
var dead := false               # finished its defeat
var falling := false
var height := 1.15              # world height including scale
var base_scale := 1.0
var speed := 1.0
var yaw := 0.0
var bar_mat: ShaderMaterial
var walk_done := true

var _pivot: Node3D              # yaw, squash, lift
var _model: Node3D
var _ap: AnimationPlayer
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _bar: MeshInstance3D
var _ring: MeshInstance3D
var _stun: MeshInstance3D
var _clip := ""
var _clip_left := -1.0          # seconds until a one-shot returns to idle; -1 = none
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _move_t := 0.0
var _move_dur := 0.0
var _arc := 0.0
var _swell := 0.0                 # how much larger the unit grows in the middle of a leap
var _idle_wait := 0.0
var _flash := 0.0
var _glow := 0.0
var _glow_target := 0.0
var _stun_t := 0.0
var _slow_t := 0.0
var _burn_t := 0.0
var _fall_t := 0.0
var _spawn_t := 1.0
var _spawn_dur := 0.3
var _hp := 1.0
var _ghost := 1.0
var _tint_on := false
var _dissolving := false
var _lift := 0.0
var lifted := false
var _actor_clip := ""

func setup(id_: String, star_: int, foe_: bool) -> void:
	id = id_; star = star_; foe = foe_
	def = Db.def(id); boss = def.get("boss", false); color = def["color"]
	var path := Db.model_path(id)
	_pivot = Node3D.new(); add_child(_pivot)
	_model = UnitModels.instance(path)
	var h := UnitModels.height(path)
	if _model == null: _model = UnitModels.capsule(color)
	_pivot.add_child(_model)
	_ap = ModelLoader.anim_player(_model)
	_mesh = _model.find_child("Merged", true, false) as MeshInstance3D
	if _mesh:
		_mat = ShaderMaterial.new(); _mat.shader = UnitModels.UNIT_SHADER
		_mat.set_shader_parameter("rim", (Color(0.9, 0.16, 0.08) if foe else Color(1.0, 0.82, 0.5)) * (0.55 if foe else 0.45))
		_mesh.material_override = _mat
		_mesh.extra_cull_margin = 0.6
	base_scale = float(def.get("scale", 1.0)) * (STAR_SCALE[star - 1] if not foe else 1.0 + 0.06 * (star - 1))
	base_scale = base_scale * VIEW_SCALE if not boss else minf(base_scale * VIEW_SCALE, BOSS_SCALE + 0.05 * (star - 1))
	_model.scale = Vector3.ONE * base_scale
	height = h * base_scale
	yaw = 0.0 if foe else PI
	_pivot.rotation.y = yaw
	_make_ring(); _make_bar()
	play("idle")
	if _ap: _ap.seek(fmod(randf() * 4.0, _ap.current_animation_length))

func _make_ring() -> void:
	if _ring_mesh == null: _ring_mesh = PlaneMesh.new(); _ring_mesh.size = Vector2.ONE
	var k: int = 0 if foe else int(def["cost"])
	if not _ring_mats.has(k):
		var m := ShaderMaterial.new(); m.shader = RING_SHADER
		m.set_shader_parameter("color", Color(0.75, 0.10, 0.07, 0.62) if foe else Color(Db.TIER_COLORS[k], 0.95))
		m.set_shader_parameter("energy", 1.0)
		_ring_mats[k] = m
	_ring = MeshInstance3D.new(); _ring.mesh = _ring_mesh; _ring.material_override = _ring_mats[k]
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var d := 0.96 if not boss else 1.7
	_ring.scale = Vector3(d, 1, d); _ring.position.y = 0.015
	add_child(_ring)

func _make_bar() -> void:
	if _bar_mesh == null: _bar_mesh = QuadMesh.new(); _bar_mesh.size = Vector2.ONE
	bar_mat = ShaderMaterial.new(); bar_mat.shader = BAR_SHADER
	bar_mat.render_priority = 10
	var w := 1.0 if not boss else 1.8
	bar_mat.set_shader_parameter("size", Vector2(w, 0.4))
	bar_mat.set_shader_parameter("team", Color("f0402c") if foe else Color("4fd45c"))
	bar_mat.set_shader_parameter("stars", float(star))
	bar_mat.set_shader_parameter("ticks", clampf(roundf(float(def["hp"]) * Db.STAR_MULT[star - 1] / 250.0), 2.0, 10.0))
	_bar = MeshInstance3D.new(); _bar.layers = INFO_LAYER; _bar.mesh = _bar_mesh; _bar.material_override = bar_mat
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.extra_cull_margin = 2.0
	_bar.position.y = height + 0.12
	add_child(_bar)
	show_bars(false)

func show_bars(on: bool) -> void:
	bar_mat.set_shader_parameter("bars", 1.0 if on else 0.0)

## Stands in a story scene: no ring, no bar, one clip over and over.
func as_actor(clip: String) -> void:
	_ring.visible = false; _bar.visible = false
	_actor_clip = clip
	play(clip)

func set_vitals(hp: float, max_hp: float, shield: float, mana: float, max_mana: float) -> void:
	var f := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	_hp = f
	bar_mat.set_shader_parameter("hp", f)
	bar_mat.set_shader_parameter("shield", shield / maxf(max_hp, 1.0))
	bar_mat.set_shader_parameter("mana", clampf(mana / maxf(max_mana, 1.0), 0.0, 1.0))

func center() -> Vector3:
	return global_position + Vector3(0, height * 0.5 + _pivot.position.y, 0)

# --- clips ---

func play(clip: String, dur := 0.0, back_to_idle := true) -> void:
	_clip = clip
	_clip_left = -1.0
	if _ap == null or not _ap.has_animation(clip):
		if dur > 0.0: _clip_left = dur
		return
	var length := _ap.get_animation(clip).length
	var rate := length / dur if dur > 0.0 else 1.0
	if _ap.current_animation == clip: _ap.seek(0.0)
	_ap.play(clip, BLEND, rate)
	if back_to_idle and _ap.get_animation(clip).loop_mode == Animation.LOOP_NONE: _clip_left = length / rate

## The blow lands `windup` seconds from now; the rest of the clip follows through.
func attack(windup: float, ranged := false) -> void:
	play("attack", clampf(windup / (LOOSE_POINT if ranged else HIT_POINT), 0.22, 2.2))

func face(p: Vector3) -> void:
	var d := p - global_position
	if d.x * d.x + d.z * d.z > 0.001: yaw = atan2(d.x, d.z)

# --- movement ---

func place(p: Vector3) -> void:
	position = p; _to = p; _move_dur = 0.0; walk_done = true

func slide(p: Vector3, dur := 0.18) -> void:
	_from = position; _to = p; _move_t = 0.0; _move_dur = maxf(dur, 0.01); _arc = 0.0

func walk(p: Vector3, dur: float) -> void:
	slide(p, dur); face(p); walk_done = false
	if _clip != "walk": play("walk", 0.0 if _ap == null or not _ap.has_animation("walk") else _ap.get_animation("walk").length / 1.5)

func leap(p: Vector3, dur: float, swell := 0.0) -> void:
	slide(p, dur); face(p); walk_done = true
	_swell = swell
	_arc = clampf(_from.distance_to(p) * 0.35, 0.9, 1.9)
	if _clip != "cast": play("cast", dur)

func home() -> Vector3:
	return _to

func spawn(dur := 0.3) -> void:
	_spawn_t = 0.0; _spawn_dur = dur

# --- looks ---

func hit_flash(strength := 0.55) -> void:
	_flash = maxf(_flash, strength)

func cast_glow(on: bool, c: Color = Color.WHITE) -> void:
	_glow_target = 1.0 if on else 0.0
	if on and _mat: _mat.set_shader_parameter("glow", Color(c.lightened(0.25), _glow))

func status(kind: String, dur: float) -> void:
	match kind:
		"stun":
			_stun_t = maxf(_stun_t, dur)
			if _stun == null:
				if _stun_mat == null:
					_stun_mat = ShaderMaterial.new(); _stun_mat.shader = FX_SHADER
					_stun_mat.set_shader_parameter("kind", 7); _stun_mat.set_shader_parameter("color", Color("ffd24a")); _stun_mat.set_shader_parameter("energy", 1.3)
					_stun_mat.render_priority = 5
				_stun = MeshInstance3D.new(); _stun.mesh = _ring_mesh; _stun.material_override = _stun_mat
				_stun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_stun.position.y = height * 0.98; _stun.scale = Vector3.ONE * (0.85 * maxf(base_scale, 1.0)); add_child(_stun)
			_stun.visible = true
			if _clip != "idle": play("idle")
		"slow": _slow_t = maxf(_slow_t, dur)
		"burn": _burn_t = maxf(_burn_t, dur)
		"clear":                                    # all three end with the next tick
			_stun_t = minf(_stun_t, 0.001); _slow_t = minf(_slow_t, 0.001); _burn_t = minf(_burn_t, 0.001)

func burning() -> bool: return _burn_t > 0.0 and not falling
func slowed() -> bool: return _slow_t > 0.0 and not falling

func fall() -> void:
	if falling: return
	falling = true; _fall_t = 0.0; _glow_target = 0.0; _move_dur = 0.0
	_stun_t = 0.0; _slow_t = 0.0; _burn_t = 0.0
	if _stun: _stun.visible = false
	play("defeat", 0.7, false)

## Back to full health and full substance (new round, or revived).
func restore() -> void:
	falling = false; dead = false; visible = true
	_fall_t = 0.0; _stun_t = 0.0; _slow_t = 0.0; _burn_t = 0.0; _flash = 0.0; _glow = 0.0; _glow_target = 0.0
	if _stun: _stun.visible = false
	_ring.visible = true; _bar.visible = true
	if _dissolving:
		_dissolving = false; _mat.shader = UnitModels.UNIT_SHADER
		_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_pivot.scale = Vector3.ONE; _pivot.position = Vector3.ZERO
	if _mat:
		_mat.set_shader_parameter("flash", Color(1, 1, 1, 0)); _mat.set_shader_parameter("glow", Color(1, 1, 1, 0)); _mat.set_shader_parameter("tint", Color(1, 1, 1, 0))
	_tint_on = false; _ghost = 1.0; _hp = 1.0
	bar_mat.set_shader_parameter("ghost", 1.0)
	set_vitals(1, 1, 0, 0, 1)
	walk_done = true
	play("idle")

func tick(dt: float, clip_speed: float) -> void:
	if dead: return
	# clips
	if _ap: _ap.speed_scale = clip_speed * (0.0 if _stun_t > 0.0 and _clip == "attack" else (0.65 if _slow_t > 0.0 else 1.0))
	if _clip_left >= 0.0:
		_clip_left -= dt
		if _clip_left < 0.0 and not falling: play(_actor_clip if _actor_clip != "" else ("walk" if not walk_done else "idle"))
	# movement
	if _move_dur > 0.0:
		_move_t += dt
		var k := minf(_move_t / _move_dur, 1.0)
		var e := k if not walk_done else k * k * (3.0 - 2.0 * k)
		position = _from.lerp(_to, e)
		if _arc > 0.0: position.y = _to.y + sin(k * PI) * _arc
		if _swell > 0.0: _model.scale = Vector3.ONE * base_scale * (1.0 + _swell * sin(sqrt(k) * PI))
		if k >= 1.0:
			_move_dur = 0.0; _arc = 0.0; _swell = 0.0; position = _to; _idle_wait = 0.1
	elif not walk_done:
		_idle_wait -= dt
		if _idle_wait <= 0.0:
			walk_done = true
			if _clip == "walk": play("idle")
	_pivot.rotation.y = lerp_angle(_pivot.rotation.y, yaw, 1.0 - exp(-dt * 13.0))
	var want := 0.42 if lifted else 0.0
	if not is_equal_approx(_lift, want): _lift = lerpf(_lift, want, 1.0 - exp(-dt * 16.0)); _pivot.position.y = _lift
	if _spawn_t < 1.0:
		_spawn_t = minf(_spawn_t + dt / _spawn_dur, 1.0)
		var u := _spawn_t - 1.0
		_pivot.scale = Vector3.ONE * maxf(1.0 + 2.4 * u * u * u + 1.4 * u * u, 0.02)
	# looks
	if _flash > 0.0:
		_flash = maxf(_flash - dt * 4.5, 0.0)
		if _mat: _mat.set_shader_parameter("flash", Color(1.0, 0.92, 0.82, _flash))
	if _glow != _glow_target:
		_glow = move_toward(_glow, _glow_target, dt * 5.0)
		if _mat:
			var g: Color = _mat.get_shader_parameter("glow"); g.a = _glow
			_mat.set_shader_parameter("glow", g)
	if _stun_t > 0.0:
		_stun_t -= dt
		if _stun_t <= 0.0: _stun.visible = false
	var tinted := false
	if _slow_t > 0.0: _slow_t -= dt; tinted = true
	if _burn_t > 0.0: _burn_t -= dt; tinted = true
	if _mat and tinted != _tint_on:
		_tint_on = tinted
		_mat.set_shader_parameter("tint", Color(1, 1, 1, 0) if not tinted else (Color(0.35, 0.65, 1.0, 0.42) if _slow_t > 0.0 else Color(1.0, 0.35, 0.08, 0.3)))
	if _ghost > _hp:
		_ghost = maxf(_ghost - dt * (0.25 + (_ghost - _hp) * 2.0), _hp)
		bar_mat.set_shader_parameter("ghost", _ghost)
	elif _ghost < _hp:
		_ghost = _hp; bar_mat.set_shader_parameter("ghost", _ghost)
	if falling: _tick_fall(dt)

func _tick_fall(dt: float) -> void:
	_fall_t += dt
	if _fall_t > 0.25: _bar.visible = false
	var k := clampf((_fall_t - 0.45) / 0.95, 0.0, 1.0)
	if k > 0.0:
		_ring.visible = false
		if _mat:
			if not _dissolving:
				_dissolving = true
				_mat.shader = DISSOLVE_SHADER
				_mat.set_shader_parameter("body_height", maxf(height / base_scale, 0.6))
				_mat.set_shader_parameter("ash", 1.0 if foe else 0.0)
				_mat.set_shader_parameter("edge", ASH_EDGE if foe else LIGHT_EDGE)
				_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_mat.set_shader_parameter("dissolve", k)
		else: _pivot.scale = Vector3.ONE * maxf(1.0 - k, 0.02)
		_pivot.position.y = k * k * 0.55 if not foe else -k * 0.12
	if k >= 1.0:
		dead = true; visible = false

## True once, when the body starts to come apart (BoardView adds the motes or ash).
func fall_started() -> bool:
	return falling and _fall_t >= 0.4
