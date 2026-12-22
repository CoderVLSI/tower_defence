class_name UiDraw
extends Control
## Small canvas whose drawing is supplied by a callable: fn(control).

var fn: Callable

static func make(f: Callable) -> UiDraw:
	var d := UiDraw.new()
	d.fn = f
	d.mouse_filter = MOUSE_FILTER_IGNORE
	return d

static func icon(id: String, col := UiKit.IVORY, col2 := Color.TRANSPARENT) -> UiDraw:
	return make(func(c: Control) -> void: UiIcons.draw(c, id, c.size * 0.5, minf(c.size.x, c.size.y) * 0.46, col, col2))

func _draw() -> void:
	if fn.is_valid(): fn.call(self)
