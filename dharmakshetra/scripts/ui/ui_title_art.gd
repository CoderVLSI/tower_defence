class_name UiTitleArt
extends Control
## Painted-in-code dusk scene behind the title: sun mandala, temple skyline, still water, lotuses.

var _t := 0.0
const HORIZON := 0.60

func _ready() -> void: mouse_filter = MOUSE_FILTER_STOP

func _process(dt: float) -> void:
	_t += dt
	queue_redraw()

static func _hash(x: float) -> float: return fposmod(sin(x * 12.9898 + 4.1) * 43758.5453, 1.0)

func _grad(y0: float, y1: float, a: Color, b: Color) -> void:
	draw_polygon([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)], [a, a, b, b])

func _draw() -> void:
	var w := size.x; var h := size.y; var hy := h * HORIZON
	_grad(0, h * 0.22, Color("120d2a"), Color("2d1640"))
	_grad(h * 0.22, h * 0.44, Color("2d1640"), Color("7a2a3c"))
	_grad(h * 0.44, hy, Color("7a2a3c"), Color("e58a3c"))
	for i in 46:   # stars
		var p := Vector2(_hash(i * 1.0) * w, _hash(i + 71.3) * h * 0.32)
		draw_circle(p, 1.2 + (i % 3) * 0.7, Color(1, 0.95, 0.8, (0.25 + 0.25 * sin(_t * 1.3 + i)) * (1.0 - p.y / (h * 0.34))), true, -1, true)
	var c := Vector2(w * 0.5, hy - 150)
	for i in 7: draw_circle(c, 420 - i * 38, Color(1.0, 0.62, 0.25, 0.045))
	for ring: Array in [[24, 336.0, 66.0, 60.0, 0.03, 0.30], [20, 266.0, 60.0, 58.0, -0.04, 0.42], [16, 204.0, 52.0, 56.0, 0.05, 0.55]]:
		for i: int in ring[0]:
			var a: float = TAU * i / ring[0] + _t * ring[4]
			var pet := UiPen.petal(c + Vector2.UP.rotated(a) * ring[1], a, ring[2], ring[3])
			draw_colored_polygon(pet.slice(0, pet.size() - 1), Color(1.0, 0.72, 0.36, ring[5] * 0.22))
			draw_polyline(pet, Color(1.0, 0.86, 0.55, ring[5]), 2.2, true)
		draw_arc(c, ring[1] - 8, 0, TAU, 90, Color(1.0, 0.86, 0.55, ring[5] * 0.8), 2, true)
	draw_circle(c, 172, Color("ffcf72"), true, -1, true)
	draw_circle(c, 158, Color("ffe6ad"), true, -1, true)
	_skyline(hy, 0.62, Color("8a3440"), 0.0)
	_skyline(hy, 1.0, Color("3a1428"), 1.0)
	_grad(hy, h, Color("8a3a40"), Color("160c24"))
	for i in 26:   # sun glitter on the water
		var k := i / 26.0; var y := hy + 12 + k * k * (h - hy) * 0.62
		var ww := (170 + 150 * k) * (0.35 + 0.65 * absf(sin(i * 2.4 + _t * 0.8)))
		draw_line(Vector2(c.x - ww, y), Vector2(c.x + ww, y), Color(1.0, 0.78, 0.45, 0.34 * (1.0 - k)), 3 + 3 * k, true)
	draw_rect(Rect2(0, hy - 3, w, 6), Color("2c0f20"))
	for l: Array in [[0.10, 0.93, 74.0, 0.0], [0.90, 0.915, 86.0, 1.7], [0.30, 0.972, 58.0, 3.0], [0.74, 0.978, 64.0, 4.4]]:
		var p := Vector2(w * l[0], h * l[1] + sin(_t * 0.9 + l[3]) * 5)
		draw_set_transform(p + Vector2(0, l[2] * 0.72), 0, Vector2(1, 0.24))
		draw_circle(Vector2.ZERO, l[2] * 1.35, Color("23402f"), true, -1, true)
		draw_set_transform(Vector2.ZERO)
		UiIcons.draw(self, "lotus", p, l[2], Color("f4a9bd"), Color("a8446c"))

func _skyline(base: float, s: float, col: Color, shift: float) -> void:
	var xs := [0.05, 0.145, 0.225, 0.775, 0.855, 0.95] if shift > 0 else [0.02, 0.10, 0.30, 0.70, 0.90, 0.98]
	var hs := [420.0, 290.0, 190.0, 190.0, 290.0, 420.0] if shift > 0 else [330.0, 460.0, 230.0, 230.0, 460.0, 330.0]
	for i in xs.size(): _shikhara(Vector2(size.x * xs[i], base), hs[i] * s, 58.0 * s * (hs[i] / 250.0), col)
	draw_rect(Rect2(0, base - 36 * s, size.x, 40 * s), col)

func _shikhara(b: Vector2, h: float, hw: float, col: Color) -> void:
	## Curved temple spire with stepped bands, amalaka disc and finial.
	var side := PackedVector2Array()
	for i in 13:
		var k := i / 12.0
		side.append(Vector2(hw * (1.0 - pow(k, 2.1) * 0.78), -h * 0.86 * k))
	var p := PackedVector2Array()
	for v in side: p.append(b + v)
	for i in range(side.size() - 1, -1, -1): p.append(b + Vector2(-side[i].x, side[i].y))
	draw_colored_polygon(p, col); draw_polyline(p, col, 1.5, true)
	for i in range(2, 12, 2): draw_line(b + Vector2(-side[i].x - 5, side[i].y), b + Vector2(side[i].x + 5, side[i].y), col.lightened(0.10), 3, true)
	for x in [-0.45, 0.0, 0.45]: draw_line(b + Vector2(hw * x, -h * 0.1), b + Vector2(hw * x * 0.28, -h * 0.84), col.lightened(0.07), 2.5, true)
	var top := b + Vector2(0, -h * 0.86)
	draw_line(top + Vector2(-hw * 0.24, -5), top + Vector2(hw * 0.24, -5), col, 14, true)
	draw_line(top, top + Vector2(0, -h * 0.17), col, 5, true)
	draw_circle(top + Vector2(0, -h * 0.07), hw * 0.11, col, true, -1, true)
