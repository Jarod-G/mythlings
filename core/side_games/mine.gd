class_name Mine
extends RefCounted
## The mine "Les Galeries oubliées" (E17-3, #655): a grid dug downward with daily picks, the same
## layout for every player in an ISO week. A cell is dug next to an opened cell or on the top row.
## The bottom chest stays sealed until `chest_seal` cells are open. Numbers come from
## `side_mine.csv`, progress lives in PlayerState (C3 §7).

# Day, week and cell numbers are whole: integer divisions are meant.
@warning_ignore_start("integer_division")

const GAME_ID := "mine"
const TOOLS: Array[String] = ["dynamite", "drill", "lantern"]
## Cell contents paid in a currency, by the PlayerState currency id.
const CURRENCY_CONTENTS: Array[String] = ["gold", "cloth", "mist_thread", "awakening_shards"]
const CHEST := "chest"
const PAGE := "page"
const NEIGHBOURS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const PARAMETERS: Array[String] = ["width", "height", "picks_per_day", "pick_cap", "hard_cost",
		"hard_cells", "chest_seal", "gold_cells", "gold_amount", "cloth_cells", "cloth_amount",
		"mist_thread_cells", "mist_thread_amount", "awakening_shards_cells",
		"awakening_shards_amount", "dynamite_cells", "drill_cells", "lantern_cells", "page_cells",
		"page_count", "chest_gold", "chest_cloth", "chest_mist_thread", "chest_awakening_shards"]

var _values := {}


## `table` is the DataLoader "side_mine" table. Missing values go to `loader.errors`.
func _init(loader: DataLoader, table: Dictionary) -> void:
	for id in PARAMETERS:
		if not table.has(id):
			loader.errors.append("side_mine: missing value \"%s\"" % id)
		_values[id] = int(table.get(id, {}).get("value", 0))


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Mine:
	return Mine.new(loader, loader.load_table("side_mine", data_dir))


func width() -> int:
	return _values["width"]


func height() -> int:
	return _values["height"]


## Picks given each game day.
func picks_per_day() -> int:
	return _values["picks_per_day"]


## Picks held at most.
func pick_cap() -> int:
	return _values["pick_cap"]


## The deepest row opened in `entry` (1 for the top row), 0 while nothing is.
func row_reached(entry: Dictionary) -> int:
	var row := 0
	for cell: int in entry["opened"]:
		row = maxi(row, cell / width() + 1)
	return row


## Cells to open before the chest can be.
func chest_seal() -> int:
	return _values["chest_seal"]


## The cell of the chest: middle of the bottom row.
func chest_cell() -> int:
	return (height() - 1) * width() + width() / 2


## The grid of `week` ("YYYY-Www"): per cell, row by row, {hard: bool, content: String}; content
## is "" for bare rock.
func layout(week: String) -> Array[Dictionary]:
	var cells: Array[Dictionary] = []
	for i in width() * height():
		cells.append({"hard": false, "content": ""})
	var rng := Rng.new(week.left(4).to_int() * 100 + week.right(2).to_int())
	var order := range(cells.size())
	order.erase(chest_cell())
	rng.shuffle(order)
	var next := 0
	for content: String in CURRENCY_CONTENTS + TOOLS + [PAGE]:
		for i in _values[content + "_cells"]:
			if next < order.size():
				cells[order[next]]["content"] = content
				next += 1
	rng.shuffle(order)
	for i in mini(_values["hard_cells"], order.size()):
		cells[order[i]]["hard"] = true
	cells[chest_cell()]["content"] = CHEST
	return cells


## The mine as it stands on the game day `day`, picks of the day included; nothing is stored.
func view(state: PlayerState, day: String) -> Dictionary:
	var entry := state.get_side_game(GAME_ID)
	var week := Titan.week_of(day)
	if entry.is_empty():
		return {"week": week, "day": day, "picks": _values["picks_per_day"], "opened": [],
				"revealed": [], "tools": {"dynamite": 0, "drill": 0, "lantern": 0},
				"chest_taken": false}
	# A clock set back gives nothing: no picks, no other week.
	if day <= entry["day"]:
		return entry
	var days := _day_number(day) - _day_number(entry["day"])
	entry["picks"] = mini(entry["picks"] + _values["picks_per_day"] * days, _values["pick_cap"])
	entry["day"] = day
	if week != entry["week"]:
		entry.merge({"week": week, "opened": [], "revealed": [], "chest_taken": false}, true)
	return entry


## Picks needed for `cell` of the grid of `week`.
func cost(week: String, cell: int) -> int:
	return _values["hard_cost"] if layout(week)[cell]["hard"] else 1


