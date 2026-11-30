class_name LevelPath
extends Control
## The levels of a region on a winding trail (E11-7), the first at the bottom, climbing up. It
## places the `LevelCell` children in order and draws the trail between them, gold as far as the
## player has won. Display only.

## Height between two levels.
const ROW := 84.0
const PADDING := 16.0
## How far the trail swings from the middle, as a share of the width, and how fast.
const SWING := 0.32
const TURN := 0.9
const TRAIL_WIDTH := 10.0
const DASH := 6.0

var _cells: Array[LevelCell] = []


func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_PASS
	resized.connect(_place)


## Replaces the levels, in play order.
func show_cells(cells: Array[LevelCell]) -> void:
	for cell in _cells:
		remove_child(cell)
		cell.queue_free()
	_cells = cells
	for cell in _cells:
		add_child(cell)
	custom_minimum_size.y = ROW * _cells.size() + PADDING * 2.0
	_place()


## The middle of the level at `index`, in the path.
func centre_of(index: int) -> Vector2:
	var height := ROW * _cells.size() + PADDING * 2.0
	return Vector2(size.x * (0.5 + sin(index * TURN) * SWING),
			height - PADDING - ROW * (index + 0.5))


func _place() -> void:
	for i in _cells.size():
		var cell := _cells[i]
		cell.size = cell.custom_minimum_size
		cell.position = (centre_of(i) - cell.size / 2.0).round()
	queue_redraw()


func _draw() -> void:
	for i in _cells.size() - 1:
		var from := centre_of(i)
		var to := centre_of(i + 1)
		draw_line(from, to, Color(UiPalette.OUTLINE, 0.7), TRAIL_WIDTH + 4.0)
		var won := _cells[i].stars > 0
		draw_line(from, to, UiPalette.FRAME if won else UiPalette.MUTED, TRAIL_WIDTH)
		draw_dashed_line(from, to, UiPalette.GOLD if won else UiPalette.PANEL_LIGHT, 2.0, DASH)
