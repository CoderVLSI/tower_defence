class_name UiIcons
extends RefCounted
## Every symbol of the interface, drawn in code. Deities are honoured by abstract emblems only, never by figures.

const BLESSING_ICON := {"ganesha": "modak", "lakshmi": "lotus", "saraswati": "veena", "hanuman": "gada", "durga": "lion",
	"shiva": "trident", "vishnu": "conch", "surya": "sun", "vayu": "wind", "kartikeya": "feather"}
const ASTRA_ICON := {"brahmastra": "blaze", "pashupatastra": "trident", "narayanastra": "volley", "varunastra": "wave",
	"vayavyastra": "wind", "sammohanastra": "moon", "prajnastra": "lamp", "garudastra": "wings"}
const ITEM_ICON := {"kavacha": "armour", "gandiva": "bow", "gada": "mace", "mani": "gem", "tunira": "quiver", "khadga": "sword",
	"kamandalu": "pot", "keyura": "armlet", "taladhvaja": "banner", "sanjivani": "leaf"}
const TRAIT_ICON := {"pandava": "wheel", "kuru": "parasol", "vana": "leaf", "vanara": "mountain", "yoddha": "sword",
	"dhanurdhara": "bow", "gadadhara": "mace", "astradhari": "astra"}

static func v(x: float, y: float) -> Vector2: return Vector2(x, y)

static func draw(ci: CanvasItem, icon: String, centre: Vector2, radius: float, col := UiKit.IVORY, col2 := Color.TRANSPARENT) -> void:
	var p := UiPen.new(ci, centre, radius)
	if col2.a == 0.0: col2 = col.darkened(0.35)
	match icon:
		"lotus": _lotus(p, col, col2)
		"modak": _modak(p, col, col2)
		"veena": _veena(p, col, col2)
		"gada", "mace": _mace(p, col, col2)
		"lion": _lion(p, col, col2)
		"trident": _trident(p, col)
		"conch": _conch(p, col, col2)
		"sun": _sun(p, col, col2)
		"wind": _wind(p, col)
		"feather": _feather(p, col, col2)
		"wheel": _wheel(p, col)
		"parasol": _parasol(p, col, col2)
		"leaf": _leaf(p, col, col2)
		"mountain": _mountain(p, col, col2)
		"sword": _sword(p, col, col2)
		"bow": _bow(p, col)
		"astra": _astra(p, col, col2)
		"blaze": _blaze(p, col, col2)
		"volley": _volley(p, col, col2)
		"wave": _wave(p, col, col2)
		"moon": _moon(p, col, col2)
		"lamp": _lamp(p, col, col2)
		"wings": _wings(p, col, col2)
		"armour": _armour(p, col, col2)
		"gem": _gem(p, col, col2)
		"quiver": _quiver(p, col, col2)
		"pot": _pot(p, col, col2)
		"armlet": _armlet(p, col, col2)
		"banner": _banner(p, col, col2)
		"coin": _coin(p)
		"flame": _flame(p)
		"lock", "unlock": _lock(p, col, icon == "lock")
		"reroll": _reroll(p, col)
		"xp": _xp(p, col)
		"menu":
			for y in [-0.5, 0.0, 0.5]: p.line([v(-0.62, y), v(0.62, y)], 0.17, col)
		"sound", "muted": _sound(p, col, icon == "sound")
		"star": _star(p, col)
		"heroes": _heroes(p, col)
		"hourglass": _hourglass(p, col)
		"heart": p.poly(UiPen.mirror(UiPen.bez([v(0, -0.45), v(0.25, -0.95), v(0.95, -0.75), v(0.85, -0.1), v(0.75, 0.35), v(0.3, 0.6), v(0, 0.85)])), col)
		"diamond": p.poly([v(0, -1), v(0.8, 0), v(0, 1), v(-0.8, 0)], col)

