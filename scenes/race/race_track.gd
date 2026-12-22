class_name RaceTrack
extends Control
## The six lanes of La Grande Course over the course picture (#731): runners at 2x, lower lanes in
## front, the player's lane lighter with a golden ring. They overtake each other on the way and
## arrive in the order given. Seeded: the same race replays the same. Display only.

signal finished
## Emitted as the runners move.
signal moved

## The lanes of the pictures at 2x: six, from y 156, in a 360 wide picture.
const LANE_HEIGHT := 42
const LANES := 6
const SIZE := Vector2(360, LANE_HEIGHT * LANES)
const RUNNER_SIZE := Vector2(96, 96)
## Feet under the top of a lane.
const FEET := 36.0
## Centres of the runners: behind the start line, then the winner past the finish line; each later
## placing stops a step short.
const FROM_X := 46.0
const TO_X := 322.0
const STEP_X := 14.0
## Every other lane starts this much further, so that neighbours do not hide each other; the lead
## fades along the way.
const STAGGER_X := 40.0
## The tallest a runner is drawn, so that a big one hides no lane: taller ones are shrunk.
const MAX_TALL := 68.0
## Animation time of the winner, then the gap between two placings (display choice).
const FIRST_SECONDS := 4.0
const GAP_SECONDS := 0.25
## How far a runner may run ahead of or behind its pace, in share of the track.
const SURGE := 0.09
const BOB_PIXELS := 4.0
const BOB_SPEED := 14.0

var _runners: Array[Dictionary] = []  # {portrait, score, rank, mine, surge, phase}
var _elapsed := 0.0
var _running := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size = SIZE


func _ready() -> void:
	set_process(_running)


## `runners` in lane order: {monster_id, element, score, rank (1 first), mine}. `seed` draws the
## overtakes.
func set_runners(runners: Array, race_seed := 0) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_runners.clear()
	_running = false
	_elapsed = 0.0
	set_process(false)
	var rng := Rng.new(race_seed)
	for data: Dictionary in runners:
		var portrait := MonsterPortrait.new()
		# A monster drawn bigger than the others gets a smaller box, so that it stays in its lane.
		var box := RUNNER_SIZE / maxf(MonsterDisplay.scale_of(data["monster_id"]), 1.0)
		portrait.custom_minimum_size = box
		portrait.size = box
		add_child(portrait)
		portrait.show_monster(data["monster_id"], data["element"], true)
		var tall := _visible_height(data["monster_id"])
		if tall > MAX_TALL:
			portrait.custom_minimum_size = box * (MAX_TALL / tall)
			portrait.size = portrait.custom_minimum_size
		var score := Label.new()
		score.theme_type_variation = &"SmallLabel"
		score.text = str(data["score"])
		score.position = Vector2(SIZE.x - 28.0, _runners.size() * LANE_HEIGHT + 12)
		add_child(score)
		# Anyone may lead for a while or come back late: the seed says, not the placing.
		var surge := SURGE * (0.3 + 0.7 * rng.next_float()) * (1.0 if rng.chance(0.5) else -1.0)
		_runners.append({"portrait": portrait, "score": score, "rank": data["rank"],
				"mine": data["mine"], "surge": surge})
	# The player's runner is never hidden.
	for runner in _runners:
		if runner["mine"]:
			move_child(runner["portrait"], -1)
	_place()


func start() -> void:
	_elapsed = 0.0
	_running = true
	set_process(true)
	for runner in _runners:
		runner["score"].hide()
	_place()


## Every runner straight to its arrival.
func finish() -> void:
	var was_running := _running
	_running = false
	set_process(false)
	_elapsed = FIRST_SECONDS + GAP_SECONDS * _runners.size()
	for runner in _runners:
		runner["score"].hide()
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
	var time := clampf(_elapsed / seconds, 0.0, 1.0)
	if time >= 1.0:
		return 1.0
	return clampf(time + _runners[lane]["surge"] * sin(PI * time), 0.0, 1.0)


## The place of the player's runner right now, 1 first, 0 without one.
func current_place() -> int:
	for lane in _runners.size():
		if _runners[lane]["mine"]:
			var mine := _run_x(lane)
			var ahead := 0
			for other in _runners.size():
				ahead += 1 if _run_x(other) > mine else 0
			return ahead + 1
	return 0


func advance(delta: float) -> void:
	_elapsed += delta
	_place()
	if _elapsed >= FIRST_SECONDS + GAP_SECONDS * (_runners.size() - 1):
		finish()


func _process(delta: float) -> void:
	advance(delta)


## Where the runner of `lane` is drawn.
func _center_x(lane: int) -> float:
	return _run_x(lane) + STAGGER_X * (lane % 2) * (1.0 - progress_of(lane))


## How far it has run, the stagger of the start aside.
func _run_x(lane: int) -> float:
	var share := progress_of(lane)
	# The gaps between the placings only open near the line.
	return lerpf(FROM_X, TO_X, share) - STEP_X * (_runners[lane]["rank"] - 1) * pow(share, 4.0)


## Screen pixels from the top to the bottom of the visible sprite, drawn at 2x.
static func _visible_height(monster_id: String) -> float:
	var texture := MonsterSprites.portrait_texture(monster_id)
	return 0.0 if texture == null else texture.get_image().get_used_rect().size.y * 2.0


func _feet(lane: int) -> float:
	return lane * LANE_HEIGHT + FEET


func _place() -> void:
	var ground := float(MonsterSprites.GROUND) / MonsterSprites.FRAME_SIZE
	for lane in _runners.size():
		var runner: Dictionary = _runners[lane]
		var portrait: Control = runner["portrait"]
		var bob := 0.0
		if _running and progress_of(lane) < 1.0:
			bob = -absf(sin(_elapsed * BOB_SPEED + lane)) * BOB_PIXELS
		portrait.position = Vector2(_center_x(lane) - portrait.size.x / 2.0,
				_feet(lane) - RUNNER_SIZE.y * ground + (RUNNER_SIZE.y - portrait.size.y) * ground + bob)
	queue_redraw()
	moved.emit()


## Lane tint, shadows and the player's ring, under the runners.
func _draw() -> void:
	for lane in _runners.size():
		if _runners[lane]["mine"]:
			draw_rect(Rect2(0, lane * LANE_HEIGHT, size.x, LANE_HEIGHT), Color(UiPalette.TEXT, 0.14))
		draw_set_transform(Vector2(_center_x(lane), _feet(lane)), 0.0, Vector2(1.0, 0.3))
		draw_circle(Vector2.ZERO, 22.0, Color(0, 0, 0, 0.4))
		if _runners[lane]["mine"]:
			draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 32, UiPalette.GOLD, 5.0)
		draw_set_transform(Vector2.ZERO)
