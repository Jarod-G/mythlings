class_name StoryStage
extends Control
## The little theatre of a story scene (#878): a backdrop, the actors made of the existing sprites,
## and the stage directions of C2 §9. Display only. Positions are in screen pixels of the 360x640
## picture, centred on wider screens.

const ART := "res://assets/sprites/ambiance/%s.png"
const GROUNDS := {"amber_dunes": "ground_dunes", "deep_archipelago": "ground_isles",
		"forest_lanterns": "ground_forest", "granite_forges": "ground_forges"}
const SPOTS := {"left": 80.0, "center": 180.0, "right": 280.0}
## Where the actors' feet stand.
const GROUND_Y := 420.0
const ACTOR_SCALE := 3
const SKY_SHARE := 0.6
const MIST_WIDTH := 200.0
const MIST_COLOR := Color(0.42, 0.34, 0.62)
## The burnt paper of `story_embers`, where a line writes itself.
const PAPER_PICTURE := "picture:story_embers"
const PAPER := Rect2(52, 222, 256, 144)
const INK := Color("4a2c1c")
const CLOSE_UP_SCALE := 6
## Seconds of a move by gait.
const GAITS := {"jump": 0.7, "steps": 1.5, "slow": 2.2, "fast": 0.6}
const ACT_SECONDS := 0.8
const BUBBLE_SECONDS := 1.4
## A new place comes out of the black; eyes and fire take a moment to be seen.
const CURTAIN_SECONDS := 0.9
const LOOK_SECONDS := 0.8
## The actors that listen, while another speaks.
const LISTENING := Color(0.7, 0.7, 0.8)
const BUBBLES := {"alert": "!", "dots": "…", "heart": "♥", "drop": "💧"}
const MIST_STEP := 48.0
## A ground named `<region>_dark` is the same one at night, under this veil (#983).
const DARK_SUFFIX := "_dark"
const DARK_VEIL := Color(0.07, 0.03, 0.12, 0.55)
## Above the actors, whoever came in last: the bubbles and the awakening stars.
const MARK_Z := 1
const STAR_GAP := 5.0
## Source pixels from the feet up: over the head, under the bubble.
const STAR_HEIGHT := 35.0
## bubble -> pose of the Storyteller.
const MOODS := {"alert": "surprised", "dots": "think", "heart": "happy", "drop": "sad"}
## The den of the camp, where eyes open.
const EYES_AT := Vector2(178, 316)
## The door of the giant, open on the dark while someone looks out.
const DOOR := Rect2(-14, -14, 28, 38)
## The people of the village (#1036): one column each, sitting, amazed, walking away. They look to
## the right in the sheet, to the left when they leave.
const VILLAGERS := preload("res://assets/sprites/ambiance/villagers.png")
const VILLAGER := Vector2(40, 40)
const VILLAGER_SCALE := 2.0
const PAGE_WIDTH := 360.0
const SITS := 0
const AMAZED := 1
const LEAVES := 2
## Where they sit around the fire: x and feet, on both sides.
const PEOPLE: Array[Vector2] = [Vector2(112, 398), Vector2(250, 396), Vector2(86, 432),
		Vector2(276, 434), Vector2(118, 470), Vector2(244, 470)]
## Seconds between two small moves of one of them.
const LISTEN_SECONDS := 1.6
## Seconds of one person leaving.
const LEAVE_SECONDS := 0.5
## A Hollow, before it is woken.
const SHADOW := Color(0.08, 0.05, 0.14)

## The player's look, and the house of their camp (frame of the sheet).
var look := ConteurSprite.DEFAULT_LOOK
var equipped := {}
var house_frame := 0
## (actor id) -> awakening stars shown above its head (#983); unset: none.
var stars_of := Callable()