## An arrow falling out of a crown of fire.
static func _blaze(p: UiPen, col: Color, col2: Color) -> void:
	for i in 7:
		var a := (i - 3) * 0.42
		p.poly(UiPen.petal(v(0, 0.30), a, 1.28 - absf(a) * 0.30, 0.20), col2.lerp(col, 0.15 if i % 2 == 0 else 0.5))
	p.line([v(0, -0.62), v(0, 0.55)], 0.13, UiKit.IVORY)
	p.poly([v(-0.30, 0.42), v(0.30, 0.42), v(0, 0.98)], UiKit.IVORY)

## Arrows raining down.
static func _volley(p: UiPen, col: Color, col2: Color) -> void:
	for a: Array in [[-0.62, -0.30, col2], [0.62, -0.30, col2], [-0.32, 0.02, col], [0.32, 0.02, col], [0.0, 0.34, UiKit.IVORY]]:
		var x: float = a[0]; var y: float = a[1]; var c: Color = a[2]
		p.line([v(x, y - 0.62), v(x, y + 0.36)], 0.09, c)
		p.poly([v(x - 0.17, y + 0.28), v(x + 0.17, y + 0.28), v(x, y + 0.64)], c)
		for s in [-1.0, 1.0]: p.line([v(x, y - 0.44), v(x + 0.14 * s, y - 0.62)], 0.06, c)

static func _wave(p: UiPen, col: Color, col2: Color) -> void:
	p.poly(UiPen.bez([v(-0.98, 0.62), v(-0.80, -0.30), v(-0.30, -0.85), v(0.28, -0.74), v(0.78, -0.62), v(0.92, -0.18), v(0.62, 0.02), v(0.66, -0.26), v(0.36, -0.42), v(0.12, -0.24),
		v(-0.16, 0.0), v(0.02, 0.44), v(0.98, 0.62)]), col)
	for y in [0.0, 0.26]: p.line(UiPen.bez([v(-0.94, 0.70 + y), v(-0.62, 0.52 + y), v(-0.40, 0.88 + y), v(-0.04, 0.70 + y), v(0.30, 0.52 + y), v(0.56, 0.88 + y), v(0.94, 0.70 + y)]), 0.09, col2.lerp(col, 0.4))
	for d: Vector2 in [v(0.90, -0.52), v(0.70, -0.86)]: p.dot(d, 0.08, col)

static func _moon(p: UiPen, col: Color, _col2: Color) -> void:
	p.poly(UiPen.bez([v(0.18, -0.90), v(-0.50, -0.86), v(-0.92, -0.42), v(-0.88, 0.10), v(-0.84, 0.62), v(-0.34, 0.94), v(0.16, 0.88), v(0.46, 0.84), v(0.68, 0.66), v(0.80, 0.44),
		v(0.30, 0.56), v(-0.22, 0.34), v(-0.28, -0.16), v(-0.32, -0.52), v(-0.12, -0.78), v(0.18, -0.90)]), col)
	for s: Array in [[0.38, -0.20, 0.26], [0.78, -0.56, 0.17], [0.76, 0.08, 0.13]]:
		var o := PackedVector2Array()
		for i in 8: o.append(v(s[0], s[1]) + Vector2.from_angle(TAU * i / 8 - PI / 2) * float(s[2]) * (1.0 if i % 2 == 0 else 0.36))
		p.poly(o, UiKit.IVORY)

static func _lamp(p: UiPen, col: Color, col2: Color) -> void:
	for i in 5: p.line([v(0, -0.28) + Vector2.from_angle(-PI / 2 + (i - 2) * 0.62) * 0.66, v(0, -0.28) + Vector2.from_angle(-PI / 2 + (i - 2) * 0.62) * 0.84], 0.07, col)
	p.poly(UiPen.mirror(UiPen.bez([v(0, -0.80), v(0.10, -0.52), v(0.34, -0.34), v(0.30, -0.02), v(0.26, 0.18), v(0.12, 0.24), v(0, 0.24)])), UiKit.IVORY)
	p.poly(UiPen.mirror(UiPen.bez([v(0, 0.22), v(0.40, 0.30), v(0.66, 0.22), v(0.92, 0.06), v(0.86, 0.58), v(0.46, 0.82), v(0, 0.82)])), col)
	p.line([v(-0.36, 0.92), v(0.36, 0.92)], 0.12, col2.lerp(col, 0.4))

