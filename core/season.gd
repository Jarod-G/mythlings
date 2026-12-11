class_name Season
extends RefCounted
## Calendar seasons of `seasons.csv` (E10-70): a season runs from `start` to `end` ("MM-DD"), both
## included, every year; one that ends before it starts crosses the new year. Display themes only.

var _seasons: Array[Dictionary] = []


## `table` is the loaded `seasons` table; a bad row goes to `loader.errors` and is ignored.
func _init(loader: DataLoader, table: Dictionary) -> void:
	var day := RegEx.create_from_string("^(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])$")
	for row: Dictionary in table.values():
		if day.search(row["start"]) and day.search(row["end"]):
			_seasons.append(row)
		else:
			loader.errors.append("seasons: %s: start and end must be MM-DD" % row["id"])


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Season:
	return Season.new(loader, loader.load_table("seasons", data_dir))


## The id of the season running on `date` ("YYYY-MM-DD"), "" if none.
func active(date: String) -> String:
	var day := date.substr(5)
	for row in _seasons:
		var from: String = row["start"]
		var to: String = row["end"]
		var inside := day >= from and day <= to if from <= to else day >= from or day <= to
		if inside:
			return row["id"]
	return ""
