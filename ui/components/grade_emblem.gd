class_name GradeEmblem
extends Control
## The emblem of an Arena grade (#845), cut from `grades.png`; whole scales only. Display only.

const STRIP := preload("res://assets/sprites/ambiance/grades.png")
## Side of one emblem in the strip, which holds them in the order of `GRADES`.
const CELL := 40
const GRADES: Array[String] = ["bronze", "silver", "gold", "platinum", "diamond", "mythic"]

var grade := ""


func _init(p_grade := "", side := float(CELL)) -> void:
	grade = p_grade
	custom_minimum_size = Vector2(side, side)
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func show_grade(p_grade: String) -> void:
	grade = p_grade
	queue_redraw()


func _draw() -> void:
	var at := GRADES.find(grade)
	if at < 0:
		return
	var side := custom_minimum_size.x
	draw_texture_rect_region(STRIP, Rect2(((size - Vector2(side, side)) / 2.0).round(),
			Vector2(side, side)), Rect2(at * CELL, 0, CELL, CELL))