static func _wings(p: UiPen, col: Color, col2: Color) -> void:
	for s in [-1.0, 1.0]:
		for i in 6:
			var t := i / 5.0
			p.poly(UiPen.petal(v(0.10 * s, 0.34 - t * 0.34), s * (2.05 - t * 1.32), 0.62 + 0.42 * sin(t * PI * 0.62 + 0.35), 0.17), col.lerp(col2, 0.45 * (i % 2)))
	p.poly(UiPen.mirror(UiPen.bez([v(0, -0.62), v(0.22, -0.40), v(0.22, 0.10), v(0.14, 0.40), v(0.10, 0.60), v(0.06, 0.74), v(0, 0.86)])), UiKit.IVORY)

static func _armour(p: UiPen, col: Color, col2: Color) -> void:
	p.poly(UiPen.mirror(UiPen.bez([v(0, -0.44), v(0.20, -0.46), v(0.34, -0.62), v(0.40, -0.84), v(0.62, -0.80), v(0.82, -0.66), v(0.88, -0.46), v(0.60, -0.10), v(0.62, 0.40), v(0.60, 0.84), v(0.30, 0.94), v(0, 0.96)])), col)
	p.line([v(0, -0.40), v(0, 0.92)], 0.07, col2)
	for y in [0.02, 0.32, 0.62]: p.line(UiPen.bez([v(-0.56, y), v(-0.2, y + 0.16), v(0.2, y + 0.16), v(0.56, y)]), 0.07, col2)
	p.dot(v(0, -0.12), 0.13, UiKit.IVORY)

static func _gem(p: UiPen, col: Color, col2: Color) -> void:
	p.poly([v(-0.55, -0.62), v(0.55, -0.62), v(0.95, -0.12), v(0, 0.92), v(-0.95, -0.12)], col)
	p.poly([v(-0.40, -0.12), v(0.40, -0.12), v(0, 0.92)], col.lerp(UiKit.IVORY, 0.45))
	for l: Array in [[v(-0.95, -0.12), v(0.95, -0.12)], [v(-0.55, -0.62), v(-0.40, -0.12)], [v(0.55, -0.62), v(0.40, -0.12)], [v(-0.40, -0.12), v(0, 0.92)], [v(0.40, -0.12), v(0, 0.92)]]: p.line(l, 0.06, col2)

static func _quiver(p: UiPen, col: Color, col2: Color) -> void:
	for x in [-0.24, 0.0, 0.24]:
		p.line([v(x * 1.5, -0.86), v(x, -0.1)], 0.07, UiKit.IVORY)
		p.poly([v(x * 1.5 - 0.10, -0.94), v(x * 1.5 + 0.10, -0.94), v(x * 1.4 + 0.08, -0.56), v(x * 1.4 - 0.08, -0.56)], UiKit.IVORY)
	p.poly([v(-0.46, -0.34), v(0.46, -0.34), v(0.30, 0.92), v(-0.30, 0.92)], col)
	for y in [-0.24, 0.72]: p.line([v(-0.42 if y < 0 else -0.30, y), v(0.42 if y < 0 else 0.30, y)], 0.12, col2)

static func _pot(p: UiPen, col: Color, col2: Color) -> void:
	p.line(UiPen.bez([v(-0.52, -0.30), v(-0.50, -1.10), v(0.50, -1.10), v(0.52, -0.30)]), 0.09, col2)
	p.poly(UiPen.mirror(UiPen.bez([v(0, -0.42), v(0.26, -0.42), v(0.26, -0.20), v(0.30, -0.14), v(0.98, 0.10), v(0.86, 0.92), v(0, 0.92)])), col)
	p.line([v(-0.32, -0.42), v(0.32, -0.42)], 0.12, col2)
	p.line(UiPen.bez([v(-0.66, 0.30), v(-0.2, 0.46), v(0.2, 0.46), v(0.66, 0.30)]), 0.07, col2)

