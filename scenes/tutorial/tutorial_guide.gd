class_name TutorialGuide
extends Control
## The Storyteller's guidance over the game (E10-7, E12-1): everything but the highlighted controls is
## dimmed, with one line in a bubble that can be skipped. The dimming never takes a touch, so the
## player can't get stuck. A step that points at nothing has "next"; a longer tutorial can be skipped.
## Display only: `TutorialProgress` says what to show.
##
## A forced step (E12-10, `tutorials.csv` `forced`) is stricter: a pointing hand shows the control, every
## touch outside it is taken by the guide, and there is no skip. It never locks the game: the blockers
## exist only while the control is on screen, and a forced step whose control stays missing for
## `MISSING_SECONDS` is passed (and logged).

const DIM := Color(0, 0, 0, 0.6)
const MARGIN := 8.0
## Room around the highlighted controls.
const PADDING := 4.0
## Height kept free under a bubble at the bottom: the navigation bar.
const BOTTOM_CLEARANCE := 92.0
const MISSING_SECONDS := 3.0

## The screen shown now, as the triggers of the tutorials name it, "" to stay out of the way.
var screen_source: Callable = func() -> String: return ""
## The facts the triggers may wait for (`Tutorials.facts`).
var facts_source: Callable = func() -> PackedStringArray: return PackedStringArray()
## The controls to highlight for a target of the data; none leaves the screen undimmed.
var targets_source: Callable = func(_target: String) -> Array[Control]: return []
## An empty control of the screen where the bubble of a step goes, null to place it freely. The
## guide gives it the height of the bubble, so that it covers nothing.
var slot_source: Callable = func(_id: String) -> Control: return null
## Controls a forced step leaves free besides its own, e.g. the settings button of Home, which holds
## "Passer le tutoriel".
var free_source: Callable = func(_id: String) -> Array[Control]: return []
## Whether what a step of kind 3 asked was done (a level gained): the step ends then, not on a touch.
var done_source: Callable = func(_id: String) -> bool: return false

## A step just came up (its first frame): what it measures starts from here.
signal step_started(step_id: String)

var _progress: TutorialProgress
var _shown := ""
var _focus := Rect2()
var _slot: Control
var _bubble := PanelContainer.new()
var _line := CostLabel.new()
## Skips a longer tutorial, or closes a single line.
var _button := Button.new()
var _next := Button.new()
var _forced := false
var _blockers: Array[Control] = []
## Ticks (ms) since when a forced step has had no control to point at, -1 while it has one.
var _missing_since := -1
## Steps passed because their control never showed: not shown again this session.
var _passed := {}


func _init(progress: TutorialProgress) -> void:
	_progress = progress


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	var header := HBoxContainer.new()
	var speaker := Label.new()
	speaker.text = tr("speaker.storyteller.name")
	speaker.theme_type_variation = &"SectionLabel"
	speaker.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(speaker)
	_button.custom_minimum_size = Vector2(112, 48)
	_button.pressed.connect(dismiss)
	_next.custom_minimum_size = Vector2(112, 48)
	_next.text = tr("ui.tutorial.next")
	_next.pressed.connect(advance)
	header.add_child(_next)
	header.add_child(_button)
	box.add_child(header)
	_line.centered = false
	box.add_child(_line)
	_bubble.add_child(box)
	# Under the bubble, which keeps its buttons: pieces (added as needed) around the control and the
	# controls left free, taking every touch.
	add_child(_bubble)
	hide()


func _process(_delta: float) -> void:
	refresh()


## Follows the screen shown and the controls on it.
func refresh() -> void:
	var screen: String = screen_source.call()
	var id := "" if screen == "" else _progress.visit(screen, facts_source.call())
	if _passed.has(id):
		id = ""
	if id != _shown:
		_shown = id
		visible = id != ""
		_free_slot()
		if visible:
			_show_line(id)
			step_started.emit(id)
	if not visible:
		return
	if _progress.rules().ends_on_outcome(id) and done_source.call(id):
		advance()
		return
	if get_index() < get_parent().get_child_count() - 1:
		move_to_front()
	_focus = _rect_of(targets_source.call(_progress.rules().step(id)["target"]))
	_slot = slot_source.call(id)
	_place_bubble()
	_block(id)
	queue_redraw()


