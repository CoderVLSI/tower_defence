class_name UiPen
extends RefCounted
## Draws antialiased shapes in unit space (-1..1, y down) centred on `c` with radius `r`.

var ci: CanvasItem
var c: Vector2
var r: float

func _init(item: CanvasItem, centre: Vector2, radius: float) -> void:
	ci = item; c = centre; r = radius

func pt(p: Vector2) -> Vector2: return c + p * r

func _map(p: PackedVector2Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for v in p:
		var q := c + v * r
		if o.is_empty() or o[-1].distance_squared_to(q) > 0.02: o.append(q)
	if o.size() > 2 and o[0].distance_squared_to(o[-1]) <= 0.02: o.remove_at(o.size() - 1)
	return o

func poly(p: PackedVector2Array, col: Color) -> void:
	var q := _map(p)
	if q.size() < 3 or Geometry2D.triangulate_polygon(q).is_empty(): return
	ci.draw_colored_polygon(q, col)
	if col.a > 0.95:
		q.append(q[0])
		ci.draw_polyline(q, col, 1.2, true)

func line(p: PackedVector2Array, w: float, col: Color, round_caps := true) -> void:
	var q := _map(p)
	if q.size() < 2: return
	ci.draw_polyline(q, col, maxf(w * r, 1.2), true)
	if round_caps and w * r > 3.0:
		ci.draw_circle(q[0], w * r * 0.5, col, true, -1, true)
		ci.draw_circle(q[-1], w * r * 0.5, col, true, -1, true)

func dot(p: Vector2, rad: float, col: Color) -> void:
	ci.draw_circle(pt(p), rad * r, col, true, -1, true)

func ring(p: Vector2, rad: float, w: float, col: Color, a0 := 0.0, a1 := TAU) -> void:
	ci.draw_arc(pt(p), rad * r, a0, a1, 40, col, maxf(w * r, 1.2), true)

static func bez(p: Array, n := 14) -> PackedVector2Array:
	## Chain of cubic segments: [start, c1, c2, end, c1, c2, end ...]
	var o := PackedVector2Array([p[0]])
	var i := 0
	while i + 3 < p.size():
		for k in range(1, n + 1):
			o.append((p[i] as Vector2).bezier_interpolate(p[i + 1], p[i + 2], p[i + 3], float(k) / n))
		i += 3
	return o

## A pointed petal from `base` growing along `ang` (0 = up).
static func petal(base: Vector2, ang: float, length: float, width: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	var pts := bez([Vector2.ZERO, Vector2(width * 0.9, -length * 0.25), Vector2(width * 0.75, -length * 0.7), Vector2(0, -length),
		Vector2(-width * 0.75, -length * 0.7), Vector2(-width * 0.9, -length * 0.25), Vector2.ZERO], 10)
	for v in pts: o.append(base + v.rotated(ang))
	return o

static func mirror(p: PackedVector2Array) -> PackedVector2Array:
	## Closes a right-hand outline (top to bottom) with its left-hand reflection.
	var o := p.duplicate()
	for i in range(p.size() - 1, -1, -1):
		if absf(p[i].x) > 0.001: o.append(Vector2(-p[i].x, p[i].y))
	return o