static func _armlet(p: UiPen, col: Color, col2: Color) -> void:
	for r: Array in [[0.80, 0.26, col], [0.80, 0.07, col2]]:
		var pts := PackedVector2Array()
		for i in 33: pts.append(v(0, 0.12) + Vector2.from_angle(TAU * i / 32) * float(r[0]) * v(1, 0.82))
		p.line(pts, r[1], r[2])
	p.poly([v(0, -0.98), v(0.30, -0.56), v(0, -0.14), v(-0.30, -0.56)], UiKit.IVORY)
	for x in [-0.48, 0.48]: p.dot(v(x, -0.46), 0.13, UiKit.IVORY)

static func _banner(p: UiPen, col: Color, col2: Color) -> void:
	p.line([v(-0.62, -0.96), v(-0.62, 0.98)], 0.11, col2)
	p.poly([v(-0.58, -0.88), v(0.92, -0.70), v(0.58, -0.22), v(0.92, 0.30), v(-0.58, 0.18)], col)
	p.line([v(0.0, -0.22), v(0.0, 0.10)], 0.09, UiKit.IVORY)
	for a in [-1.25, -0.6, 0.0, 0.6, 1.25]: p.poly(UiPen.petal(v(0, -0.22), a, 0.42, 0.09), UiKit.IVORY)

static func _lotus(p: UiPen, col: Color, col2: Color) -> void:
	var b := v(0, 0.62)
	for a in [1.25, 0.85]:
		for s in [-1.0, 1.0]: p.poly(UiPen.petal(b, a * s, 1.02, 0.30), col2 if a > 1.0 else col.lerp(col2, 0.5))
	for s in [-1.0, 1.0]: p.poly(UiPen.petal(b, 0.44 * s, 1.24, 0.34), col.lerp(col2, 0.22))
	p.poly(UiPen.petal(b, 0.0, 1.42, 0.36), col)
	p.line(UiPen.bez([v(-0.62, 0.80), v(-0.2, 0.95), v(0.2, 0.95), v(0.62, 0.80)]), 0.07, col)

static func _modak(p: UiPen, col: Color, col2: Color) -> void:
	p.poly(UiPen.mirror(UiPen.bez([v(0, -0.95), v(0.10, -0.55), v(0.95, -0.2), v(0.88, 0.32), v(0.8, 0.78), v(0.3, 0.80), v(0, 0.80)])), col)
	for x in [0.0, 0.34, -0.34, 0.62, -0.62]:
		p.line(UiPen.bez([v(x * 0.12, -0.62), v(x * 0.5, -0.35), v(x * 1.15, 0.0), v(x, 0.64)]), 0.055, col2)

static func _veena(p: UiPen, col: Color, col2: Color) -> void:
	p.line([v(-0.62, 0.52), v(0.70, -0.62)], 0.13, col)
	p.line(UiPen.bez([v(0.70, -0.62), v(0.98, -0.86), v(0.98, -0.38), v(0.72, -0.44)]), 0.09, col)
	p.dot(v(-0.52, 0.42), 0.42, col)
	p.dot(v(0.34, 0.02), 0.26, col)
	p.dot(v(-0.52, 0.42), 0.12, col2)
	p.dot(v(0.34, 0.02), 0.08, col2)
	for o in [-0.045, 0.045]: p.line([v(-0.55 + o, 0.40 + o), v(0.62 + o, -0.60 + o)], 0.022, col2, false)
	for i in 5: p.line([v(-0.02 + i * 0.13 - 0.07, -0.09 - i * 0.112), v(-0.02 + i * 0.13 + 0.07, 0.05 - i * 0.112)], 0.035, col2, false)

