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
## The least room between a monster and a side of the screen.
const EDGE := 4.0
const DIMMED := Color(0.62, 0.6, 0.72)

var _sky := ColorRect.new()
var _banner := ScreenBanner.new(ART % "win", ART_TOP)
var _team := Control.new()
var _victory := true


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
	resized.connect(_place_team)


## `ids` are the monsters of the team, in team order; `elements` is monster_id -> element id.
func show_team(ids: Array, elements: Dictionary, victory: bool) -> void:
	var art := ART % ("win" if victory else "lose")
	_banner.set_art(art)
	# The sky goes on above the picture.
	_sky.color = _sky_colour((load(art) as Texture2D).get_image())
	for child in _team.get_children():
		_team.remove_child(child)
		child.queue_free()
	_victory = victory
	var spots: Array[Dictionary] = []
	for i in ids.size():
		spots.append({"id": ids[i], "index": i})
	# The big ones behind, so that they hide no face.
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return MonsterDisplay.scale_of(a["id"]) > MonsterDisplay.scale_of(b["id"]))
	for spot in spots:
		var portrait := MonsterPortrait.new()
		portrait.size = PORTRAIT
		portrait.set_meta(&"monster_id", spot["id"])
		portrait.set_meta(&"index", spot["index"])
		portrait.modulate = Color.WHITE if victory else DIMMED
		_team.add_child(portrait)
		portrait.show_monster(spot["id"], elements.get(spot["id"], ""), true)
	_place_team()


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


## Around the middle of the screen, closer together when the outermost would be cut.
func _place_team() -> void:
	var width := size.x if size.x > 0.0 else ScreenBanner.SIZE.x
	var count := _team.get_child_count()
	# How far a monster reaches from its own middle, the widest of the team.
	var reach := 0.0
	for portrait: MonsterPortrait in _team.get_children():
		var rect := portrait.get_visible_rect()
		reach = maxf(reach, maxf(PORTRAIT.x / 2.0 - rect.position.x, rect.end.x - PORTRAIT.x / 2.0))
	var room := width / 2.0 - EDGE - reach
	var left := ceili(count / 2.0)
	for portrait: MonsterPortrait in _team.get_children():
		var index: int = portrait.get_meta(&"index")
		var offset := 0.0
		if _victory:
			var steps := (count - 1) / 2.0
			var spacing := minf(SPACING, room / steps) if steps > 0.0 else 0.0
			offset = (index - steps) * spacing
		else:
			var spacing := CAMP_SPACING
			if left > 1:
				spacing = minf(CAMP_SPACING, (room - FIRE_ROOM) / (left - 1))
			if index < left:
				offset = -FIRE_ROOM - (left - 1 - index) * spacing
			else:
				offset = FIRE_ROOM + (index - left) * spacing
		portrait.position = Vector2(width / 2.0 + offset - PORTRAIT.x / 2.0,
				HILL_TOP + absf(offset) * HILL_SLOPE).round()


## The team jumps for joy.
func hop() -> void:
	for portrait: MonsterPortrait in _team.get_children():
		portrait.hop()


func get_portraits() -> Array:
	return _team.get_children()


func get_art() -> String:
	return _banner.get_art()
