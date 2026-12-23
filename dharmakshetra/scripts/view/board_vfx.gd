class_name BoardVfx
extends Node3D
## Pooled effects: shader meshes, projectiles, particle bursts and floating numbers. Nothing is created during battle
## once the pools are warm; when a pool runs dry the oldest effect is reused.

const FX_SHADER := preload("res://scripts/view/shaders/fx.gdshader")
enum {GLOW, STAR, SHOCK, DISC, STREAK, PILLAR, BUBBLE, STUN, FLAME, WATER, CIRCLE}
const FX_MAX := 72
const LABEL_MAX := 36
const ARROW_MAX := 14
const GOLD := Color("ffc95a")
const FIRE := Color("ff7a24")
const NUMBER_COLORS := {"phys": Color("fff4e0"), "astra": Color("9fd8ff"), "burn": Color("ff9440"), "heal": Color("7dff8a"), "shield": Color("cfe2ff")}
## amount, lifetime, spread, speed min/max, gravity y, size min/max, fiery
const BURSTS := {
	"spark": [10, 0.38, 180.0, 1.6, 3.6, -5.0, 0.06, 0.13, false],
	"motes": [16, 1.15, 25.0, 0.5, 1.5, 0.5, 0.05, 0.13, false],
	"flame": [14, 0.6, 30.0, 0.5, 1.9, 1.4, 0.16, 0.34, true],
	"ash": [18, 1.2, 60.0, 0.2, 0.9, 0.35, 0.05, 0.15, false],
	"dust": [12, 0.7, 85.0, 0.7, 1.7, -0.4, 0.16, 0.36, false],
	"splash": [18, 0.65, 55.0, 1.6, 3.4, -6.5, 0.07, 0.17, false],
}

class Fx:
	var node: MeshInstance3D
	var mat: ShaderMaterial
	var kind := 0
	var t := 0.0
	var dur := 1.0
	var active := false
	var follow: Node3D
	var offset := Vector3.ZERO
	var grow := 0.0
	var size := Vector3.ONE

class Shot:
	var active := false
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var target: UnitView
	var t := 0.0
	var dur := 0.3
	var arc := 0.0
	var width := 0.2
	var streak: Fx
	var head: Fx
	var arrow: MeshInstance3D

class Num:
	var label: Label3D
	var t := 99.0
	var base := Vector3.ZERO
	var value := 0.0
	var owner_id := 0
	var kind := ""
	var crit := false
	var drift := 0.0

var camera: Camera3D
var _fx: Array[Fx] = []
var _fx_next := 0
var _shots: Array[Shot] = []
var _nums: Array[Num] = []
var _num_next := 0
var _arrows: Array[MeshInstance3D] = []
var _bursts: Dictionary = {}
var _burst_next: Dictionary = {}
var _quad := QuadMesh.new()
var _plane := PlaneMesh.new()
var _cyl := CylinderMesh.new()
var _ball := SphereMesh.new()
var _tail := QuadMesh.new()
var _rng := RandomNumberGenerator.new()

func setup(cam: Camera3D) -> void:
	camera = cam
	_quad.size = Vector2(2, 2)
	_plane.size = Vector2(2, 2)
	_cyl.top_radius = 1.0; _cyl.bottom_radius = 1.0; _cyl.height = 1.0; _cyl.cap_top = false; _cyl.cap_bottom = false; _cyl.radial_segments = 20; _cyl.rings = 1
	_ball.radius = 1.0; _ball.height = 2.0; _ball.radial_segments = 20; _ball.rings = 10
	_tail.size = Vector2(1, 1); _tail.center_offset = Vector3(0, -0.5, 0)
	for i in FX_MAX:
		var f := Fx.new()
		f.node = MeshInstance3D.new(); f.mat = ShaderMaterial.new(); f.mat.shader = FX_SHADER
		f.mat.render_priority = 3
		f.node.mesh = _quad; f.node.material_override = f.mat; f.node.visible = false; f.node.extra_cull_margin = 1.0
		f.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(f.node); _fx.append(f)
	var am := _arrow_mesh()
	for i in ARROW_MAX:
		var a := MeshInstance3D.new(); a.mesh = am; a.visible = false; a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(a); _arrows.append(a)
		_shots.append(Shot.new()); _shots.append(Shot.new())
	var font: Font = null
	if ResourceLoader.exists("res://assets/fonts/Mukta-Bold.ttf"): font = load("res://assets/fonts/Mukta-Bold.ttf")
	for i in LABEL_MAX:
		var n := Num.new(); var l := Label3D.new(); l.layers = UnitView.INFO_LAYER
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.shaded = false; l.double_sided = false
		l.font_size = 60; l.outline_size = 18; l.pixel_size = 0.0055; l.render_priority = 20; l.outline_render_priority = 19
		l.outline_modulate = Color(0.08, 0.03, 0.05, 0.9); l.visible = false; l.fixed_size = false
		if font: l.font = font
		n.label = l; add_child(l); _nums.append(n)
	_make_bursts()