## True when `cell` is closed and touches the top or an opened cell (and, for the chest, the seal
## is broken).
func is_diggable(entry: Dictionary, cell: int) -> bool:
	if cell < 0 or cell >= width() * height() or cell in entry["opened"]:
		return false
	if cell == chest_cell() and entry["opened"].size() < chest_seal():
		return false
	return cell < width() or _around(cell, NEIGHBOURS).any(
			func(other: int) -> bool: return other in entry["opened"])


## Digs `cell` with picks. Returns {errors, opened (cells), found (contents), rewards}.
func dig(state: PlayerState, cell: int, now: int) -> Dictionary:
	var entry := view(state, GameDay.of(now))
	if not is_diggable(entry, cell):
		return _refused("cell %d cannot be dug" % cell)
	var picks := cost(entry["week"], cell)
	if entry["picks"] < picks:
		return _refused("not enough picks")
	entry["picks"] -= picks
	return _open(state, entry, [cell], now)


## Uses a held tool on `cell`, without picks: "dynamite" opens the 3×3 around a diggable cell,
## "drill" a diggable cell and the whole column below, "lantern" reveals the 8 neighbours of an
## opened or diggable cell. Same result as `dig`.
func use_tool(state: PlayerState, tool_id: String, cell: int, now: int) -> Dictionary:
	var entry := view(state, GameDay.of(now))
	if not tool_id in TOOLS or entry["tools"][tool_id] <= 0:
		return _refused("no %s to use" % tool_id)
	if not (is_diggable(entry, cell) or (tool_id == "lantern" and cell in entry["opened"])):
		return _refused("%s cannot be used on cell %d" % [tool_id, cell])
	entry["tools"][tool_id] -= 1
	var square: Array[Vector2i] = []
	for y in [-1, 0, 1]:
		for x in [-1, 0, 1]:
			square.append(Vector2i(x, y))
	var cells: Array = []
	match tool_id:
		"dynamite":
			cells = _around(cell, square)
		"drill":
			cells = range(cell, width() * height(), width())
		"lantern":
			var seen := _around(cell, square).filter(func(other: int) -> bool:
					return not other in entry["opened"] and not other in entry["revealed"])
			if seen.is_empty():
				return _refused("nothing left to reveal there")
			entry["revealed"].append_array(seen)
	return _open(state, entry, cells, now)


## Opens the closed `cells` (the sealed chest stays), collects what they hold and saves.
func _open(state: PlayerState, entry: Dictionary, cells: Array, now: int) -> Dictionary:
	var grid := layout(entry["week"])
	var sealed: bool = entry["opened"].size() < chest_seal()
	var opened: Array = []
	var found := {}
	var rewards := {}
	var pages: Array = []
	for cell: int in cells:
		if cell in entry["opened"] or (cell == chest_cell() and sealed):
			continue
		opened.append(cell)
		entry["opened"].append(cell)
		entry["revealed"].erase(cell)
		var content: String = grid[cell]["content"]
		if content == "":
			continue
		found[content] = found.get(content, 0) + 1
		if content in CURRENCY_CONTENTS:
			rewards[content] = rewards.get(content, 0) + _values[content + "_amount"]
		elif content in TOOLS:
			entry["tools"][content] += 1
		elif content == PAGE:
			pages.append(_page_of(entry["week"]))
		elif content == CHEST:
			entry["chest_taken"] = true
			for currency in CURRENCY_CONTENTS:
				rewards[currency] = rewards.get(currency, 0) + _values["chest_" + currency]
	var errors := state.save_side_game(GAME_ID, entry, rewards, pages, now)
	if not errors.is_empty():
		return {"errors": errors, "opened": [], "found": {}, "rewards": {}}
	return {"errors": errors, "opened": opened, "found": found, "rewards": rewards}


## The lore page hidden in the mine of `week`.
func _page_of(week: String) -> String:
	return "mine_%02d" % (week.right(2).to_int() % maxi(_values["page_count"], 1) + 1)


## The cells at `offsets` from `cell` that are in the grid.
func _around(cell: int, offsets: Array[Vector2i]) -> Array:
	var at := Vector2i(cell % width(), cell / width())
	var cells: Array = []
	for offset in offsets:
		var other := at + offset
		if other.x >= 0 and other.x < width() and other.y >= 0 and other.y < height():
			cells.append(other.y * width() + other.x)
	return cells


static func _refused(reason: String) -> Dictionary:
	return {"errors": PackedStringArray([reason]), "opened": [], "found": {}, "rewards": {}}


static func _day_number(day: String) -> int:
	return Time.get_unix_time_from_datetime_string(day) / 86400
