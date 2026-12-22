class_name UiPanel
extends Panel
## Carved panel: dark lacquer, gold double border, scroll-and-lotus corners. Optional lintel frieze on one edge.

var frieze := 0            # 0 none, 1 along the top edge, -1 along the bottom edge
var corners := true
var accent := UiKit.GOLD

static func make(bg := UiKit.MAROON, radius := 22) -> UiPanel:
	var p := UiPanel.new()
	p.add_theme_stylebox_override("panel", UiKit.box(bg, UiKit.GOLD, 3, radius, 0.0, 22))
	return p

## Full-width band for the top and bottom of the screen.
static func band(edge: int) -> UiPanel:
	var p := UiPanel.new()
	var s := UiKit.box(UiKit.MAROON_LO, UiKit.GOLD, 0, 0, 0.0, 18)
	p.add_theme_stylebox_override("panel", s)
	p.frieze = edge
	p.corners = false
	return p

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED: queue_redraw()

func _draw() -> void:
	var w := size.x; var h := size.y
	if frieze != 0:
		# lacquer sheen, darker away from the lintel
		var a := Color(UiKit.MAROON.lightened(0.03), 1.0); var b := Color(UiKit.INDIGO, 1.0)
		if frieze < 0: var t := a; a = b; b = t
		draw_polygon([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)], [a, a, b, b])
		var e := 0.0 if frieze > 0 else h
		var d := float(frieze)
		draw_rect(Rect2(0, minf(e, e + d * 5), w, 5), UiKit.GOLD)
		draw_rect(Rect2(0, minf(e + d * 5, e + d * 22), w, 17), UiKit.STONE.darkened(0.25))
		var n := 36; var step := w / n
		for i in n:
			var cx := (i + 0.5) * step
			var pts := PackedVector2Array()
			for k in 9:
				var ang := PI * k / 8.0
				pts.append(Vector2(cx - cos(ang) * step * 0.42, e + d * (6 + sin(ang) * 13)))
			draw_colored_polygon(pts, UiKit.STONE.lightened(0.10 if i % 2 == 0 else 0.0))
			draw_polyline(pts, UiKit.GOLD_LO, 1.5, true)
		draw_line(Vector2(0, e + d * 23), Vector2(w, e + d * 23), UiKit.GOLD_LO, 2)
		return
	var c := Color(accent, 0.45)
	draw_style_box(UiKit.box(Color.TRANSPARENT, c, 1, 14), Rect2(9, 9, w - 18, h - 18))
	if not corners: return
	for sx: float in [0.0, 1.0]:
		for sy: float in [0.0, 1.0]:
			var o := Vector2(w * sx, h * sy); var f := Vector2(1 - 2 * sx, 1 - 2 * sy)
			_scroll(o, f, false); _scroll(o, f, true)
			var ctr := o + f * 21
			for i in 5:
				var pet := UiPen.petal(Vector2.ZERO, deg_to_rad(-72 + i * 36), 25 if i == 2 else 20, 7)
				var q := PackedVector2Array()
				for v in pet:
					var r := v.rotated(PI * 0.75)   # points into the panel
					q.append(ctr + Vector2(r.x * f.x, r.y * f.y) + f * 2)
				draw_colored_polygon(q.slice(0, q.size() - 1), UiKit.LOTUS.lerp(accent, 0.45) if i % 2 == 0 else accent)
			draw_circle(ctr, 5, UiKit.GOLD_HI, true, -1, true)

func _scroll(o: Vector2, f: Vector2, swap: bool) -> void:
	var p := UiPen.bez([Vector2(34, 17), Vector2(58, 14), Vector2(80, 16), Vector2(86, 24), Vector2(90, 33), Vector2(76, 36), Vector2(74, 28)], 12)
	var q := PackedVector2Array()
	for v in p:
		var u := Vector2(v.y, v.x) if swap else v
		q.append(o + Vector2(u.x * f.x, u.y * f.y))
	draw_polyline(q, accent, 2.6, true)
