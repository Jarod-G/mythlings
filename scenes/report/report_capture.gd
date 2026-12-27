class_name ReportCapture
extends RefCounted
## The picture of a problem report (C6 §6) and what the phone says of itself. Display only.

## Controls showing a pseudo join this group: they are covered on the picture.
const PRIVATE_GROUP := &"report_private"


## The screen as last drawn, private areas covered, as base64 JPEG; "" without a renderer. `words`
## are the player's own texts (name, team names): every control showing one is covered.
static func take(viewport: Viewport, words: PackedStringArray) -> String:
	if DisplayServer.get_name() == "headless":
		return ""
	var shot := viewport.get_texture().get_image()
	if shot == null:
		return ""
	var scale := Vector2(shot.get_size()) / viewport.get_visible_rect().size
	var masks: Array = private_areas(viewport, words).map(func(area: Rect2) -> Rect2:
		return Rect2(area.position * scale, area.size * scale))
	return ProblemReport.encode_picture(shot, masks)


## In canvas coordinates: the group, every typed field, e-mails and `words`.
static func private_areas(root: Node, words: PackedStringArray) -> Array[Rect2]:
	var areas: Array[Rect2] = []
	_walk(root, words, areas)
	return areas


static func android_version() -> String:
	return OS.get_version() if OS.get_name() == "Android" else ""


static func device_model() -> String:
	return OS.get_model_name() if OS.get_name() == "Android" else ""


static func _walk(node: Node, words: PackedStringArray, areas: Array[Rect2]) -> void:
	if (node is CanvasItem or node is CanvasLayer) and not node.visible:
		return
	var control := node as Control
	if control and _is_private(control, words):
		areas.append(control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size))
	for child in node.get_children(true):
		_walk(child, words, areas)


static func _is_private(control: Control, words: PackedStringArray) -> bool:
	if control.is_in_group(PRIVATE_GROUP) or control is LineEdit or control is TextEdit:
		return true
	var shown: Variant = control.get("text")
	if not shown is String or shown.is_empty():
		return false
	if shown.contains("@"):
		return true
	for word in words:
		if word.length() > 1 and shown.containsn(word):
			return true
	return false
