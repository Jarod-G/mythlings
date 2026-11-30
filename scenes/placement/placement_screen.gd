class_name PlacementScreen
extends Control
## Placement screen (E2-2): the player puts 5 monsters on the 2×3 grid one-handed (GDD §8 Mobile).
## Front and back rows sit on two bands; a bench below holds the monsters not placed yet.
## Drag & drop (preview above the finger, snapped to the cell) or tap-tap (tap a monster, then a
## cell); Undo reverts the last move. The selected monster shows its orders panel (E2-5). Confirm hands the C1 `teams.player` units to the caller.
## Display only: the state lives in PlacementBoard, the rules in the core.

## Emitted on Confirm with the C1 `teams.player` units (5 units, one empty cell).
signal team_confirmed(team: Array[Dictionary])
## The player tapped "Retour".
signal back_requested

## Touch targets (GDD §8: ≥ 48 × 48 dp, ≥ 8 dp apart).
const CELL_SIZE := Vector2(96, 88)
const BENCH_SLOT_SIZE := Vector2(56, 56)
const GAP := 8
## Below this height the screen goes compact (E10-23): lower cells, narrow margins, no bench gap.
const FULL_HEIGHT := 660.0
const COMPACT_CELL_SIZE := Vector2(96, 64)
const COMPACT_BENCH_SLOT_SIZE := Vector2(56, 48)
const MARGIN := 16
const COMPACT_MARGIN := 8
const EXHAUSTED_TINT := Color(1, 1, 1, 0.35)

var board := PlacementBoard.new()

var _elements := {}
var _cells := {}  # Vector2i(row, col) -> PlacementSlot
var _bench: Array[PlacementSlot] = []
var _selected := -1  # roster index picked by a first tap, or -1
var _orders := OrderPanel.new()

@onready var _front_row: HBoxContainer = %FrontRow
@onready var _back_row: HBoxContainer = %BackRow
@onready var _bench_row: HBoxContainer = %BenchRow
@onready var _undo_button: Button = %UndoButton
@onready var _confirm_button: Button = %ConfirmButton


func _ready() -> void:
	%FrontLabel.text = tr("ui.placement.front")
	%BackLabel.text = tr("ui.placement.back")
	_undo_button.text = tr("ui.placement.undo")
	_confirm_button.text = tr("ui.placement.confirm")
	%BackButton.text = tr("ui.campaign.back")
	%BackButton.pressed.connect(func() -> void: back_requested.emit())
	for row_box: HBoxContainer in [_front_row, _back_row, _bench_row]:
		row_box.add_theme_constant_override("separation", GAP)
	for row in CombatLogValidator.ROWS:
		for col in CombatLogValidator.COLS:
			var cell := _make_slot(row, col, CELL_SIZE)
			(_front_row if row == 0 else _back_row).add_child(cell)
			_cells[Vector2i(row, col)] = cell
	%OrdersArea.add_child(_orders)
	_orders.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_orders.order_chosen.connect(set_order)
	_undo_button.pressed.connect(undo)
	_confirm_button.pressed.connect(confirm)
	resized.connect(_fit)
	_fit()
	_refresh()


## Starts a placement with `roster` (C1 units without a cell, e.g. {"monster_id", "level"}).
## `elements` maps monster_id -> element id, for the badges. The `exhausted` monsters (E6-11) are
## greyed on the bench and cannot be placed.
func setup(roster: Array[Dictionary], elements: Dictionary = {},
		exhausted: PackedStringArray = []) -> void:
	board = PlacementBoard.new(roster, exhausted)
	_elements = elements
	_selected = -1
	for slot in _bench:
		slot.queue_free()
	_bench.clear()
	for i in roster.size():
		var slot := _make_slot(-1, i, BENCH_SLOT_SIZE)
		_bench_row.add_child(slot)
		_bench.append(slot)
		if board.is_blocked(i):
			slot.modulate = EXHAUSTED_TINT
	var tired := range(roster.size()).any(board.is_blocked)
	%Notice.visible = tired
	%Notice.text = tr("ui.placement.exhausted") if tired else ""
	_fit()
	_refresh()


