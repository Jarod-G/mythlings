extends GutTest
## C2 §9 (#878): the steps of a scene.

const LEVELS := {
	"a_1": {"id": "a_1", "region": "a", "number": 1, "guardian": false},
}


func _row(id: String, speaker: String, kind := "", action := "", value := "",
		answer := "") -> Dictionary:
	return {"id": id, "level_id": "a_1", "moment": "before", "speaker": speaker, "kind": kind,
			"action": action, "value": value, "answer": answer}


func _read(rows: Array) -> Array:
	var loader := DataLoader.new()
	var table := {}
	for row: Dictionary in rows:
		table[row["id"]] = row
	var dialogues := Dialogues.new(loader, {"dialogues": table, "campaign_levels": LEVELS})
	return [dialogues, loader.errors]


func test_steps_keep_every_kind_and_scene_only_the_plain_lines() -> void:
	var read := _read([
		_row("s1", "", "stage", "backdrop", "camp"),
		_row("s2", "storyteller", "stage", "enter", "left:slow"),
		_row("s3", "unknown"),
		_row("s4", "storyteller", "choice"),
		_row("s5", "storyteller", "choice"),
		_row("s6", "storyteller", "line", "", "", "2"),
		_row("s7", "storyteller", "line"),
	])
	assert_eq(read[1], PackedStringArray())
	var dialogues: Dialogues = read[0]
	var steps := dialogues.steps("a_1", "before")
	assert_eq(steps.size(), 7)
	assert_eq(steps[0]["text_key"], "")
	assert_eq(steps[2]["speaker_key"], "speaker.unknown.name")
	assert_eq(steps[5]["answer"], 2)
	assert_eq(dialogues.scene("a_1", "before").map(
			func(step: Dictionary) -> String: return step["text_key"]),
			["dialogue.s3.text", "dialogue.s7.text"])
	assert_eq(Dialogues.scene_id("a_1", "before"), "a_1_before")


func test_unknown_kinds_actions_actors_and_values_are_refused() -> void:
	var bad := [
		_row("kind", "storyteller", "song"),
		_row("actor", "nobody"),
		_row("action", "storyteller", "stage", "dance"),
		_row("no_actor", "", "stage", "bow"),
		_row("scene_actor", "storyteller", "stage", "quake"),
		_row("backdrop", "", "stage", "backdrop", "ground_nowhere"),
		_row("picture", "", "stage", "backdrop", "picture:"),
		_row("gait", "storyteller", "stage", "enter", "left:fly"),
		_row("scale", "storyteller", "stage", "grow", "9"),
		_row("silence", "", "stage", "silence", "3"),
		_row("value", "", "stage", "light", "x"),
		_row("answer", "storyteller", "line", "", "", "1"),
	]
	for row: Dictionary in bad:
		assert_eq(_read([row])[1].size(), 1, row["id"])


func test_a_scene_has_one_two_button_choice() -> void:
	var rows := []
	for i in 3:
		rows.append(_row("c%d" % i, "storyteller", "choice"))
	assert_eq(_read(rows)[1].size(), 1, "a third button")
	rows = [_row("a", "storyteller", "choice"), _row("b", "storyteller", "choice"),
			_row("l", "storyteller"), _row("c", "storyteller", "choice"),
			_row("d", "storyteller", "choice")]
	assert_eq(_read(rows)[1].size(), 1, "a second one")
