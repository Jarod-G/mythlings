class_name RankSheet
extends GamePopup
## What a rank plate opens (#937): the rank now and the one needed, the XP bar, what is missing
## and the ways to earn it, with one button to the first. When a region Titan would raise the level
## cap instead, it says so and leads to the map. Display only.

signal way_chosen(way: Dictionary)
signal titan_chosen(level_id: String)

var _now := GamePopup.make_line()
var _bar := ProgressBar.new()
var _missing := GamePopup.make_line()
var _ways := GamePopup.make_line(&"SmallLabel")
var _go: Button
var _way := {}
var _titan := ""


func _init() -> void:
	super(Place.BOTTOM)
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 10)
	_bar.theme_type_variation = &"EnergyBar"
	for control: Control in [_now, _bar, _missing, _ways]:
		add_content(control)
	_go = add_button("", true)


func _ready() -> void:
	add_button(tr("ui.home.close")).pressed.connect(hide)
	_go.pressed.connect(_on_go)
	hide()


## `info` as `RankWays.of` gives it.
func show_rank(info: Dictionary) -> void:
	_titan = ""
	set_title(tr("ui.level_cap.rank") % info["needed"])
	_now.text = tr("ui.home.rank") % info["rank"]
	_now.show()
	_bar.max_value = maxi(info["xp_next"], 1)
	_bar.value = info["xp"]
	_bar.show()
	var reached: bool = info["missing"] <= 0
	_missing.text = tr("ui.rank.reached") if reached \
			else tr("ui.rank.missing") % NumberFormat.compact(info["missing"])
	var ways: Array = info["ways"]
	_way = ways[0] if not ways.is_empty() else {}
	var lines := PackedStringArray(ways.map(func(way: Dictionary) -> String:
		return tr("ui.rank.way.%s" % way["kind"]) % NumberFormat.compact(way["xp"])))
	_ways.text = "\n".join(lines) if not lines.is_empty() else tr("ui.rank.no_way")
	_ways.visible = not reached
	_go.visible = not _way.is_empty()
	if _go.visible:
		_go.text = tr("ui.rank.go.%s" % _way["kind"])
	show()


## The Titan of `level_id` would raise the cap; `text` says it.
func show_titan(level_id: String, text: String) -> void:
	_titan = level_id
	set_title(tr("ui.rank.titan_title"))
	for control: Control in [_now, _bar, _ways]:
		control.hide()
	_missing.text = text
	_go.text = tr("ui.rank.go.titan")
	_go.show()
	show()


## The lines shown, for tests.
func get_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for label: Label in [_now, _missing, _ways]:
		if label.visible:
			lines.append(label.text)
	return lines


func get_go_button() -> Button:
	return _go


func _on_go() -> void:
	hide()
	if _titan != "":
		titan_chosen.emit(_titan)
	else:
		way_chosen.emit(_way)