## A forced step of kind 2 ends when its control is touched (a release inside it), so that it never
## keeps the hand on a control that stays on screen once the player has used it.
func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.pressed or click.button_index != MOUSE_BUTTON_LEFT or not visible 			or _shown == "" or not _progress.rules().advances_on_touch(_shown) or not _focus.has_area():
		return
	var local := get_global_transform().affine_inverse() * click.global_position
	if _focus.has_point(local):
		_advance_if_still.call_deferred(_shown)


func _advance_if_still(step_id: String) -> void:
	if _shown == step_id:
		advance()


## A forced step takes every touch outside its control and the ones `free_source` leaves free.
func _block(id: String) -> void:
	_forced = _progress.rules().is_forced(id)
	var pointing := _forced and _focus.has_area()
	var pieces: Array[Rect2] = []
	if pointing:
		_missing_since = -1
		pieces.append(Rect2(Vector2.ZERO, size))
		var holes: Array[Rect2] = [_focus]
		for control in free_source.call(id):
			if is_instance_valid(control) and (control as Control).is_visible_in_tree():
				holes.append((get_global_transform().affine_inverse() * control.get_global_rect()).grow(2.0))
		for hole in holes:
			pieces = _without(pieces, hole)
	elif _forced:
		if _missing_since < 0:
			_missing_since = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - _missing_since > MISSING_SECONDS * 1000.0:
			push_warning("tutorial: the control of \"%s\" is missing, step passed" % id)
			_missing_since = -1
			_passed[id] = true
			_progress.next(id)
	else:
		_missing_since = -1
	while _blockers.size() < pieces.size():
		var blocker := Control.new()
		blocker.mouse_filter = MOUSE_FILTER_STOP
		add_child(blocker)
		move_child(blocker, _bubble.get_index())
		_blockers.append(blocker)
	for i in _blockers.size():
		_blockers[i].visible = i < pieces.size() and pieces[i].has_area()
		if i < pieces.size():
			_blockers[i].position = pieces[i].position
			_blockers[i].size = pieces[i].size


## `pieces` with the area of `hole` taken out.
static func _without(pieces: Array[Rect2], hole: Rect2) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for piece in pieces:
		var inner := piece.intersection(hole)
		if not inner.has_area():
			result.append(piece)
			continue
		result.append(Rect2(piece.position, Vector2(piece.size.x, inner.position.y - piece.position.y)))
		result.append(Rect2(piece.position.x, inner.end.y, piece.size.x, piece.end.y - inner.end.y))
		result.append(Rect2(piece.position.x, inner.position.y, inner.position.x - piece.position.x,
				inner.size.y))
		result.append(Rect2(inner.end.x, inner.position.y, piece.end.x - inner.end.x, inner.size.y))
	return result


## True while the touches outside the control are taken (a forced step with its control on screen).
func is_blocking() -> bool:
	return visible and _blockers.any(func(blocker: Control) -> bool: return blocker.visible)


## "Skip" ends the tutorial shown; on a single line, the button reads it.
func dismiss() -> void:
	_progress.skip(_progress.tutorial_of(_shown))
	refresh()


## "Next": the step shown is read, the one after it waits for its screen.
func advance() -> void:
	_progress.next(_shown)
	refresh()


## The step shown, "" when hidden.
func get_shown() -> String:
	return _shown


func get_line_text() -> String:
	return _line.get_plain()


func get_button() -> Button:
	return _button


## The highlighted area, empty when nothing is dimmed.
func get_focus_rect() -> Rect2:
	return _focus


func get_next_button() -> Button:
	return _next


func get_bubble() -> Control:
	return _bubble


func _show_line(step_id: String) -> void:
	var rules := _progress.rules()
	var data := rules.step(step_id)
	var single := rules.chain(_progress.tutorial_of(step_id)).size() == 1
	_line.show_cost(tr(data["text_key"]))
	_button.text = tr("ui.tutorial.ok" if single else "ui.story.skip")
	_next.visible = not single and data["target"] == "" and data["next"] != ""
	# No way out of the forced path; "Passer le tutoriel" is in the settings, for veterans.
	_button.visible = not rules.is_forced(step_id)


