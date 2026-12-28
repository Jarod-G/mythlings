class_name CampHours
extends RefCounted
## Which picture of the camp an hour of the day shows (#869, `camp_hours.csv`). Display only:
## nothing else in the core reads it.

var _rows: Array = []  # [from_hour, id], by hour


static func load_from(loader: DataLoader) -> CampHours:
	var hours := CampHours.new()
	for row: Dictionary in loader.load_table("camp_hours").values():
		hours._rows.append([row["from_hour"], row["id"]])
	hours._rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return hours


## The id of `hour` (0 to 23): the last one begun; before the first, the last of the day before.
func at(hour: int) -> String:
	var id: String = "" if _rows.is_empty() else _rows.back()[1]
	for row: Array in _rows:
		if row[0] <= hour:
			id = row[1]
	return id