var _backdrop := ""
var _picture: Texture2D
var _house: Texture2D
var _world := Control.new()
var _ground := Control.new()
var _actors := Node2D.new()
var _people := Node2D.new()
var _mist := TextureRect.new()
var _front := Control.new()
var _flash := ColorRect.new()
var _curtain := ColorRect.new()
## What was written on the paper, once the talk goes on.
var _written := Label.new()
var _cast := {}  # actor id -> Node2D, its origin at the feet
## The Storyteller says the line: they talk while it is written.
var _talking := false
var _tweens: Array[Tween] = []
var _eyes := false
## Actors in a close-up -> the scale they go back to.
var _zoomed := {}
## The feeling a bubble gave the Storyteller, kept for their next line.
var _mood := ""


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	for layer: Control in [_world, _ground, _mist, _front, _flash, _curtain]:
		layer.mouse_filter = MOUSE_FILTER_IGNORE
		layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_world)
	_world.add_child(_ground)
	_world.add_child(_people)
	_world.add_child(_actors)
	_world.add_child(_mist)
	add_child(_front)
	_written.theme_type_variation = &"TitleLabel"
	_written.add_theme_font_size_override("font_size", 17)
	_written.add_theme_color_override("font_color", INK)
	_written.add_theme_constant_override("outline_size", 0)
	_written.add_theme_constant_override("line_spacing", -7)
	_written.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_written.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_written.hide()
	add_child(_written)
	add_child(_flash)
	_curtain.color = Color.BLACK
	add_child(_curtain)
	_ground.draw.connect(_draw_backdrop)
	_front.draw.connect(_draw_eyes)
	var flames := Timer.new()
	flames.wait_time = 1.0 / CampArt.FLAMES_PER_SECOND
	flames.autostart = true
	flames.timeout.connect(func() -> void:
		if _house:
			_ground.queue_redraw())
	add_child(flames)
	var gradient := GradientTexture2D.new()
	gradient.gradient = Gradient.new()
	gradient.gradient.colors = PackedColorArray([Color(MIST_COLOR, 0.0),
			Color(MIST_COLOR, 0.95)])
	_mist.texture = gradient
	_mist.stretch_mode = TextureRect.STRETCH_SCALE
	_flash.color = Color.WHITE
	reset()


## Empties the stage and frees its pictures.
func reset() -> void:
	finish()
	for actor: Node2D in _cast.values():
		actor.queue_free()
	_cast.clear()
	for person in _people.get_children():
		person.free()
	_zoomed.clear()
	_mood = ""
	_picture = null
	_house = null
	_backdrop = ""
	_eyes = false
	_mist.hide()
	_flash.modulate.a = 0.0
	_curtain.modulate.a = 0.0
	_world.position = Vector2.ZERO
	_ground.queue_redraw()
	_front.queue_redraw()


func get_backdrop() -> String:
	return _backdrop


func get_actor(id: String) -> Node2D:
	return _cast.get(id)


func has_paper() -> bool:
	return _backdrop == PAPER_PICTURE and _picture != null


func paper_rect() -> Rect2:
	return Rect2(PAPER.position + Vector2(_origin_x(), _origin_y()), PAPER.size)


func keep_on_paper(line: String) -> void:
	var paper := paper_rect()
	_written.text = line
	_written.position = paper.position + Vector2(14, 18)
	_written.size = Vector2(paper.size.x - 28.0, 60)
	_written.show()


func set_backdrop(backdrop: String) -> void:
	_written.hide()
	if backdrop == "black":
		_mist.hide()
	_backdrop = backdrop
	_picture = null
	_house = null
	if backdrop.begins_with("camp"):
		var suffix := backdrop.trim_prefix("camp")
		_picture = load(ART % ("home_camp_night" + suffix))
		_house = load(ART % ("home_house_night" + suffix))
	elif backdrop.begins_with("ground_"):
		var file: String = GROUNDS.get(
				backdrop.trim_prefix("ground_").trim_suffix(DARK_SUFFIX), "")
		if file != "":
			_picture = load(ART % file)
	elif backdrop.begins_with("picture:"):
		var path := ART % backdrop.trim_prefix("picture:")
		if ResourceLoader.exists(path):
			_picture = load(path)
	# A new place: the actors of the last one are gone.
	for actor: Node2D in _cast.values():
		actor.visible = not backdrop.begins_with("picture:") and backdrop != "black"
	_people.visible = backdrop.begins_with("camp")
	_ground.queue_redraw()


## How many silhouettes are still there.
func people_count() -> int:
	return _people.get_children().filter(func(person: Node) -> bool:
		return not person.has_meta(&"gone")).size()


