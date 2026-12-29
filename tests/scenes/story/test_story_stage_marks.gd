extends GutTest
## #983: the dark Dunes, the marks above the actors and the steps.

var _stage: StoryStage


func before_each() -> void:
	_stage = StoryStage.new()
	_stage.size = Vector2(360, 640)
	add_child_autofree(_stage)


func test_the_titan_is_met_on_the_dark_dunes() -> void:
	var loader := DataLoader.new()
	var first: Dictionary = Dialogues.load_from(loader).steps("dunes_20", "before")[0]
	assert_eq(loader.errors.size(), 0)
	assert_eq(first["value"], "ground_amber_dunes_dark")
	_stage.set_backdrop(first["value"])
	assert_not_null(_stage._picture, "the Dunes, veiled")


func test_stars_and_bubbles_stand_above_the_actors() -> void:
	_stage.stars_of = func(id: String) -> int: return 3 if id == "ember_fox" else 0
	_stage.stand("ember_fox")
	var mark: Node2D = _stage.get_actor("ember_fox").get_node("Stars")
	assert_eq(mark.get_child_count(), 3)
	assert_eq(mark.z_index, StoryStage.MARK_Z)
	_stage.apply("bubble", "ember_fox", "alert")
	var bubble: Node = _stage.get_actor("ember_fox").get_parent().get_child(-1)
	assert_eq((bubble as CanvasItem).z_index, StoryStage.MARK_Z)


func test_no_star_without_awakening() -> void:
	_stage.stand("cinder_titan")
	assert_false(_stage.get_actor("cinder_titan").has_node("Stars"))


func test_the_step_sound_exists() -> void:
	assert_true(ResourceLoader.exists(AudioCues.SFX[&"story_step"]))
