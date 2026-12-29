class_name HeartsRow
extends HBoxContainer
## The five pink hearts of a friendship: full, half (on the way) or empty. Never the red heart
## of the HP. Display only.

const TEXTURES := {
	"full": preload("res://assets/sprites/ambiance/heart_full.png"),
	"half": preload("res://assets/sprites/ambiance/heart_half.png"),
	"empty": preload("res://assets/sprites/ambiance/heart_empty.png"),
}
const FILL_SECONDS := 0.6

var _cells: Array[TextureRect] = []
var _kinds: Array[String] = []


func _init(heart_size := 18.0) -> void:
	add_theme_constant_override(&"separation", 3)
	for i in Friendship.HEARTS:
		var cell := TextureRect.new()
		cell.custom_minimum_size = Vector2(heart_size, heart_size)
		cell.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cell.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cell.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cell.size_flags_vertical = SIZE_SHRINK_CENTER
		add_child(cell)
		_cells.append(cell)
		_kinds.append("")
	show_hearts(0)


## `full` hearts, then a half one while the next is on its way.
func show_hearts(full: int, half := false) -> void:
	for i in _cells.size():
		_kinds[i] = "full" if i < full else ("half" if half and i == full else "empty")
		_cells[i].texture = TEXTURES[_kinds[i]]
		_cells[i].modulate = Color.WHITE


## The last full heart fades in over its empty place; at once with "Reduce motion".
func fill_new(heart: int) -> void:
	show_hearts(heart)
	if Motion.is_reduced() or heart <= 0 or not is_inside_tree():
		return
	var cell := _cells[heart - 1]
	cell.modulate.a = 0.0
	create_tween().tween_property(cell, "modulate:a", 1.0, FILL_SECONDS)


func get_full() -> int:
	return _kinds.count("full")
