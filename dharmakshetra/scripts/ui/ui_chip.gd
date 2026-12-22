class_name UiChip
extends Button
## Trait chip: icon, count toward the next tier, tier pips.

var info := {}

func _init() -> void:
	focus_mode = FOCUS_NONE
	for s in ["normal", "hover", "pressed", "disabled", "focus"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())

func show_trait(t: Dictionary) -> void: info = t; queue_redraw()

func _draw() -> void:
	if info.is_empty(): return
	UiKit.setup()
	var tr: Dictionary = Db.TRAITS[info["id"]]; var col: Color = tr["color"]; var on: bool = info["tier"] >= 0
	draw_style_box(UiKit.box(col.darkened(0.55) if on else Color(0, 0, 0, 0.32), UiKit.GOLD if on else Color(col, 0.4), 3 if on else 2, 16), Rect2(0, 2, size.x, size.y - 4))
	var c := Vector2(32, size.y * 0.5)
	draw_circle(c, 23, col if on else Color(col, 0.28), true, -1, true)
	UiIcons.draw(self, UiIcons.TRAIT_ICON[info["id"]], c, 15, UiKit.IVORY if on else Color(UiKit.IVORY, 0.7), col.darkened(0.45))
	var goal: int = info["next"]
	var x := 58.0; var w := size.x - x - 6
	UiKit.text(self, UiKit.bold, Rect2(x, 8, w, size.y - 34), "%d/%d" % [info["count"], goal] if goal > 0 else str(info["count"]), 30, UiKit.IVORY if on else UiKit.DIM)
	var n: int = tr["tiers"].size()
	for i in n: UiIcons.draw(self, "diamond", Vector2(x + w * 0.5 + (i - (n - 1) * 0.5) * 20, size.y - 21), 7, UiKit.GOLD_HI if i <= info["tier"] else Color(UiKit.GOLD_LO, 0.55))