func _arrow_mesh() -> ArrayMesh:
	var out := ArrayMesh.new()
	var shaft := BoxMesh.new(); shaft.size = Vector3(0.028, 0.5, 0.028)
	var tip := CylinderMesh.new(); tip.top_radius = 0.0; tip.bottom_radius = 0.055; tip.height = 0.14; tip.radial_segments = 6; tip.rings = 0
	var fl := BoxMesh.new(); fl.size = Vector3(0.11, 0.12, 0.012)
	for p: Array in [[shaft, Vector3(0, -0.25, 0), Color("6b4524")], [tip, Vector3(0, 0.05, 0), Color("ffe9b0")], [fl, Vector3(0, -0.47, 0), Color("f2efe6")]]:
		var st := SurfaceTool.new(); st.append_from(p[0], 0, Transform3D(Basis.IDENTITY, p[1])); st.commit(out)
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = p[2]
		out.surface_set_material(out.get_surface_count() - 1, m)
	return out

func _make_bursts() -> void:
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(0.45, Color(1, 1, 1, 0.8))
	var tex := GradientTexture2D.new(); tex.gradient = g; tex.fill = GradientTexture2D.FILL_RADIAL; tex.fill_from = Vector2(0.5, 0.5); tex.fill_to = Vector2(1.0, 0.5); tex.width = 48; tex.height = 48
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex; m.vertex_color_is_srgb = true; m.disable_fog = true; m.render_priority = 4; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var curve := Curve.new(); curve.add_point(Vector2(0, 0.5)); curve.add_point(Vector2(0.2, 1.0)); curve.add_point(Vector2(1, 0.0))
	var ramp := Gradient.new(); ramp.set_color(0, Color(1, 1, 1, 1)); ramp.set_color(1, Color(1, 1, 1, 0)); ramp.add_point(0.6, Color(1, 1, 1, 0.8))
	var fire := Gradient.new(); fire.set_color(0, Color(1, 1, 0.9, 0.95)); fire.set_color(1, Color(0.75, 0.2, 0.15, 0)); fire.add_point(0.45, Color(1, 0.62, 0.4, 0.8))
	for k: String in BURSTS:
		var d: Array = BURSTS[k]; var list: Array[CPUParticles3D] = []
		var q := QuadMesh.new(); q.size = Vector2.ONE; q.material = m
		for i in (10 if k == "spark" else 7):
			var p := CPUParticles3D.new()
			p.emitting = false; p.one_shot = true; p.explosiveness = 0.92 if k != "motes" and k != "ash" else 0.55
			p.amount = d[0]; p.lifetime = d[1]; p.mesh = q; p.local_coords = false; p.direction = Vector3.UP
			p.spread = d[2]; p.initial_velocity_min = d[3]; p.initial_velocity_max = d[4]; p.gravity = Vector3(0, d[5], 0)
			p.scale_amount_min = d[6] * 1.6; p.scale_amount_max = d[7] * 1.6; p.scale_amount_curve = curve; p.color_ramp = fire if d[8] else ramp
			p.lifetime_randomness = 0.35; p.damping_min = 0.6; p.damping_max = 1.4
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.2
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(p); list.append(p)
		_bursts[k] = list; _burst_next[k] = 0

