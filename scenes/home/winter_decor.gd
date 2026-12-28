class_name WinterDecor
extends RefCounted
## Puts the Christmas dressing on `HomeScreen` and takes it off (E10-70): nothing exists while it is
## off. The season stays in the decor (#965). Display only.

var _nodes: Array[Node] = []
var _ground: WinterGround
var _snow: WinterSnow


## Adds the scenery over `backdrop`, the bow on `chest` and the holly on `play`.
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
	bow.set_anchors_preset(Control.PRESET_CENTER_TOP)
	(chest as CampEntry).get_tag().add_child(bow)
	var holly := WinterTrim.new(WinterTrim.Kind.HOLLY)
	holly.position = Vector2(6, 4)
	play.add_child(holly)
	_nodes = [_ground, _snow, bow, holly]


func remove() -> void:
	for node in _nodes:
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.queue_free()
	_nodes.clear()


func nodes() -> Array[Node]:
	return _nodes


func ground() -> WinterGround:
	return _ground


func set_still(still: bool) -> void:
	_ground.set_still(still)
	_snow.set_still(still)
