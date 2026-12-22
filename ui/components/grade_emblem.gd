class_name GradeEmblem
extends Control
## The colored diamond of an Arena grade. Display only.

const COLORS := {"bronze": Color("be7b4a"), "silver": Color("c0cbdc"), "gold": Color("feae34"),
		"platinum": Color("8fd3d0"), "diamond": Color("5fb4ff"), "mythic": Color("d77bba")}

var grade := ""


func _init(p_grade := "", side := 24.0) -> void:
	grade = p_grade
	custom_minimum_size = Vector2(side, side)
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


func show_grade(p_grade: String) -> void:
	grade = p_grade
	queue_redraw()


func _draw() -> void:
	var side := custom_minimum_size.x
	var half := side / 2.0
	var color: Color = COLORS.get(grade, UiPalette.MUTED)
	var points := PackedVector2Array([Vector2(half, 0), Vector2(side, half), Vector2(half, side),
			Vector2(0, half)])
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, UiPalette.OUTLINE, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(half, side * 0.2), Vector2(side * 0.8, half),
			Vector2(half, half)]), color.lightened(0.45))