func burst(kind: String, pos: Vector3, c: Color, radius := 0.2, speed := 1.0) -> void:
	var list: Array = _bursts[kind]; var i: int = _burst_next[kind]
	_burst_next[kind] = (i + 1) % list.size()
	var p: CPUParticles3D = list[i]
	p.position = pos; p.color = c.lightened(0.45) if kind == "flame" else c; p.emission_sphere_radius = radius; p.speed_scale = speed
	p.restart()

func spawn(kind: int, pos: Vector3, size: float, dur: float, c: Color, energy := 1.0, delay := 0.0, follow: Node3D = null) -> Fx:
	var f: Fx = null
	for n in FX_MAX:
		var g := _fx[(_fx_next + n) % FX_MAX]
		if not g.active: f = g; _fx_next = (_fx_next + n + 1) % FX_MAX; break
	if f == null: f = _fx[_fx_next]; _fx_next = (_fx_next + 1) % FX_MAX
	f.active = true; f.kind = kind; f.dur = maxf(dur, 0.05); f.t = -delay; f.follow = follow; f.grow = 0.0
	f.offset = pos - follow.global_position if follow else Vector3.ZERO
	match kind:
		GLOW, STAR: f.node.mesh = _quad
		PILLAR: f.node.mesh = _cyl
		BUBBLE: f.node.mesh = _ball
		STREAK: f.node.mesh = _tail
		_: f.node.mesh = _plane
	f.size = Vector3(size, size, size)
	if kind == PILLAR: f.size = Vector3(size, size * 5.0, size); f.offset.y += f.size.y * 0.5; pos.y += f.size.y * 0.5
	f.node.transform = Transform3D(Basis.from_scale(f.size), pos)
	f.mat.set_shader_parameter("kind", kind); f.mat.set_shader_parameter("color", c)
	f.mat.set_shader_parameter("energy", energy); f.mat.set_shader_parameter("t", 0.0)
	f.node.visible = delay <= 0.0
	return f

func ground(kind: int, pos: Vector3, size: float, dur: float, c: Color, energy := 1.0, delay := 0.0, follow: Node3D = null) -> Fx:
	return spawn(kind, Vector3(pos.x, 0.035 + _rng.randf() * 0.012, pos.z), size, dur, c, energy, delay, follow)

## A strip on the ground from a to b (line astras).
func strip(a: Vector3, b: Vector3, width: float, dur: float, c: Color) -> void:
	var f := ground(FLAME, a, 1.0, dur, c, 1.5)
	var d := b - a; d.y = 0.0; var l := maxf(d.length(), 0.5); d /= l
	var x := d.cross(Vector3.UP).normalized()
	f.node.transform = Transform3D(Basis(x * width, Vector3.UP, -d * l * 0.5), Vector3((a.x + b.x) * 0.5, 0.06, (a.z + b.z) * 0.5))

func shoot(from: Vector3, target: UnitView, dur: float, c: Color, arrow: bool, big := 1.0) -> void:
	var s: Shot = null
	for x in _shots:
		if not x.active: s = x; break
	if s == null: return
	s.active = true; s.from = from; s.target = target; s.to = target.center(); s.t = 0.0; s.dur = maxf(dur, 0.05)
	s.arc = from.distance_to(s.to) * (0.13 if arrow else 0.07)
	s.width = (0.09 if arrow else 0.2) * big
	s.streak = spawn(STREAK, from, 1.0, 99.0, c, 0.9 if arrow else 1.5)
	s.streak.size = Vector3(s.width, (0.8 if arrow else 1.25) * big, 1.0)
	s.head = null if arrow else spawn(GLOW, from, 0.34 * big, 99.0, c, 1.7)
	s.arrow = null
	if arrow:
		for a in _arrows:
			if not a.visible: s.arrow = a; break
	_place_shot(s, 0.0)
	if s.arrow: s.arrow.visible = true

func _place_shot(s: Shot, k: float) -> void:
	var p := s.from.lerp(s.to, k); p.y += sin(k * PI) * s.arc
	var v := s.to - s.from; v.y += cos(k * PI) * PI * s.arc
	v = v.normalized()
	var z := camera.global_position - p
	var x := v.cross(z).normalized(); z = x.cross(v)
	if s.streak.active and s.streak.kind == STREAK:
		var l := minf(s.streak.size.y, p.distance_to(s.from) + 0.05)
		s.streak.node.transform = Transform3D(Basis(x * s.width, v * l, z), p)
	if s.head and s.head.active: s.head.node.position = p
	if s.arrow: s.arrow.transform = Transform3D(Basis(x, v, z), p)

