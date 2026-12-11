class_name WinterDecor
extends RefCounted
## Puts the Christmas dressing on `HomeScreen` and takes it off (E10-70): nothing exists while it is
## off. `season_hats.csv` moves or hides the hat of a monster. Display only.

var _nodes: Array[Node] = []
var _hats: Array[Node] = []
var _ground: WinterGround
var _snow: WinterSnow
var _table: Dictionary


func _init() -> void:
	_table = DataLoader.new().load_table("season_hats")


## Adds the scenery over `backdrop`, the bow on `chest`, the holly on `play`, the snow trim
## on the top edge.
func put(screen: Control, backdrop: HomeBackdrop, chest: Control, play: Control) -> void:
	_ground = WinterGround.new()
	_ground.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(_ground)
	backdrop.move_child(_ground, 0)
	_snow = WinterSnow.new()
	_snow.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(_snow)
	screen.move_child(_snow, backdrop.get_index() + 1)
	var bow := WinterTrim.new(WinterTrim.Kind.BOW)
	bow.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bow.offset_top = -18.0
	chest.add_child(bow)
	var holly := WinterTrim.new(WinterTrim.Kind.HOLLY)
	holly.position = Vector2(6, 4)
	play.add_child(holly)
	var trim := WinterTrim.new(WinterTrim.Kind.SNOW)
	trim.set_anchors_preset(Control.PRESET_TOP_WIDE)
	trim.offset_bottom = 8.0
	screen.add_child(trim)
	screen.move_child(trim, _snow.get_index() + 3)
	_nodes = [_ground, _snow, bow, holly, trim]


func remove() -> void:
	for node in _nodes + _hats:
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.queue_free()
	_nodes.clear()
	_hats.clear()


## A hat on every monster of the team that wears one. Call again when the team changes.
func dress(backdrop: HomeBackdrop) -> void:
	for hat in _hats:
		if is_instance_valid(hat):
			hat.get_parent().remove_child(hat)
			hat.queue_free()
	_hats.clear()
	var team := backdrop.get_team()
	var bodies := backdrop.get_bodies()
	for i in bodies.size():
		var row: Dictionary = _table.get(team[i], {})
		if row.get("hidden", 0) == 1 or bodies[i].get_child_count() == 0:
			continue
		var hat := WinterHat.new(Vector2(row.get("x", 0), row.get("y", 0)))
		bodies[i].get_child(0).add_child(hat)
		_hats.append(hat)


func hats() -> Array[Node]:
	return _hats


func nodes() -> Array[Node]:
	return _nodes


func ground() -> WinterGround:
	return _ground


func set_still(still: bool) -> void:
	_ground.set_still(still)
	_snow.set_still(still)
