class_name RewardList
extends VBoxContainer
## The gains of a fight (E5-11), one row after another with a pop, numbers counting up and XP bars
## filling; a tap shows everything at once. The entries come from `RewardSummary`.

const STEP_SECONDS := 0.35
const COUNT_SECONDS := 0.3

## Playback speed of the fight: the rows come this much faster.
var speed := 1.0

var _catalog := MonsterCatalog.load_from(DataLoader.new())
var _rows: Array[Control] = []
var _finishers: Array[Callable] = []  # sets each row's numbers and bars to their end
var _tween: Tween


func _init() -> void:
	add_theme_constant_override(&"separation", 8)
	mouse_filter = Control.MOUSE_FILTER_STOP


## Replaces the rows with one per entry, hidden until `play`.
func show_entries(entries: Array) -> void:
	for row in _rows:
		remove_child(row)
		row.queue_free()
	_rows.clear()
	_finishers.clear()
	for entry: Dictionary in entries:
		var row := _make_row(entry)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.modulate.a = 0.0
		add_child(row)
		_rows.append(row)


## Reveals the rows one after another.
func play() -> void:
	if _rows.is_empty() or not is_inside_tree():
		return
	if _tween:
		_tween.kill()
	_tween = create_tween().set_speed_scale(speed)
	for i in _rows.size():
		_rows[i].modulate.a = 0.0
		_tween.tween_property(_rows[i], "modulate:a", 1.0, STEP_SECONDS)
		_tween.parallel().tween_method(_progress.bind(i), 0.0, 1.0, COUNT_SECONDS)


## Shows every row at its final value.
func finish() -> void:
	if _tween:
		_tween.kill()
	for i in _rows.size():
		_rows[i].modulate.a = 1.0
		_progress(1.0, i)


func is_finished() -> bool:
	return _rows.all(func(row: Control) -> bool: return row.modulate.a >= 1.0)


## The text of every row, once finished.
func get_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for row in _rows:
		var labels := row.find_children("*", "Label", true, false)
		if row is Label:
			labels = [row]
		texts.append(" ".join(labels.map(func(label: Label) -> String: return label.text)))
	return texts


func get_portraits() -> Array:
	return find_children("*", "MonsterPortrait", true, false)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed:
		finish()


func _progress(share: float, index: int) -> void:
	if _finishers[index].is_valid():
		_finishers[index].call(share)


func _make_row(entry: Dictionary) -> Control:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var finisher := Callable()
	var row: Control = label
	match entry["kind"]:
		"stars":
			label.text = tr("ui.reward.stars") % entry["value"]
		"floor":
			label.text = tr("ui.reward.floor") % entry["value"]
		"score":
			label.text = tr("ui.reward.score") % [NumberFormat.compact(entry["value"]),
					NumberFormat.compact(entry["best"])]
		"tier":
			label.text = tr("ui.reward.tier") % entry["value"]
		"currency", "essence", "fragments":
			var box := HBoxContainer.new()
			box.alignment = BoxContainer.ALIGNMENT_CENTER
			box.add_theme_constant_override(&"separation", 8)
			label.autowrap_mode = TextServer.AUTOWRAP_OFF
			label.text = _gain_title(entry)
			var chip := CurrencyChip.new()
			var icon: String = {"essence": "essences", "fragments": "fragments"}.get(entry["kind"],
					entry.get("id", ""))
			box.add_child(label)
			box.add_child(chip)
			row = box
			finisher = func(share: float) -> void:
				chip.show_amount(icon, roundi(entry["amount"] * share), "+")
		"storyteller":
			label.text = tr("ui.reward.storyteller") % entry["amount"]
			if entry["rank_up"] > 0:
				label.text += " · " + tr("ui.reward.rank_up") % entry["rank"]
		"thread":
			label.text = tr("ui.reward.thread") % [_name_of(entry["monster_id"]), entry["thread"],
					entry["guaranteed_at"]]
		"xp":
			var box := VBoxContainer.new()
			var bar := ProgressBar.new()
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(0, 8)
			bar.max_value = maxi(entry["cost"], 1)
			label.text = tr("ui.reward.xp") % [_name_of(entry["monster_id"]), entry["amount"]]
			if entry["ready"]:
				label.text += " · " + tr("ui.reward.ready")
			box.add_child(label)
			box.add_child(bar)
			row = box
			finisher = func(share: float) -> void:
				bar.value = lerpf(entry["from"], entry["to"], share)
		"capture":
			var box := HBoxContainer.new()
			box.alignment = BoxContainer.ALIGNMENT_CENTER
			var definition := _catalog.get_def(entry["monster_id"])
			var portrait := MonsterPortrait.new()
			box.add_child(portrait)
			portrait.show_monster(definition.id, definition.element, true)
			label.autowrap_mode = TextServer.AUTOWRAP_OFF
			var rarity := tr("rarity.%s.name" % definition.rarity)
			label.text = "%s\n%s · %s" % [_name_of(definition.id), tr("ui.reward.new"), rarity] \
					if entry["new"] else "%s\n%s" % [_name_of(definition.id),
					tr("ui.reward.duplicate") % entry["fragments"]]
			box.add_child(label)
			row = box
	_finishers.append(finisher)
	if finisher.is_valid():
		finisher.call(0.0)
	return row


func _gain_title(entry: Dictionary) -> String:
	if entry["kind"] == "currency":
		return tr(Glossary.title_key(entry["id"]))
	if entry["kind"] == "essence":
		return tr("ui.reward.essence") % tr("element.%s.name" % entry["element"])
	return tr("ui.reward.fragments") % _name_of(entry["monster_id"])


func _name_of(monster_id: String) -> String:
	return tr("monster.%s.name" % monster_id)
