class_name TitanPanel
extends GamePopup
## The bottom panel of a region Titan (#899): its name, what its defeat brings, the levels before it
## and a button that starts the next one. A tap outside closes it. Display only.

signal fight_requested(level_id: String)

const PREVIEW_HEIGHT := 160.0

var _preview := FightPreview.new()
var _level := make_line(&"SmallLabel")
var _brings := make_line()
var _left := make_line(&"SmallLabel")
var _button: Button
var _next := ""


func _init() -> void:
	super(Place.BOTTOM)
	_card.theme_type_variation = &"OrnatePanel"
	_preview.custom_minimum_size = Vector2(0, PREVIEW_HEIGHT)
	add_content(_preview)
	add_content(_level)
	add_content(_brings)
	add_content(_left)
	_button = add_button("", true)
	_button.pressed.connect(func() -> void: fight_requested.emit(_next))
	gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click and not click.pressed:
			hide())
	hide()


## The same preview as a level (#1012): the team against the Titan alone.
func show_sides(region: String, team: Array, enemies: Array, catalog: MonsterCatalog) -> void:
	_preview.show_sides(region, team, enemies, catalog)


func get_preview() -> FightPreview:
	return _preview


## `cap` is the level cap now and `raised` the one after it (0: nothing to gain); `left` levels
## stand before it (0: it is open); `next` is the level the button starts.
func show_titan(monster_name: String, number: int, cap: int, raised: int, left: int, next: String,
		next_number: int) -> void:
	_next = next
	set_title(monster_name)
	_level.text = tr("ui.campaign.level") % number
	_brings.visible = raised > 0
	_brings.text = "%s\n%s" % [tr("ui.titan_map.grow"), tr("ui.titan_map.cap") % [cap, raised]]
	_left.visible = left > 0
	_left.text = tr("ui.titan_map.left_one") if left == 1 else tr("ui.titan_map.left") % left
	_button.text = tr("ui.campaign.level") % next_number if left > 0 else tr("ui.titan_map.fight")
	show()


func get_text() -> String:
	var lines := PackedStringArray([get_title_text(), _level.text])
	for line: Label in [_brings, _left]:
		if line.visible:
			lines.append(line.text)
	return "\n".join(lines)


func get_fight_button() -> Button:
	return _button