## Puts `id` on stage without a move, for the scenes without stage directions.
func stand(id: String) -> void:
	if id == "" or id == Dialogues.UNKNOWN or _cast.has(id):
		return
	var spot := "left" if id == Dialogues.STORYTELLER else "right"
	for other: String in _cast.keys():
		if (other == Dialogues.STORYTELLER) == (id == Dialogues.STORYTELLER):
			_cast[other].queue_free()
			_cast.erase(other)
	var actor := _actor(id)
	actor.position = _at(spot)


## Plays one stage direction; returns how long it lasts, 0 when it is done at once.
## `along`: together with the direction already started.
func apply(action: String, id: String, value: String, along := false) -> float:
	if not along:
		_tweens.clear()
	var still := Motion.is_reduced()
	if action != "bubble":
		for actor: Node2D in _zoomed:
			if is_instance_valid(actor):
				actor.scale = _zoomed[actor]
		_zoomed.clear()
	match action:
		"backdrop":
			set_backdrop(value)
			if still:
				return 0.0
			_curtain.modulate.a = 1.0
			return _move(_curtain, "modulate:a", 0.0, CURTAIN_SECONDS)
		"fire":
			if _backdrop.begins_with("camp"):
				set_backdrop("camp" if value == "normal" else "camp_" + value)
			return _look(still)
		"eyes":
			_eyes = value == "open"
			_front.queue_redraw()
			return _look(still)
		"mist":
			if not _mist.visible:
				_mist.show()
				_mist.set_anchors_preset(PRESET_TOP_LEFT)
				_mist.size = Vector2(MIST_WIDTH + MIST_STEP * 4.0, size.y)
				_mist.position = Vector2(size.x, 0)
				return _move(_mist, "position:x", size.x - MIST_WIDTH, ACT_SECONDS * 2.0)
			return _move(_mist, "position:x", _mist.position.x - MIST_STEP, ACT_SECONDS * 2.0)
		"quake":
			return 0.0 if still else _wobble(_world, "position:x", 6.0)
		"light":
			if still:
				return 0.0
			_flash.modulate.a = 0.9
			return _move(_flash, "modulate:a", 0.0, ACT_SECONDS)
		"silence":
			var wait := _tween()
			wait.tween_interval(float(value))
			return float(value)
		"people":
			return _crowd(int(value))
		"shadow":
			var sprite: CanvasItem = _actor(id).get_child(0)
			if value == "on":
				sprite.modulate = SHADOW
				return 0.0
			return _move(sprite, "modulate", Color.WHITE, ACT_SECONDS * 2.0)
		"enter", "move":
			return _walk(id, value.get_slice(":", 0), value.get_slice(":", 1), action == "enter")
		"leave":
			return _leave(id, value)
		"turn", "bow", "lean", "shake", "grow", "shrink", "close_up", "bubble":
			return _act(action, id, value)
	return 0.0


func _look(still: bool) -> float:
	if still:
		return 0.0
	_tween().tween_interval(LOOK_SECONDS)
	return LOOK_SECONDS


## `count` people around the fire: more sit there at once, the others leave one by one.
func _crowd(count: int) -> float:
	while _people.get_child_count() < count:
		_people.add_child(_villager(_people.get_child_count()))
	var leaving := _people.get_children().slice(count)
	if Motion.is_reduced() or not is_inside_tree():
		for person: Node2D in leaving:
			person.free()
		return 0.0
	for i in leaving.size():
		var person: Sprite2D = leaving[i]
		person.set_meta(&"gone", true)
		var right := person.position.x > size.x / 2.0
		var tween := _tween()
		tween.tween_interval(LEAVE_SECONDS * i)
		tween.tween_callback(func() -> void:
			person.frame_coords.y = LEAVES
			person.flip_h = right)
		tween.tween_property(person, "position:x", person.position.x + (70.0 if right else -70.0),
				LEAVE_SECONDS * 2.0)
		tween.parallel().tween_property(person, "modulate:a", 0.0, LEAVE_SECONDS * 2.0)
		tween.tween_callback(person.queue_free)
	return LEAVE_SECONDS * (leaving.size() + 1)