func get_cell(row: int, col: int) -> PlacementSlot:
	return _cells.get(Vector2i(row, col))


func get_bench_slot(index: int) -> PlacementSlot:
	return _bench[index]


func get_notice_text() -> String:
	return %Notice.text


func get_undo_button() -> Button:
	return _undo_button


func get_back_button() -> Button:
	return %BackButton


func get_confirm_button() -> Button:
	return _confirm_button


## Roster index picked by a first tap, or -1.
func get_selected() -> int:
	return _selected


func get_order_panel() -> OrderPanel:
	return _orders


## The grid, the bench and Confirm: what a first placement uses.
func get_play_area() -> Array[Control]:
	return [_front_row, _back_row, _bench_row, _confirm_button]


## Cancels the current selection.
func deselect() -> void:
	_selected = -1
	_refresh()


## Gives the selected monster an order; it stays selected.
func set_order(key: String, value: String) -> void:
	if _selected == -1:
		return
	board.set_order(_selected, key, value)
	_refresh()


## Tap-tap: the first tap picks a monster, the second one puts it on a cell (or back on the bench).
func tap(slot: PlacementSlot) -> void:
	if _selected == -1:
		if slot.index >= 0 and not board.is_blocked(slot.index):
			_selected = slot.index
		_refresh()
		return
	var picked := _selected
	_selected = -1
	if slot.index == picked:
		pass  # second tap on the same monster: cancel the selection
	elif slot.is_bench():
		board.remove(picked)
	else:
		board.place(picked, slot.row, slot.col)
	_refresh()


## Drag & drop: monster `index` dropped on `slot`.
func drop(slot: PlacementSlot, index: int) -> void:
	_selected = -1
	if slot.is_bench():
		board.remove(index)
	else:
		board.place(index, slot.row, slot.col)
	_refresh()


func undo() -> void:
	_selected = -1
	board.undo()
	_refresh()


func confirm() -> void:
	if board.is_complete():
		team_confirmed.emit(board.to_team())


## Everything stays on the screen, however short.
func _fit() -> void:
	if not is_node_ready():
		return
	var compact := size.y < FULL_HEIGHT
	for cell: PlacementSlot in _cells.values():
		cell.custom_minimum_size = COMPACT_CELL_SIZE if compact else CELL_SIZE
	for slot in _bench:
		slot.custom_minimum_size = COMPACT_BENCH_SLOT_SIZE if compact else BENCH_SLOT_SIZE
	$Margin/Layout/BenchGap.visible = not compact
	for side: String in ["margin_top", "margin_bottom"]:
		$Margin.add_theme_constant_override(side, COMPACT_MARGIN if compact else MARGIN)


func _make_slot(row: int, col: int, min_size: Vector2) -> PlacementSlot:
	var slot := PlacementSlot.new(row, col, min_size)
	slot.tapped.connect(tap)
	slot.dropped.connect(drop)
	return slot


func _refresh() -> void:
	if not is_node_ready():
		return
	for cell: Vector2i in _cells:
		var index := board.monster_at(cell.x, cell.y)
		_show(_cells[cell], index)
	for i in _bench.size():
		_show(_bench[i], -1 if board.is_placed(i) else i)
	_orders.visible = _selected >= 0
	if _selected >= 0:
		_orders.show_orders(board.order_of(_selected, "target"), board.order_of(_selected, "ultimate"))
	_undo_button.disabled = not board.can_undo()
	_confirm_button.disabled = not board.is_complete()


func _show(slot: PlacementSlot, index: int) -> void:
	var id := ""
	if index >= 0:
		id = board.roster[index].get("monster_id", "")
	slot.show_monster(index, _elements.get(id, ""), id)
	slot.set_selected(index >= 0 and index == _selected)