static func _mace(p: UiPen, col: Color, col2: Color) -> void:
	p.line([v(-0.72, 0.72), v(0.12, -0.12)], 0.17, col)
	p.dot(v(-0.74, 0.74), 0.15, col)
	p.dot(v(0.34, -0.34), 0.47, col)
	p.line([v(0.62, -0.62), v(0.84, -0.84)], 0.13, col)
	p.line([v(-0.10, -0.14), v(0.14, 0.10)], 0.10, col2)
	for o in [-0.26, 0.0, 0.26]:
		var d := v(1, -1).normalized(); var n := v(1, 1).normalized()
		var m: Vector2 = v(0.34, -0.34) + n * o
		var h := sqrt(maxf(0.0, 0.40 * 0.40 - o * o))
		p.line(UiPen.bez([m - d * h, m - d * h * 0.3 + n * o * 0.4, m + d * h * 0.3 + n * o * 0.4, m + d * h]), 0.055, col2)

static func _lion(p: UiPen, col: Color, col2: Color) -> void:
	## Abstract mane mark: a sunburst of tufts round a calm shield-shaped mask.
	for i in 14: p.poly(UiPen.petal(Vector2.ZERO, TAU * i / 14.0, 0.98, 0.20), col if i % 2 == 0 else col.lerp(col2, 0.45))
	p.poly(UiPen.mirror(UiPen.bez([v(0, -0.46), v(0.5, -0.50), v(0.50, 0.02), v(0.30, 0.22), v(0.22, 0.44), v(0.1, 0.52), v(0, 0.52)])), col2)
	for s in [-1.0, 1.0]:
		p.line(UiPen.bez([v(0.12 * s, -0.06), v(0.2 * s, -0.16), v(0.3 * s, -0.16), v(0.36 * s, -0.10)]), 0.07, col)
		p.line(UiPen.bez([v(0, 0.30), v(0.06 * s, 0.38), v(0.14 * s, 0.38), v(0.2 * s, 0.30)]), 0.05, col)
	p.poly([v(-0.11, 0.12), v(0.11, 0.12), v(0, 0.27)], col)

static func _trident(p: UiPen, col: Color) -> void:
	p.line([v(0, -0.5), v(0, 0.95)], 0.12, col)
	p.poly(UiPen.petal(v(0, -0.30), 0.0, 0.70, 0.17), col)
	for s in [-1.0, 1.0]:
		p.line(UiPen.bez([v(0, 0.06), v(0.50 * s, 0.10), v(0.66 * s, -0.22), v(0.52 * s, -0.56)]), 0.12, col)
		p.poly([v(0.52 * s, -0.95), v(0.68 * s, -0.50), v(0.38 * s, -0.50)], col)
	p.line([v(-0.2, 0.24), v(0.2, 0.24)], 0.09, col)

static func _conch(p: UiPen, col: Color, col2: Color) -> void:
	p.poly(UiPen.bez([v(-0.10, -0.95), v(0.10, -0.80), v(0.72, -0.62), v(0.74, -0.10), v(0.74, 0.35), v(0.30, 0.55), v(0.14, 0.98),
		v(-0.10, 0.62), v(-0.66, 0.30), v(-0.66, -0.20), v(-0.64, -0.62), v(-0.22, -0.74), v(-0.10, -0.95)]), col)
	p.poly(UiPen.bez([v(0.20, -0.28), v(0.62, -0.22), v(0.52, 0.28), v(0.14, 0.72), v(0.06, 0.30), v(0.02, -0.10), v(0.20, -0.28)]), col2)
	for y in [0.0, 0.17, 0.34]: p.line(UiPen.bez([v(-0.54 + y * 0.42, -0.36 - y), v(-0.2, -0.60 - y * 0.8), v(0.2, -0.56 - y * 0.8), v(0.56 - y * 0.6, -0.36 - y)]), 0.055, col2)