## The villager of column `index`, on its place, turned to the fire. One of them moves at a time.
func _villager(index: int) -> Sprite2D:
	var person := Sprite2D.new()
	person.texture = VILLAGERS
	person.hframes = PEOPLE.size()
	person.vframes = 3
	person.frame_coords = Vector2i(index, SITS)
	person.scale = Vector2.ONE * VILLAGER_SCALE
	person.offset.y = -VILLAGER.y / 2.0
	person.position = Vector2(_origin_x(), _origin_y()) + PEOPLE[index]
	person.flip_h = PEOPLE[index].x > PAGE_WIDTH / 2.0
	if not Motion.is_reduced():
		var tween := person.create_tween().set_loops()
		tween.tween_interval(LISTEN_SECONDS * (index + 1))
		tween.tween_callback(_listen.bind(person, AMAZED))
		tween.tween_interval(LISTEN_SECONDS)
		tween.tween_callback(_listen.bind(person, SITS))
		tween.tween_interval(LISTEN_SECONDS * (PEOPLE.size() - index))
	return person


static func _listen(person: Sprite2D, row: int) -> void:
	if not person.has_meta(&"gone"):
		person.frame_coords.y = row


## The Storyteller's pose, when they are on stage.
func pose(value: String) -> void:
	if _cast.has(Dialogues.STORYTELLER):
		var doll: ConteurSprite = _cast[Dialogues.STORYTELLER].get_child(0)
		doll.set_pose(value)


## `id` speaks: the others stand back in the shade. Nobody on stage speaks: all stay lit.
func focus(id: String) -> void:
	for other: String in _cast:
		_cast[other].modulate = Color.WHITE if other == id or not _cast.has(id) else LISTENING
	if id == Dialogues.STORYTELLER:
		pose(_mood if _mood != "" else "talk")
	else:
		pose("listen")
	_talking = id == Dialogues.STORYTELLER and _mood == ""
	_mood = ""


## A box of the Storyteller's line starts being written.
func speak() -> void:
	if _talking:
		pose("talk")


## The text is all there: the Storyteller's mouth rests.
func hush() -> void:
	if _talking and _cast.has(Dialogues.STORYTELLER):
		(_cast[Dialogues.STORYTELLER].get_child(0) as ConteurSprite).play(ConteurArt.IDLE)


## Ends the current direction at once.
func finish() -> void:
	for tween in _tweens:
		if tween.is_valid():
			tween.custom_step(60.0)
	_tweens.clear()


func _act(action: String, id: String, value: String) -> float:
	if id == Dialogues.UNKNOWN:
		return 0.0
	if not _cast.has(id):
		stand(id)
	var actor: Node2D = _cast[id]
	var still := Motion.is_reduced()
	match action:
		"turn":
			actor.scale.x = -actor.scale.x
		"bow":
			if not still:
				return _wobble(actor, "rotation", 0.35 * signf(actor.scale.x), 1)
		"lean":
			var towards := 0.2 * signf(size.x / 2.0 - actor.position.x)
			return _move(actor, "rotation", towards, ACT_SECONDS)
		"shake":
			return 0.0 if still else _wobble(actor, "position:x", 4.0, 5)
		"grow", "shrink":
			var scaled := Vector2(signf(actor.scale.x), 1.0) * int(value)
			return _move(actor, "scale", scaled, ACT_SECONDS * 2.0)
		"close_up":
			if not still:
				_zoomed[actor] = actor.scale
				actor.scale = Vector2(signf(actor.scale.x), 1.0) * CLOSE_UP_SCALE
				actor.move_to_front.call_deferred()
		"bubble":
			if id == Dialogues.STORYTELLER:
				_mood = MOODS[value]
				pose(_mood)
			return _bubble(actor, value)
	return 0.0


