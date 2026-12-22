class_name Garden
extends RefCounted
## The "Jardin de Brume" (E17-9, #661): plant a seed bought with gold or cloth, harvest it once it
## has grown in real time. A ripe plot waits. Like the expeditions, a clock behind the planting
## counts as no elapsed time. Seeds come from `side_garden.csv`, plots and the Storyteller rank
## that opens each from `side_garden_plots.csv`, progress lives in PlayerState (C3 §7).

const GAME_ID := "garden"
const HOUR_SECONDS := 3600

var _seeds := {}  # id -> {id, hours, cost_currency, cost, reward_currency, reward, name_key}
var _ranks: Array[int] = []  # by plot index


## `seeds` and `plots` are the DataLoader "side_garden" and "side_garden_plots" tables.
func _init(loader: DataLoader, seeds: Dictionary, plots: Dictionary) -> void:
	for row: Dictionary in seeds.values():
		if not row["cost_currency"] in PlayerState.CURRENCIES \
				or not row["reward_currency"] in PlayerState.CURRENCIES \
				or row["hours"] <= 0 or row["cost"] <= 0 or row["reward"] <= 0:
			loader.errors.append("side_garden: invalid seed \"%s\"" % row["id"])
			continue
		var seed_row := row.duplicate()
		seed_row["name_key"] = "garden.%s.name" % row["id"]
		_seeds[row["id"]] = seed_row
	for row: Dictionary in plots.values():
		_ranks.append(row["rank"])
	if _ranks.is_empty():
		loader.errors.append("side_garden_plots: no plot")


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Garden:
	return Garden.new(loader, loader.load_table("side_garden", data_dir),
			loader.load_table("side_garden_plots", data_dir))


## The seeds on sale, in file order.
func seeds() -> Array:
	return _seeds.values().duplicate(true)


## Every plot as it stands at `now`: {unlocked, rank (that opens it), seed ("" when empty),
## ready_in (seconds left), ready}.
func view(state: PlayerState, now: int) -> Array[Dictionary]:
	var stored := _stored(state)
	var plots: Array[Dictionary] = []
	for i in _ranks.size():
		var plot := {"unlocked": state.get_storyteller_rank() >= _ranks[i], "rank": _ranks[i],
				"seed": "", "ready_in": 0, "ready": false}
		var planted: Variant = stored[i] if i < stored.size() else null
		# A seed the data no longer has leaves the plot free.
		if planted != null and _seeds.has(planted["seed"]):
			var grow: int = _seeds[planted["seed"]]["hours"] * HOUR_SECONDS
			plot["seed"] = planted["seed"]
			plot["ready_in"] = grow - clampi(now - planted["planted_at"], 0, grow)
			plot["ready"] = plot["ready_in"] == 0
		plots.append(plot)
	return plots


## Buys `seed_id` and plants it in the empty open plot `plot`. Returns the reasons it was refused;
## nothing changes unless the list is empty.
func plant(state: PlayerState, plot: int, seed_id: String, now: int) -> PackedStringArray:
	var plots := view(state, now)
	if plot < 0 or plot >= plots.size() or not plots[plot]["unlocked"]:
		return PackedStringArray(["plot %d is not open" % plot])
	if plots[plot]["seed"] != "":
		return PackedStringArray(["plot %d is not empty" % plot])
	if not _seeds.has(seed_id):
		return PackedStringArray(["unknown seed %s" % seed_id])
	var seed_row: Dictionary = _seeds[seed_id]
	if state.get_currency(seed_row["cost_currency"]) < seed_row["cost"]:
		return PackedStringArray(["not enough %s" % seed_row["cost_currency"]])
	var stored := _stored(state)
	while stored.size() <= plot:
		stored.append(null)
	stored[plot] = {"seed": seed_id, "planted_at": now}
	var errors: PackedStringArray = []
	state.batch(func() -> void:
		errors.append_array(state.save_side_game(GAME_ID, {"plots": stored}, {}, [], now))
		if errors.is_empty():
			state.spend_currency(seed_row["cost_currency"], seed_row["cost"], now))
	return errors


## Takes the grown plant of `plot`. Returns {errors, rewards}.
func harvest(state: PlayerState, plot: int, now: int) -> Dictionary:
	var plots := view(state, now)
	if plot < 0 or plot >= plots.size() or not plots[plot]["ready"]:
		return {"errors": PackedStringArray(["nothing to harvest in plot %d" % plot]), "rewards": {}}
	var seed_row: Dictionary = _seeds[plots[plot]["seed"]]
	var rewards := {seed_row["reward_currency"]: seed_row["reward"]}
	var stored := _stored(state)
	stored[plot] = null
	var errors := state.save_side_game(GAME_ID, {"plots": stored}, rewards, [], now)
	return {"errors": errors, "rewards": rewards if errors.is_empty() else {}}


static func _stored(state: PlayerState) -> Array:
	return state.get_side_game(GAME_ID).get("plots", [])