static func _sun(p: UiPen, col: Color, col2: Color) -> void:
	for i in 16: p.poly(UiPen.petal(Vector2.from_angle(TAU * i / 16.0 - PI / 2) * 0.44, TAU * i / 16.0, 0.54 if i % 2 == 0 else 0.38, 0.10), col if i % 2 == 0 else col.lerp(col2, 0.4))
	p.dot(Vector2.ZERO, 0.46, col)
	p.ring(Vector2.ZERO, 0.32, 0.05, col2)

static func _wind(p: UiPen, col: Color) -> void:
	p.line(UiPen.bez([v(-0.9, -0.22), v(-0.3, -0.42), v(0.1, -0.02), v(0.48, -0.26), v(0.80, -0.50), v(0.52, -0.92), v(0.26, -0.70), v(0.12, -0.52), v(0.30, -0.40), v(0.40, -0.52)], 18), 0.12, col)
	p.line(UiPen.bez([v(-0.72, 0.16), v(-0.2, -0.04), v(0.3, 0.30), v(0.66, 0.10), v(1.0, -0.12), v(1.02, 0.44), v(0.72, 0.42), v(0.58, 0.40), v(0.62, 0.26), v(0.72, 0.28)], 18), 0.12, col)
	p.line(UiPen.bez([v(-0.82, 0.52), v(-0.4, 0.34), v(-0.1, 0.66), v(0.16, 0.56), v(0.46, 0.46), v(0.44, 0.94), v(0.16, 0.88), v(0.04, 0.84), v(0.06, 0.74), v(0.14, 0.74)], 18), 0.12, col)

static func _feather(p: UiPen, col: Color, col2: Color) -> void:
	p.line(UiPen.bez([v(-0.48, 0.98), v(-0.30, 0.6), v(0.02, 0.4), v(0.08, 0.0)]), 0.07, col)
	for i in 6:
		var t := i / 5.0; var b := v(-0.40, 0.84).lerp(v(0.02, 0.28), t)
		for s in [-1.0, 1.0]: p.line(UiPen.bez([b, b + v(0.16 * s, -0.08), b + v(0.28 * s, -0.16), b + v(0.36 * s, -0.32)]), 0.045, col.lerp(col2, 0.4))
	p.poly(UiPen.petal(v(0.04, 0.42), 0.16, 1.38, 0.62), col)
	p.dot(v(0.12, -0.26), 0.36, col2)
	p.dot(v(0.12, -0.22), 0.25, Color("2a5fc0"))
	p.dot(v(0.12, -0.18), 0.13, Color("17224f"))

static func _wheel(p: UiPen, col: Color) -> void:
	p.ring(Vector2.ZERO, 0.80, 0.17, col)
	for i in 8: p.line([Vector2.from_angle(TAU * i / 8) * 0.2, Vector2.from_angle(TAU * i / 8) * 0.76], 0.09, col, false)
	p.dot(Vector2.ZERO, 0.22, col)

static func _parasol(p: UiPen, col: Color, col2: Color) -> void:
	p.line([v(0, -0.2), v(0, 0.95)], 0.12, col)
	p.poly(UiPen.bez([v(-0.95, 0.10), v(-0.85, -0.55), v(-0.4, -0.78), v(0, -0.78), v(0.4, -0.78), v(0.85, -0.55), v(0.95, 0.10), v(0.80, -0.06), v(0.52, -0.06), v(0.36, 0.10),
		v(0.22, -0.04), v(-0.22, -0.04), v(-0.36, 0.10), v(-0.52, -0.06), v(-0.80, -0.06), v(-0.95, 0.10)]), col)
	p.dot(v(0, -0.88), 0.11, col)
	for s in [-1.0, 1.0]: p.line(UiPen.bez([v(0.08 * s, -0.72), v(0.28 * s, -0.55), v(0.34 * s, -0.3), v(0.36 * s, 0.0)]), 0.05, col2, false)