func _draw() -> void:
	if not _focus.has_area():
		return
	var end := _focus.end
	draw_rect(Rect2(0, 0, size.x, _focus.position.y), DIM)
	draw_rect(Rect2(0, end.y, size.x, size.y - end.y), DIM)
	draw_rect(Rect2(0, _focus.position.y, _focus.position.x, _focus.size.y), DIM)
	draw_rect(Rect2(end.x, _focus.position.y, size.x - end.x, _focus.size.y), DIM)
	draw_rect(_focus, UiPalette.GOLD, false, 2.0)
	if _forced:
		_draw_hand()


## A pixel hand pointing at the control: index up, curled fingers, thumb, a cuff. It stands under the
## control, upside down above it near the bottom of the screen, and bobs towards it.
const HAND := [
	"....kk.......",
	"...kssk......",
	"...kssk......",
	"...kssk......",
	"...kssk.kk...",
	"...kssksskk..",
	".kkkssssssk..",
	"ksskssssssk..",
	"ksssssssssk..",
	".kssssssssk..",
	"..ksssssssk..",
	"..kssssssk...",
	"...kkkkkkk...",
	"...kcccccck..",
	"...kcccccck..",
	"...kkkkkkk...",
]
const HAND_COLORS := {"k": Color("181425"), "s": Color("ffe8c8"), "c": Color("3a6ea5")}
const HAND_PIXEL := 2.0


func _draw_hand() -> void:
	var rows := HAND.size()
	var height := rows * HAND_PIXEL
	var bob := 0.0 if Motion.is_reduced() else sin(Time.get_ticks_msec() / 160.0) * 4.0
	var below := _focus.end.y + height + 12.0 < size.y
	var tip_x := clampf(_focus.get_center().x, 6.0, size.x - 26.0)
	var top := _focus.end.y + 2.0 + bob if below else _focus.position.y - 2.0 - bob - height
	for y in rows:
		var row: String = HAND[y]
		var line := y if below else rows - 1 - y
		for x in row.length():
			var code := row[x]
			if code != ".":
				draw_rect(Rect2(tip_x - 4.5 * HAND_PIXEL + x * HAND_PIXEL, top + line * HAND_PIXEL,
						HAND_PIXEL, HAND_PIXEL), HAND_COLORS[code])


func _free_slot() -> void:
	if is_instance_valid(_slot):
		_slot.custom_minimum_size.y = 0
	_slot = null


## The area covering the visible `targets`, in this control's coordinates.
func _rect_of(targets: Array[Control]) -> Rect2:
	var area := Rect2()
	for target in targets:
		if not target.is_visible_in_tree():
			continue
		var rect := get_global_transform().affine_inverse() * target.get_global_rect()
		area = rect if not area.has_area() else area.merge(rect)
	if not area.has_area():
		return area
	return area.grow(PADDING).intersection(Rect2(Vector2.ZERO, size))


## Where the highlight leaves the most room, above or below it; in the middle when nothing is.
func _place_bubble() -> void:
	_bubble.size = Vector2(size.x - 2 * MARGIN, 0)
	if _slot:
		_slot.custom_minimum_size.y = _bubble.size.y
		_bubble.position = Vector2(MARGIN,
				(get_global_transform().affine_inverse() * _slot.global_position).y)
		return
	var y := (size.y - _bubble.size.y) / 2.0
	if _focus.has_area():
		y = MARGIN if _focus.position.y >= size.y - _focus.end.y \
				else size.y - _bubble.size.y - BOTTOM_CLEARANCE
		# Never over a control left free: the settings of Home, at the top.
		for control in free_source.call(_shown):
			if is_instance_valid(control) and (control as Control).is_visible_in_tree():
				var free: Rect2 = get_global_transform().affine_inverse() * control.get_global_rect()
				if Rect2(MARGIN, y, _bubble.size.x, _bubble.size.y).intersects(free):
					y = free.end.y + MARGIN
	_bubble.position = Vector2(MARGIN, y)
