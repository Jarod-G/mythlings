class_name PlacementBoard
extends RefCounted
## Display state of the placement screen (E2-2): which roster monster sits on which cell of the
## player grid, plus the undo history. It holds no game rule: the grid size and the team size come
## from the core (CombatLogValidator, contract C1), and `to_team()` hands the C1 `teams.player`
## units to the core.

## No cell: the monster is on the bench.
const BENCH := Vector2i(-1, -1)

## Roster entries: C1 units without a cell, e.g. {"monster_id": "ember_fox", "level": 1}. An entry
## given with a valid `row` and `col` starts on that cell.
var roster: Array[Dictionary] = []

var _cells: Array[Vector2i] = []  # roster index -> cell (BENCH when not placed)
var _history: Array[Array] = []  # snapshots of `_cells`, most recent last
var _blocked := PackedStringArray()  # monster ids that cannot be placed


## `blocked` monsters stay on the bench.
func _init(entries: Array[Dictionary] = [], blocked: PackedStringArray = []) -> void:
	_blocked = blocked
	roster = entries.duplicate(true)
	for i in roster.size():
		var entry := roster[i]
		var cell := Vector2i(entry.get("row", -1), entry.get("col", -1))
		entry.erase("row")
		entry.erase("col")
		var free := is_valid_cell(cell.x, cell.y) and not cell in _cells and not is_blocked(i)
		_cells.append(cell if free else BENCH)


func is_blocked(index: int) -> bool:
	return roster[index].get("monster_id", "") in _blocked


## Cell `Vector2i(row, col)` of roster monster `index`, or BENCH.
func cell_of(index: int) -> Vector2i:
	return _cells[index]


## Roster index of the monster on `row` / `col`, or -1 when the cell is empty.
func monster_at(row: int, col: int) -> int:
	return _cells.find(Vector2i(row, col))


func is_placed(index: int) -> bool:
	return _cells[index] != BENCH


func placed_count() -> int:
	return _cells.size() - _cells.count(BENCH)


## Puts monster `index` on `row` / `col`. A monster already there swaps with it (it goes back to
## the cell `index` came from, or to the bench). Returns false when nothing changes.
func place(index: int, row: int, col: int) -> bool:
	if not _is_valid_index(index) or not is_valid_cell(row, col) or is_blocked(index):
		return false
	var target := Vector2i(row, col)
	var from := _cells[index]
	if from == target:
		return false
	var other := monster_at(row, col)
	if other == -1 and from == BENCH and placed_count() >= CombatLogValidator.PLAYER_TEAM_SIZE:
		return false
	_save()
	if other != -1:
		_cells[other] = from
	_cells[index] = target
	return true


## Sends monster `index` back to the bench. Returns false when it already is there.
func remove(index: int) -> bool:
	if not _is_valid_index(index) or _cells[index] == BENCH:
		return false
	_save()
	_cells[index] = BENCH
	return true


## Puts each [{index, row, col}] monster on its cell and every other one off the grid, as one step of
## the history (Auto, E10-64). Orders are not touched.
func arrange(placements: Array[Dictionary]) -> void:
	_save()
	for i in _cells.size():
		_cells[i] = BENCH
	for entry in placements:
		if _is_valid_index(entry["index"]) and is_valid_cell(entry["row"], entry["col"]) \
				and not is_blocked(entry["index"]):
			_cells[entry["index"]] = Vector2i(entry["row"], entry["col"])


## Loads a saved team (#748): the grid holds its monsters on their cells with their orders, and no
## other. Returns the ids left out: blocked, or not in the roster.
func load_team(units: Array) -> PackedStringArray:
	var placements: Array[Dictionary] = []
	var left_out := PackedStringArray()
	for unit: Dictionary in units:
		var index := _index_of(unit["monster_id"])
		if index == -1 or is_blocked(index):
			left_out.append(unit["monster_id"])
			continue
		if unit.has("orders"):
			roster[index]["orders"] = unit["orders"].duplicate()
		else:
			roster[index].erase("orders")
		placements.append({"index": index, "row": unit["row"], "col": unit["col"]})
	arrange(placements)
	return left_out


## The placed monsters as they are saved (C3 team units): id, cell and orders.
func to_saved_units() -> Array:
	return to_team().map(func(unit: Dictionary) -> Dictionary:
		var saved := {"monster_id": unit["monster_id"], "row": unit["row"], "col": unit["col"]}
		if unit.has("orders"):
			saved["orders"] = unit["orders"]
		return saved)


func _index_of(monster_id: String) -> int:
	for i in roster.size():
		if roster[i].get("monster_id", "") == monster_id:
			return i
	return -1


## Reverts the last `place` or `remove`. Returns false when there is nothing to undo.
func undo() -> bool:
	if _history.is_empty():
		return false
	var snapshot: Array = _history.pop_back()
	_cells.assign(snapshot)
	return true


func can_undo() -> bool:
	return not _history.is_empty()


## The C1 order `key` ("target" or "ultimate") of monster `index`, its default when unset.
func order_of(index: int, key: String) -> String:
	var orders: Dictionary = roster[index].get("orders", {})
	return orders.get(key, _order_choices(key)[0])


## Sets one pre-combat order of monster `index`. Orders are not part of the undo history.
## Returns false for a value contract C1 does not allow.
func set_order(index: int, key: String, value: String) -> bool:
	if not _is_valid_index(index) or not value in _order_choices(key):
		return false
	var orders: Dictionary = roster[index].get("orders", {}).duplicate()
	orders[key] = value
	roster[index]["orders"] = orders
	return true


## True when the team has its full size (contract C1: exactly 5 units, one empty cell).
func is_complete() -> bool:
	return placed_count() == CombatLogValidator.PLAYER_TEAM_SIZE


## The placed monsters as C1 `teams.player` units, in roster order: each roster entry with its
## `row` and `col`.
func to_team() -> Array[Dictionary]:
	var team: Array[Dictionary] = []
	for i in roster.size():
		if _cells[i] == BENCH:
			continue
		var unit := roster[i].duplicate(true)
		unit["row"] = _cells[i].x
		unit["col"] = _cells[i].y
		team.append(unit)
	return team


static func is_valid_cell(row: int, col: int) -> bool:
	return row >= 0 and row < CombatLogValidator.ROWS and col >= 0 and col < CombatLogValidator.COLS


func _is_valid_index(index: int) -> bool:
	return index >= 0 and index < _cells.size()


## Allowed values of order `key` (C1 §2), the default first.
static func _order_choices(key: String) -> Array:
	match key:
		"target":
			return CombatLogValidator.TARGET_ORDERS
		"ultimate":
			return CombatLogValidator.ULTIMATE_ORDERS
	return []


func _save() -> void:
	_history.append(_cells.duplicate())