func number(who: UnitView, value: float, kind: String, crit := false) -> void:
	var oid := who.get_instance_id()
	for n in _nums:
		if n.t < 0.22 and n.owner_id == oid and n.kind == kind and n.crit == crit:
			n.value += value; n.label.text = _num_text(n); n.t = minf(n.t, 0.06)
			return
	var n := _nums[_num_next]; _num_next = (_num_next + 1) % LABEL_MAX
	n.t = 0.0; n.owner_id = oid; n.kind = kind; n.crit = crit; n.value = value
	n.drift = _rng.randf_range(-0.28, 0.28)
	n.base = who.global_position + Vector3(n.drift * 0.6, who.height * 0.82, 0.12)
	n.label.text = _num_text(n)
	n.label.modulate = GOLD if crit and kind != "heal" else NUMBER_COLORS.get(kind, Color.WHITE)
	n.label.visible = true

func shout(who: UnitView, text: String, c: Color) -> void:
	var n := _nums[_num_next]; _num_next = (_num_next + 1) % LABEL_MAX
	n.t = 0.0; n.owner_id = 0; n.kind = "shout"; n.crit = false; n.drift = 0.0
	n.base = who.global_position + Vector3(0, who.height + 0.95, 0)
	n.label.text = text; n.label.modulate = c.lightened(0.45); n.label.visible = true

func _num_text(n: Num) -> String:
	var v := str(maxi(1, roundi(n.value)))
	return "+" + v if n.kind == "heal" else (v + "!" if n.crit else v)

func tick(dt: float) -> void:
	for f in _fx:
		if not f.active: continue
		f.t += dt
		if f.t < 0.0: continue
		if f.t >= f.dur: f.active = false; f.node.visible = false; f.follow = null; continue
		f.node.visible = true
		if f.kind != STREAK: f.mat.set_shader_parameter("t", f.t / f.dur if f.dur < 90.0 else 0.0)
		if f.follow:
			if is_instance_valid(f.follow): f.node.position = f.follow.global_position + f.offset
			else: f.follow = null
	for s in _shots:
		if not s.active: continue
		s.t += dt
		if s.target and is_instance_valid(s.target) and not s.target.falling: s.to = s.target.center()
		if s.t >= s.dur: _end_shot(s)
		else: _place_shot(s, s.t / s.dur)
	for n in _nums:
		if n.t > 1.2: continue
		n.t += dt
		var life := 0.8 if n.kind != "shout" else 1.2
		if n.t >= life: n.t = 99.0; n.label.visible = false; continue
		var k := n.t / life
		n.label.position = n.base + Vector3(n.drift * k, 0.72 * (1.0 - (1.0 - k) * (1.0 - k)), 0)
		var base := 0.8 if n.kind == "shout" else (0.62 if n.kind == "burn" else (1.15 if n.crit else 0.78))
		var pop := 1.0 + 0.55 * maxf(0.0, 1.0 - n.t / 0.13)
		n.label.scale = Vector3.ONE * base * pop
		var a := clampf((1.0 - k) * 3.0, 0.0, 1.0)
		n.label.modulate.a = a; n.label.outline_modulate.a = a * 0.9

func _end_shot(s: Shot) -> void:
	s.active = false; s.target = null
	if s.streak.kind == STREAK: s.streak.active = false; s.streak.node.visible = false
	if s.head: s.head.active = false; s.head.node.visible = false
	if s.arrow: s.arrow.visible = false
	s.streak = null; s.head = null; s.arrow = null

func clear() -> void:
	for s in _shots:
		if s.active: _end_shot(s)
	for f in _fx: f.active = false; f.node.visible = false; f.follow = null
	for n in _nums: n.t = 99.0; n.label.visible = false
	for k in _bursts:
		for p: CPUParticles3D in _bursts[k]: p.emitting = false
