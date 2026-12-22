class_name RaceTrack
extends Control
## The lanes of La Course des Mythlings, seen from the side: each runner starts on the left and
## reaches the line on the right, the better placed first. Display only: the order is given.

signal finished

const LANE_HEIGHT := 44
const RUNNER_SIZE := Vector2(40, 40)
const SCORE_WIDTH := 40.0
## Animation time of the winner, then the gap between two placings (display choice).
const FIRST_SECONDS := 3.0
const GAP_SECONDS := 0.3
const BOB_PIXELS := 3.0
const BOB_SPEED := 14.0

var _runners: Array[Dictionary] = []  # {portrait, score, rank, mine}
var _elapsed := 0.0
var _running := false


func _ready() -> void:
	resized.connect(_place)
	set_process(_running)


## `runners` in lane order: {monster_id, element, score, rank (1 first), mine}.
func set_runners(runners: Array) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_runners.clear()
	_running = false
	_elapsed = 0.0
	set_process(false)
	for data: Dictionary in runners:
		var portrait := MonsterPortrait.new()
		# A monster drawn bigger than the others gets a smaller box, so that it stays in its lane.
		var box := RUNNER_SIZE / maxf(MonsterDisplay.scale_of(data["monster_id"]), 1.0)
		portrait.custom_minimum_size = box
		portrait.size = box
		add_child(portrait)
		portrait.show_monster(data["monster_id"], data["element"], true)
		var score := Label.new()
		score.theme_type_variation = &"SmallLabel"
		score.text = str(data["score"])
		add_child(score)
		_runners.append({"portrait": portrait, "score": score, "rank": data["rank"],
				"mine": data["mine"]})
	custom_minimum_size = Vector2(0, LANE_HEIGHT * _runners.size())
	_place()


func start() -> void:
	_elapsed = 0.0
	_running = true
	set_process(true)


## Every runner straight to its arrival.
func finish() -> void:
	var was_running := _running
	_running = false
	set_process(false)
	_elapsed = FIRST_SECONDS + GAP_SECONDS * _runners.size()
	_place()
	if was_running:
		finished.emit()


func is_running() -> bool:
	return _running


func runner_count() -> int:
	return _runners.size()


## Share of the track covered by the runner of `lane`, 0 to 1.
func progress_of(lane: int) -> float:
	var seconds: float = FIRST_SECONDS + GAP_SECONDS * (_runners[lane]["rank"] - 1)
	return clampf(_elapsed / seconds, 0.0, 1.0)


func advance(delta: float) -> void:
	_elapsed += delta
	_place()
	if _elapsed >= FIRST_SECONDS + GAP_SECONDS * (_runners.size() - 1):
		finish()


func _process(delta: float) -> void:
	advance(delta)


## The better placed stop further right, so that the order stays readable once arrived.
func _place() -> void:
	var line := size.x - SCORE_WIDTH - RUNNER_SIZE.x
	for lane in _runners.size():
		var runner: Dictionary = _runners[lane]
		var share := progress_of(lane)
		var stop: float = line * (1.0 - 0.06 * (runner["rank"] - 1))
		var bob := 0.0
		if _running and share < 1.0:
			bob = -absf(sin(_elapsed * BOB_SPEED + lane)) * BOB_PIXELS
		var top := lane * LANE_HEIGHT
		# The scale grows from the ground line: the shrunk box sits so the sprite fills the lane.
		var spare: Vector2 = RUNNER_SIZE - runner["portrait"].size
		var ground := float(MonsterSprites.GROUND) / MonsterSprites.FRAME_SIZE
		runner["portrait"].position = Vector2(stop * share + spare.x / 2.0,
				top + 2 + spare.y * ground + bob)
		runner["score"].position = Vector2(size.x - SCORE_WIDTH, top + 12)
	queue_redraw()


func _draw() -> void:
	for lane in _runners.size():
		var area := Rect2(0, lane * LANE_HEIGHT + 2, size.x, LANE_HEIGHT - 4)
		var color := UiPalette.GOLD if _runners[lane]["mine"] else UiPalette.MUTED
		draw_rect(area, Color(color, 0.25 if _runners[lane]["mine"] else 0.1))
	var line := size.x - SCORE_WIDTH - 4
	draw_line(Vector2(line, 0), Vector2(line, size.y), UiPalette.TEXT, 2.0)
