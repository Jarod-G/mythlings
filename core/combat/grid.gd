class_name Grid
extends RefCounted
## The 2×3 grid of one side and its targeting rules (GDD §5). Pure functions over cells.
##
## A cell is `Vector2i(col, row)`: `col` 0..2 from left to right as seen by the player (columns
## face each other across the sides, contract C1 §1), `row` 0 = front, 1 = back.
## Protection, "closest", the area shapes and the Stalker default target are human decisions
## posted on #8. Every rule is deterministic: no randomness is needed here.

const ROWS := 2
const COLS := 3
const FRONT := 0
const BACK := 1
const PLAYER_TEAM_SIZE := 5
const NONE := Vector2i(-1, -1)

## Area shapes of contract C2 §2.
const SHAPES: Array[String] = ["single", "line", "column", "cross", "adjacent", "all", "self"]


static func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < COLS and cell.y >= 0 and cell.y < ROWS


## Every cell of a side, front row first, then left to right.
static func all_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for row in ROWS:
		for col in COLS:
			cells.append(Vector2i(col, row))
	return cells


## Player placement: exactly 5 units, inside the grid, one unit per cell.
static func validate_player_team(cells: Array[Vector2i]) -> PackedStringArray:
	return _validate_team(cells, PLAYER_TEAM_SIZE, PLAYER_TEAM_SIZE)


## Enemy placement: 1 to 5 units (fewer for bosses, contract C1 §2), inside the grid, one per cell.
static func validate_enemy_team(cells: Array[Vector2i]) -> PackedStringArray:
	return _validate_team(cells, 1, ROWS * COLS - 1)


## A back-row unit is protected while the front cell of its own column is occupied (#8, point 1).
static func is_protected(cell: Vector2i, side_cells: Array[Vector2i]) -> bool:
	return cell.y == BACK and Vector2i(cell.x, FRONT) in side_cells


## Enemy cells an attacker may target. `ignores_protection` is true for Stalkers.
static func reachable(enemy_cells: Array[Vector2i], ignores_protection: bool) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell in _sorted(enemy_cells):
		if ignores_protection or not is_protected(cell, enemy_cells):
			result.append(cell)
	return result


## Distance from an attacker to an enemy cell: column difference, + 1 if the target is in the back
## row (#8, point 2).
static func distance(from: Vector2i, to: Vector2i) -> int:
	return absi(from.x - to.x) + to.y


## The candidate at the smallest distance; ties go to the lowest column index (#8, point 2).
## NONE when there is no candidate.
static func closest(from: Vector2i, candidates: Array[Vector2i]) -> Vector2i:
	var best := NONE
	for cell in candidates:
		if best == NONE or _closer(from, cell, best):
			best = cell
	return best


## Melee target: the front enemy in the attacker's column, otherwise the closest reachable one.
static func melee_target(attacker: Vector2i, enemy_cells: Array[Vector2i], ignores_protection: bool) -> Vector2i:
	var facing := Vector2i(attacker.x, FRONT)
	if facing in enemy_cells:
		return facing
	return closest(attacker, reachable(enemy_cells, ignores_protection))


## Stalker default target (#8, point 4): the lowest-HP back-row enemy, otherwise the lowest-HP
## front-row enemy. `enemy_hp` maps each living enemy cell to its current HP. HP ties go to the
## lowest column index, like "closest". NONE when there is no enemy.
static func stalker_target(enemy_hp: Dictionary) -> Vector2i:
	for row in [BACK, FRONT]:
		var best := NONE
		for cell: Vector2i in enemy_hp:
			if cell.y != row:
				continue
			if best == NONE or enemy_hp[cell] < enemy_hp[best] \
					or (enemy_hp[cell] == enemy_hp[best] and cell.x < best.x):
				best = cell
		if best != NONE:
			return best
	return NONE


## Cells covered by an area `shape` (#8, point 3), centred on `target`; `self` covers the
## `caster` cell. Sorted front row first, then left to right. Unknown shape → no cell.
static func area(shape: String, target: Vector2i, caster: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell in all_cells():
		var gap := (cell - target).abs()
		var hit := false
		match shape:
			"single":
				hit = gap == Vector2i.ZERO
			"line":
				hit = cell.y == target.y
			"column":
				hit = cell.x == target.x
			"cross":
				hit = gap.x + gap.y <= 1
			"adjacent":
				hit = gap.y == 0 and gap.x <= 1
			"all":
				hit = true
			"self":
				hit = cell == caster
		if hit:
			cells.append(cell)
	return cells


## The occupied cells inside an area.
static func units_hit(shape: String, target: Vector2i, caster: Vector2i,
		occupied: Array[Vector2i]) -> Array[Vector2i]:
	var hit: Array[Vector2i] = []
	for cell in area(shape, target, caster):
		if cell in occupied:
			hit.append(cell)
	return hit


static func _validate_team(cells: Array[Vector2i], size_min: int, size_max: int) -> PackedStringArray:
	var errors: PackedStringArray = []
	if cells.size() < size_min or cells.size() > size_max:
		errors.append("team must have %d to %d units, has %d" % [size_min, size_max, cells.size()])
	var used := {}
	for cell in cells:
		if not is_inside(cell):
			errors.append("cell %s is outside the 2x3 grid" % cell)
		elif used.has(cell):
			errors.append("cell %s is taken twice" % cell)
		used[cell] = true
	return errors


## True when `a` is closer to `from` than `b`: smaller distance, then lower column, then front row.
static func _closer(from: Vector2i, a: Vector2i, b: Vector2i) -> bool:
	var da := distance(from, a)
	var db := distance(from, b)
	if da != db:
		return da < db
	if a.x != b.x:
		return a.x < b.x
	return a.y < b.y


## Front row first, then left to right: a fixed order, so results never depend on input order.
static func _sorted(cells: Array[Vector2i]) -> Array[Vector2i]:
	var sorted := cells.duplicate()
	sorted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return sorted
