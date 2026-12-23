class_name TeamScene
extends Control
## The end of a fight (#796): the player's team on its hill, breathing, in the dawn of a victory or
## in the rain around the fire of a defeat. Display only.

const ART := "res://assets/sprites/ambiance/%s.png"
## The art stands this far from the top of the screen.
const ART_TOP := 18.0
const PORTRAIT := MonsterPortrait.LARGE
## Where the monsters stand: the top of a portrait at the middle of the hill, the drop towards its
## sides, and the room between two of them.
const HILL_TOP := 150.0
const HILL_SLOPE := 0.07
const SPACING := 66.0
## Around the fire of a defeat: closer to each other, and clear of the flames.
const CAMP_SPACING := 52.0
const FIRE_ROOM := 54.0
const DIMMED := Color(0.62, 0.6, 0.72)

var _sky := ColorRect.new()
var _banner := ScreenBanner.new(ART % "win", ART_TOP)
var _team := Control.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_TOP_WIDE)
	offset_bottom = ART_TOP + ScreenBanner.SIZE.y
	_sky.set_anchors_preset(PRESET_TOP_WIDE)
	_sky.offset_bottom = ART_TOP
	_sky.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_sky)
	add_child(_banner)
	_team.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_team)


## `ids` are the monsters of the team, in team order; `elements` is monster_id -> element id.
func show_team(ids: Array, elements: Dictionary, victory: bool) -> void:
	var art := ART % ("win" if victory else "lose")
	_banner.set_art(art)
	# The sky goes on above the picture.
	_sky.color = _sky_colour((load(art) as Texture2D).get_image())
	for child in _team.get_children():
		_team.remove_child(child)
		child.queue_free()
	var spots: Array[Dictionary] = []
	for i in ids.size():
		spots.append({"id": ids[i], "x": _place(i, ids.size(), victory)})
	# The big ones behind, so that they hide no face.
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return MonsterDisplay.scale_of(a["id"]) > MonsterDisplay.scale_of(b["id"]))
	for spot in spots:
		var portrait := MonsterPortrait.new()
		portrait.size = PORTRAIT
		portrait.position = Vector2(spot["x"] - PORTRAIT.x / 2.0,
				HILL_TOP + absf(spot["x"] - ScreenBanner.SIZE.x / 2.0) * HILL_SLOPE).round()
		portrait.set_meta(&"monster_id", spot["id"])
		portrait.modulate = Color.WHITE if victory else DIMMED
		_team.add_child(portrait)
		portrait.show_monster(spot["id"], elements.get(spot["id"], ""), true)


## The commonest colour of the top row: a single pixel may fall on a ray of the dawn.
static func _sky_colour(image: Image) -> Color:
	var counts := {}
	var best := image.get_pixel(0, 0)
	for x in image.get_width():
		var colour := image.get_pixel(x, 0)
		counts[colour] = counts.get(colour, 0) + 1
		if counts[colour] > counts.get(best, 0):
			best = colour
	return best


## The middle of the `index`th of `count` monsters.
static func _place(index: int, count: int, victory: bool) -> float:
	var middle := ScreenBanner.SIZE.x / 2.0
	if victory:
		return middle + (index - (count - 1) / 2.0) * SPACING
	var left := ceili(count / 2.0)
	if index < left:
		return middle - FIRE_ROOM - (left - 1 - index) * CAMP_SPACING
	return middle + FIRE_ROOM + (index - left) * CAMP_SPACING


## The team jumps for joy.
func hop() -> void:
	for portrait: MonsterPortrait in _team.get_children():
		portrait.hop()


func get_portraits() -> Array:
	return _team.get_children()


func get_art() -> String:
	return _banner.get_art()