static func _leaf(p: UiPen, col: Color, col2: Color) -> void:
	p.poly(UiPen.mirror(UiPen.bez([v(0, -0.98), v(0.12, -0.62), v(0.92, -0.42), v(0.82, 0.10), v(0.72, 0.52), v(0.2, 0.55), v(0, 0.46)])), col)
	p.line([v(0, -0.66), v(0, 0.98)], 0.09, col2)
	for y in [-0.25, 0.08]:
		for s in [-1.0, 1.0]: p.line([v(0, y + 0.16), v(0.46 * s, y - 0.10)], 0.055, col2)
	p.line([v(0, 0.46), v(0, 0.98)], 0.10, col)

static func _mountain(p: UiPen, col: Color, col2: Color) -> void:
	p.poly([v(-0.98, 0.70), v(-0.45, -0.22), v(-0.22, 0.05), v(0.18, -0.80), v(0.98, 0.70)], col)
	p.poly([v(0.18, -0.80), v(0.45, -0.26), v(0.26, -0.36), v(0.16, -0.18), v(0.04, -0.34), v(-0.06, -0.28)], col2)

static func _sword(p: UiPen, col: Color, col2: Color) -> void:
	p.poly(UiPen.bez([v(-0.42, 0.28), v(0.05, -0.15), v(0.50, -0.45), v(0.92, -0.94), v(0.90, -0.30), v(0.45, 0.10), v(-0.24, 0.46), v(-0.30, 0.40), v(-0.36, 0.34), v(-0.42, 0.28)]), col)
	p.line([v(-0.56, 0.12), v(-0.12, 0.58)], 0.13, col)
	p.line([v(-0.36, 0.38), v(-0.70, 0.72)], 0.13, col2)
	p.dot(v(-0.76, 0.78), 0.14, col)

static func _bow(p: UiPen, col: Color) -> void:
	p.line(UiPen.bez([v(-0.62, -0.92), v(-0.30, -0.86), v(-0.36, -0.60), v(0.10, -0.48), v(0.62, -0.28), v(0.62, 0.28), v(0.10, 0.48), v(-0.36, 0.60), v(-0.30, 0.86), v(-0.62, 0.92)]), 0.13, col)
	p.line([v(-0.52, -0.84), v(-0.62, 0.0), v(-0.52, 0.84)], 0.045, col, false)
	p.line([v(-0.86, 0), v(0.78, 0)], 0.09, col)
	p.poly([v(0.98, 0), v(0.62, -0.17), v(0.62, 0.17)], col)

static func _astra(p: UiPen, col: Color, col2: Color) -> void:
	for i in 8: p.poly(UiPen.petal(Vector2.ZERO, TAU * i / 8.0, 0.98 if i % 2 == 0 else 0.62, 0.20 if i % 2 == 0 else 0.16), col if i % 2 == 0 else col.lerp(col2, 0.5))
	p.dot(Vector2.ZERO, 0.20, col2)

static func _coin(p: UiPen) -> void:
	p.dot(Vector2.ZERO, 0.95, Color("9a6420"))
	p.dot(v(0, -0.05), 0.88, Color("f2bf4a"))
	p.ring(v(0, -0.05), 0.68, 0.08, Color("b97c26"))
	for i in 6: p.poly(UiPen.petal(v(0, -0.05), TAU * i / 6.0, 0.50, 0.17), Color("b97c26"))