func _walk(id: String, spot: String, gait: String, entering: bool) -> float:
	if id == Dialogues.UNKNOWN:
		return 0.0
	var fresh := not _cast.has(id)
	var actor := _actor(id)
	var to := _at(spot)
	if fresh or entering:
		var from_left: bool = to.x <= size.x / 2.0
		actor.position = Vector2(-80.0 if from_left else size.x + 80.0, to.y)
	actor.scale.x = absf(actor.scale.x) * (1.0 if to.x >= actor.position.x else -1.0)
	var seconds: float = GAITS[gait]
	var first := _tweens.size()
	var duration := _move(actor, "position", to, seconds)
	if duration > 0.0 and gait in ["jump", "steps"]:
		var hop := _tween()
		var sprite: Variant = actor.get_child(0)  # a Control for the Storyteller
		var rest: float = sprite.position.y
		var hops := 1 if gait == "jump" else 4
		for i in hops:
			hop.tween_property(sprite, "position:y", rest - (16.0 if hops == 1 else 3.0),
					seconds / hops / 2.0)
			hop.tween_property(sprite, "position:y", rest, seconds / hops / 2.0)
			if gait == "steps":
				hop.tween_callback(_step_sound)
	# Once there, everybody faces the middle.
	if duration > 0.0:
		_tweens[first].tween_callback(_face_middle.bind(actor))
	else:
		_face_middle(actor)
	return duration


func _step_sound() -> void:
	if is_inside_tree():
		AudioDirector.of(self).play_sfx(&"story_step")


func _leave(id: String, gait: String) -> float:
	if not _cast.has(id):
		return 0.0
	var actor: Node2D = _cast[id]
	_cast.erase(id)
	var out := -80.0 if actor.position.x <= size.x / 2.0 else size.x + 80.0
	actor.scale.x = absf(actor.scale.x) * signf(out - actor.position.x)
	var duration := _move(actor, "position:x", out, GAITS[gait])
	if duration > 0.0:
		_tweens[0].tween_callback(actor.queue_free)
	else:
		actor.queue_free()
	return duration


func _face_middle(actor: Node2D) -> void:
	if is_instance_valid(actor):
		actor.scale.x = absf(actor.scale.x) * (-1.0 if actor.position.x > size.x / 2.0 else 1.0)


func _at(spot: String) -> Vector2:
	return Vector2(_origin_x() + SPOTS[spot], _origin_y() + GROUND_Y)


## A taller screen adds sky, like Home: the actors stay close to what they say.
func _origin_y() -> float:
	return floorf(maxf(size.y - 640.0, 0.0) * SKY_SHARE / 2.0) * 2.0


func _origin_x() -> float:
	return roundf((size.x - 360.0) / 2.0)


func _actor(id: String) -> Node2D:
	if _cast.has(id):
		return _cast[id]
	var actor := Node2D.new()
	var feet := Vector2(-MonsterSprites.FRAME_SIZE / 2.0, -MonsterSprites.GROUND)
	if id == Dialogues.STORYTELLER:
		var doll := ConteurSprite.new()
		doll.set_look(look)
		doll.set_equipped(equipped)
		doll.set_pose("listen")
		doll.mouse_filter = MOUSE_FILTER_IGNORE
		doll.size = Vector2(ConteurSprite.FRAME, ConteurSprite.FRAME)
		doll.position = Vector2(-ConteurSprite.FRAME / 2.0, -ConteurSprite.FEET_ROW)
		actor.add_child(doll)
	else:
		var frames := MonsterSprites.frames_for(id, MonsterSprites.SPRITES_DIR,
				MonsterSprites.shows_rare(id), MonsterSprites.form_of(id))
		var sprite := AnimatedSprite2D.new()
		sprite.sprite_frames = frames
		sprite.centered = false
		sprite.position = feet
		if frames:
			sprite.play(&"idle")
		actor.add_child(sprite)
		var stars: int = stars_of.call(id) if stars_of.is_valid() else 0
		if stars > 0:
			actor.add_child(_star_mark(stars))
	actor.scale = Vector2.ONE * ACTOR_SCALE
	actor.position = _at("center")
	actor.visible = not _backdrop.begins_with("picture:") and _backdrop != "black"
	_actors.add_child(actor)
	_cast[id] = actor
	_face_middle(actor)
	return actor


