class_name CampStages
extends RefCounted
## E10 #780: the camp of a Storyteller grows with their rank (`camp_stages.csv`): the stage of a
## rank and the one to come. The row order is the frame of the house picture.

var _stages: Array[Dictionary] = []  # {id, rank}, lowest rank first


## `table` is the DataLoader "camp_stages" table. Invalid data goes to `loader.errors`.
func _init(loader: DataLoader, table: Dictionary) -> void:
	for row: Dictionary in table.values():
		_stages.append(row)
	_stages.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["rank"] < b["rank"])
	if _stages.is_empty() or _stages[0]["rank"] != 1:
		loader.errors.append("camp_stages: the first stage starts at rank 1")


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> CampStages:
	return CampStages.new(loader, loader.load_table("camp_stages", data_dir))


## The ids, first stage first.
func ids() -> Array[String]:
	var result: Array[String] = []
	for stage in _stages:
		result.append(stage["id"])
	return result


## The stage of the camp at `rank`, "" without data.
func stage_of(rank: int) -> String:
	var result := ""
	for stage in _stages:
		if result == "" or rank >= stage["rank"]:
			result = stage["id"]
	return result


## The place of the stage of `rank`, from 0: the frame of the house.
func index_of(rank: int) -> int:
	return maxi(ids().find(stage_of(rank)), 0)


## The next stage after `rank`: {id, rank}, {} at the last one.
func next_after(rank: int) -> Dictionary:
	for stage in _stages:
		if stage["rank"] > rank:
			return stage.duplicate()
	return {}