static func _flame(p: UiPen) -> void:
	p.poly(UiPen.bez([v(0.04, -1.0), v(0.20, -0.55), v(0.62, -0.38), v(0.50, 0.10), v(0.42, 0.42), v(-0.42, 0.42), v(-0.50, 0.08), v(-0.56, -0.32), v(-0.08, -0.50), v(0.04, -1.0)]), Color("ff9a3c"))
	p.poly(UiPen.bez([v(0.02, -0.55), v(0.12, -0.3), v(0.32, -0.2), v(0.26, 0.10), v(0.2, 0.32), v(-0.2, 0.32), v(-0.26, 0.10), v(-0.28, -0.16), v(-0.04, -0.3), v(0.02, -0.55)]), Color("fff0b0"))
	p.poly(UiPen.bez([v(-0.92, 0.30), v(-0.4, 0.44), v(0.4, 0.44), v(0.92, 0.30), v(0.78, 0.76), v(0.42, 0.86), v(0, 0.86), v(-0.42, 0.86), v(-0.78, 0.76), v(-0.92, 0.30)]), Color("c98635"))

static func _lock(p: UiPen, col: Color, shut: bool) -> void:
	var o := v(0, 0) if shut else v(0.0, -0.12)
	p.ring(v(0, -0.22) + o, 0.40, 0.15, col, PI, TAU)
	p.line([v(-0.40, -0.22) + o, v(-0.40, 0.05)], 0.15, col, false)
	if shut: p.line([v(0.40, -0.22), v(0.40, 0.05)], 0.15, col, false)
	p.poly([v(-0.64, -0.02), v(0.64, -0.02), v(0.64, 0.80), v(-0.64, 0.80)], col)
	p.dot(v(0, 0.32), 0.13, UiKit.MAROON_LO)
	p.line([v(0, 0.32), v(0, 0.56)], 0.10, UiKit.MAROON_LO)

static func _reroll(p: UiPen, col: Color) -> void:
	for s in [0.0, PI]:
		p.ring(Vector2.ZERO, 0.66, 0.17, col, s + 0.35, s + PI - 0.45)
		var a: float = s + 0.18; var m := Vector2.from_angle(a) * 0.66; var t := Vector2.from_angle(a - PI / 2)
		p.poly([m + t * 0.30, m - t * 0.20 + Vector2.from_angle(a) * 0.32, m - t * 0.20 - Vector2.from_angle(a) * 0.32], col)

static func _xp(p: UiPen, col: Color) -> void:
	for y in [-0.42, 0.12, 0.66]: p.line([v(-0.62, y + 0.18), v(0, y - 0.34), v(0.62, y + 0.18)], 0.19, col)

static func _sound(p: UiPen, col: Color, on: bool) -> void:
	p.poly([v(-0.80, -0.26), v(-0.42, -0.26), v(0.04, -0.68), v(0.04, 0.68), v(-0.42, 0.26), v(-0.80, 0.26)], col)
	if on:
		for a in [0.34, 0.66]: p.ring(v(0.10, 0), a, 0.12, col, -0.85, 0.85)
	else:
		p.line([v(0.32, -0.28), v(0.84, 0.28)], 0.13, col); p.line([v(0.84, -0.28), v(0.32, 0.28)], 0.13, col)

static func _star(p: UiPen, col: Color) -> void:
	var o := PackedVector2Array()
	for i in 10: o.append(Vector2.from_angle(-PI / 2 + TAU * i / 10) * (1.0 if i % 2 == 0 else 0.46))
	p.poly(o, col)

static func _heroes(p: UiPen, col: Color) -> void:
	p.poly(UiPen.mirror(UiPen.bez([v(0, -0.95), v(0.3, -0.7), v(0.6, -0.66), v(0.80, -0.66), v(0.86, 0.1), v(0.5, 0.7), v(0, 0.95)])), col)
	p.ring(v(0, -0.08), 0.34, 0.12, UiKit.MAROON_LO)
	p.dot(v(0, -0.08), 0.13, UiKit.MAROON_LO)

static func _hourglass(p: UiPen, col: Color) -> void:
	p.poly([v(-0.55, -0.72), v(0.55, -0.72), v(0.06, 0), v(0.55, 0.72), v(-0.55, 0.72), v(-0.06, 0)], col)
	for y in [-0.82, 0.82]: p.line([v(-0.66, y), v(0.66, y)], 0.16, col)