func _bubble(actor: Node2D, value: String) -> float:
	var bubble := Label.new()
	bubble.text = BUBBLES[value]
	bubble.theme_type_variation = &"ParchmentLabel"
	bubble.z_index = MARK_Z
	bubble.add_theme_color_override("font_color", Color("4a2c1c"))
	bubble.add_theme_constant_override("outline_size", 0)
	bubble.add_theme_stylebox_override("normal", _bubble_box())
	bubble.add_theme_color_override("font_color", Color("4a2c1c"))
	bubble.add_theme_font_size_override("font_size", 22)
	bubble.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_actors.add_child(bubble)
	bubble.size = Vector2(40, 34)
	bubble.position = actor.position + Vector2(-20.0, -MonsterSprites.FRAME_SIZE * absf(actor.scale.y))
	var tween := _tween()
	tween.tween_interval(BUBBLE_SECONDS)
	tween.tween_callback(bubble.queue_free)
	return BUBBLE_SECONDS


## `count` small gold stars over a monster's head, drawn in the actor's own pixels.
static func _star_mark(count: int) -> Node2D:
	var mark := Node2D.new()
	mark.name = "Stars"
	mark.z_index = MARK_Z
	mark.position.y = -STAR_HEIGHT
	mark.set_meta(&"count", count)
	for i in count:
		var star := Polygon2D.new()
		var points := PackedVector2Array()
		for point in 10:
			var angle := -PI / 2.0 + PI * point / 5.0
			points.append(Vector2.from_angle(angle) * (2.5 if point % 2 == 0 else 1.2))
		star.polygon = points
		star.color = UiPalette.GOLD
		star.position.x = (i - (count - 1) / 2.0) * STAR_GAP
		mark.add_child(star)
	return mark


static func _bubble_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("f0e6cf")
	box.border_color = Color("4a2c1c")
	box.set_border_width_all(2)
	box.set_corner_radius_all(4)
	return box


func _tween() -> Tween:
	var tween := create_tween()
	_tweens.append(tween)
	return tween


## A tween to `to`, or a cut with "reduce motion"; returns its duration.
func _move(node: Node, property: NodePath, to: Variant, seconds: float) -> float:
	if Motion.is_reduced() or not is_inside_tree():
		node.set_indexed(property, to)
		return 0.0
	_tween().tween_property(node, property, to, seconds)
	return seconds


## Back and forth `times` times around the current value.
func _wobble(node: Node, property: NodePath, by: float, times := 3) -> float:
	var rest: float = node.get_indexed(property)
	var tween := _tween()
	var step := ACT_SECONDS / times / 2.0
	for i in times:
		tween.tween_property(node, property, rest + by, step)
		tween.tween_property(node, property, rest, step)
	return ACT_SECONDS


func _draw_backdrop() -> void:
	if _backdrop == "":
		return
	var area := _ground.size
	_ground.draw_rect(Rect2(Vector2.ZERO, area), Color.BLACK)
	if _picture == null:
		return
	var at := Vector2(_origin_x(), _origin_y())
	# A small picture (an object shown close) stands in the upper half, over black.
	if _picture.get_height() < 320:
		var shown := _picture.get_size() * AmbiancePicture.SCALE
		_ground.draw_texture_rect(_picture, Rect2(at + Vector2((360.0 - shown.x) / 2.0, 80.0), shown),
				false)
		return
	if at.y > 0.0:
		_ground.draw_texture_rect_region(_picture, Rect2(0, 0, area.x, at.y), Rect2(0, 0, 1, 1))
	AmbiancePicture.cover(_ground, _picture, at, area)
	if _backdrop.ends_with(DARK_SUFFIX):
		_ground.draw_rect(Rect2(Vector2.ZERO, area), DARK_VEIL)
	if _house:
		CampArt.draw_house(_ground, _house, house_frame, at)
		CampArt.draw_fire(_ground, _flame(), at)


## The fire of this backdrop: low, out, or alive.
func _flame() -> int:
	if _backdrop == "camp_low":
		return CampArt.LOW
	if _backdrop == "camp_out":
		return CampArt.EMBERS
	return CampArt.flame_at(0.0 if Motion.is_reduced() else Time.get_ticks_msec() / 1000.0)


func _draw_eyes() -> void:
	if not _eyes:
		return
	var at := Vector2(_origin_x(), _origin_y()) + EYES_AT
	if _house:
		_front.draw_rect(Rect2(at + DOOR.position, DOOR.size), Color("181425"))
	for side: float in [-10.0, 6.0]:
		_front.draw_rect(Rect2(at + Vector2(side, 0), Vector2(4, 4)), Color("ffd84a"))
