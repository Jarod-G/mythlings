extends GutTest
## The Storyteller's poses in the story.

var _stage: StoryStage


func before_each() -> void:
	_stage = StoryStage.new()
	_stage.size = Vector2(360, 640)
	add_child_autofree(_stage)
	_stage.stand(Dialogues.STORYTELLER)
	_stage.stand("ember_fox")


func _pose() -> String:
	var doll: ConteurSprite = _stage.get_actor(Dialogues.STORYTELLER).get_child(0)
	var texture := doll.get_layer("base").texture
	if texture is AtlasTexture:
		texture = texture.atlas
	return texture.resource_path.get_file().get_basename()


func test_talks_and_listens() -> void:
	assert_eq(_pose(), "pose_listen")
	_stage.focus(Dialogues.STORYTELLER)
	assert_eq(_pose(), "night_talk")
	_stage.focus("ember_fox")
	assert_eq(_pose(), "pose_listen")


func test_a_bubble_colours_the_next_line_only() -> void:
	for bubble: String in StoryStage.MOODS:
		_stage.apply("bubble", Dialogues.STORYTELLER, bubble)
		_stage.focus(Dialogues.STORYTELLER)
		var mood: String = StoryStage.MOODS[bubble]
		assert_eq(_pose(), "night_joy" if mood == "happy" else "pose_" + mood)
		_stage.focus(Dialogues.STORYTELLER)
		assert_eq(_pose(), "night_talk")


func test_every_bubble_has_a_pose() -> void:
	assert_eq(StoryStage.MOODS.keys(), StoryStage.BUBBLES.keys())


func test_an_unknown_pose_changes_nothing() -> void:
	_stage.pose("dance")
	assert_eq(_pose(), "pose_listen")


## #1017
func test_the_mouth_rests_once_the_text_is_written() -> void:
	_stage.focus(Dialogues.STORYTELLER)
	_stage.hush()
	assert_eq(_pose(), "night_idle")
	_stage.speak()
	assert_eq(_pose(), "night_talk")


func test_another_outfit_never_shows_the_default_clothes() -> void:
	ConteurArt.worn_source = func() -> String: return "druid"
	var doll: ConteurSprite = _stage.get_actor(Dialogues.STORYTELLER).get_child(0)
	doll.set_outfit("")
	for pose: String in ["talk", "listen", "think"]:
		_stage.pose(pose)
		assert_eq(_pose(), "druid_idle", pose)
	_stage.pose("happy")
	assert_eq(_pose(), "druid_joy")
	ConteurArt.worn_source = Callable()
