class_name PatchNotes
extends RefCounted
## What changed in an update, for players (E10-42), from the files of `patch_notes/`, one per note
## (`<date>_<id>.csv`, so that two PRs never write the same file): `date` is the update day
## ("YYYY-MM-DD", compared as text), `kind` is new / improved / fixed, `text_key` a French line.

const KINDS := ["new", "improved", "fixed"]

var _notes: Array[Dictionary] = []


## `table` is the DataLoader "patch_notes" table. Invalid rows go to `loader.errors`.
func _init(loader: DataLoader, table: Dictionary) -> void:
	for id: String in table:
		var row: Dictionary = table[id]
		if not row["kind"] in KINDS:
			loader.errors.append("patch_notes: %s: unknown kind \"%s\"" % [id, row["kind"]])
		elif not _is_date(row["date"]):
			loader.errors.append("patch_notes: %s: bad date \"%s\"" % [id, row["date"]])
		else:
			_notes.append(row)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> PatchNotes:
	return PatchNotes.new(loader, loader.load_table("patch_notes", data_dir))


## The notes the player has not read, newest update first: [{date, notes: [{kind, text_key}]}].
## `last_read` is the date of the last update read ("" for never: only the latest update shows);
## `build_date` is this build's day ("" when unknown: no upper limit).
func unread(last_read: String, build_date: String) -> Array[Dictionary]:
	var dates: Array[String] = []
	for note in _notes:
		var date: String = note["date"]
		if (build_date == "" or date <= build_date) and not date in dates:
			dates.append(date)
	dates.sort()
	dates.reverse()
	if last_read == "":
		dates = dates.slice(0, 1)
	var groups: Array[Dictionary] = []
	for date in dates:
		if date <= last_read:
			break
		var notes: Array[Dictionary] = []
		for kind in KINDS:
			for note in _notes:
				if note["date"] == date and note["kind"] == kind:
					notes.append({"kind": kind, "text_key": note["text_key"]})
		groups.append({"date": date, "notes": notes})
	return groups


## Every update, newest first, as messages (E10-66): [{date, count, notes: [{kind, text_key}]}], `notes`
## ordered new / improved / fixed. `build_date` is this build's day ("" when unknown: no upper limit).
func messages(build_date: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for group in unread("0000-00-00", build_date):
		result.append({"date": group["date"], "count": group["notes"].size(), "notes": group["notes"]})
	return result


## The dates of the messages not read yet, newest first. A message is read when its date is `last_read`
## or older, or in `read`. A player who never read any (`last_read` "" and `read` empty) has only the
## latest one to read: the history behind it is old news to them.
func unread_dates(last_read: String, read: PackedStringArray, build_date: String) -> Array[String]:
	var dates: Array[String] = []
	for message in messages(build_date):
		dates.append(message["date"])
	if last_read == "" and read.is_empty():
		return dates.slice(0, 1)
	return dates.filter(func(date: String) -> bool: return date > last_read and not date in read)


## What to keep as the floor of "read" for a new player who opens a message: the update just under the
## newest, so that the latest alone was unread and the history stays read.
func new_player_floor(build_date: String) -> String:
	var all := messages(build_date)
	return all[1]["date"] if all.size() > 1 else ""


## The date to save as read: the newest update shown, `last_read` when there is none.
func newest_date(last_read: String, build_date: String) -> String:
	var groups := unread(last_read, build_date)
	return groups[0]["date"] if not groups.is_empty() else last_read


static func _is_date(text: String) -> bool:
	var parts := text.split("-")
	return text.length() == 10 and parts.size() == 3 and parts[0].is_valid_int() \
			and parts[1].is_valid_int() and parts[2].is_valid_int()
