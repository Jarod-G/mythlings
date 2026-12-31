class_name LayoutCheck
extends RefCounted
## What an eye sees at once and a size test does not (30/12): two texts on each other, a text cut by
## a panel or a button drawn over it, a text or a button leaving the screen. Works on what is shown
## now. A text wholly under a panel is behind a page or a popup, which is normal.

## Overlaps up to this many pixels are outlines and rounding.
const SLACK := 4.0
## From this opacity a box hides what is under it.
const OPAQUE := 0.45

var _texts: Array[Dictionary] = []  # {node, rect, order}
var _boxes: Array[Dictionary] = []  # {node, rect, order}
var _problems := PackedStringArray()
var _order := 0
var _screen := Rect2()


## The problems shown under `root`, in a screen of `size`; empty when all is well.
static func run(root: Node, size: Vector2) -> PackedStringArray:
	var check := LayoutCheck.new()
	check._screen = Rect2(Vector2.ZERO, size)
	check._walk(root, check._screen, false, 0)
	check._judge()
	return check._problems


func _walk(node: Node, clip: Rect2, scrolled: bool, z: int) -> void:
	# A notice passes over the page and goes.
	if node is Toast:
		return
	if node is CanvasItem:
		var item := node as CanvasItem
		if not item.visible or item.modulate.a < 0.1 or item.self_modulate.a < 0.1:
			return
		z = item.z_index + (z if item.z_as_relative else 0)
	if node is Control:
		var control := node as Control
		_order += 1
		_look(control, clip, scrolled, z * 100000 + _order)
		if control.clip_contents or control is ScrollContainer:
			clip = clip.intersection(control.get_global_rect())
			scrolled = scrolled or control is ScrollContainer
	for child in node.get_children():
		_walk(child, clip, scrolled, z)


func _look(control: Control, clip: Rect2, scrolled: bool, order: int) -> void:
	var rect := control.get_global_rect()
	if _is_box(control) and rect.intersects(clip):
		_boxes.append({"node": control, "rect": rect.intersection(clip), "order": order})
	var text := _text_rect(control)
	if not text.has_area():
		return
	var shown := text.intersection(clip)
	if not shown.has_area():
		return
	if not scrolled and not _screen.grow(SLACK).encloses(text):
		_problems.append("%s leaves the screen" % _name(control))
	_texts.append({"node": control, "rect": shown, "order": order})


func _judge() -> void:
	var seen: Array[Dictionary] = []
	for text in _texts:
		var covered := false
		var cut := ""
		for box in _boxes:
			if box["order"] < text["order"] or _related(box["node"], text["node"]):
				continue
			if box["rect"].grow(1.0).encloses(text["rect"]):
				covered = true
				break
			if _deep(box["rect"], text["rect"]):
				cut = _name(box["node"])
		if covered:
			continue
		if cut != "":
			_problems.append("%s is cut by %s" % [_name(text["node"]), cut])
		for other in seen:
			if _deep(other["rect"], text["rect"]):
				_problems.append("%s is over %s" % [_name(text["node"]), _name(other["node"])])
		seen.append(text)


static func _deep(a: Rect2, b: Rect2) -> bool:
	var both := a.intersection(b)
	return both.size.x > SLACK and both.size.y > SLACK


static func _related(a: Node, b: Node) -> bool:
	return a.is_ancestor_of(b) or b.is_ancestor_of(a)


static func _is_box(control: Control) -> bool:
	if control is ColorRect:
		return (control as ColorRect).color.a >= OPAQUE
	var box: StyleBox = null
	if control is PanelContainer or control is Panel:
		box = control.get_theme_stylebox(&"panel")
	elif control is Button and not (control as Button).flat:
		box = control.get_theme_stylebox(&"normal")
	if box is StyleBoxFlat:
		return (box as StyleBoxFlat).bg_color.a >= OPAQUE and (box as StyleBoxFlat).draw_center
	return box is StyleBoxTexture


## Where the letters are, not the whole label.
static func _text_rect(control: Control) -> Rect2:
	var rect := Rect2()
	if control is Label:
		var label := control as Label
		for i in label.text.length():
			var letter := label.get_character_bounds(i)
			if letter.has_area() and label.text[i] != " ":
				rect = letter if not rect.has_area() else rect.merge(letter)
	elif control is RichTextLabel:
		var rich := control as RichTextLabel
		if rich.get_parsed_text().strip_edges() != "":
			rect = Rect2(Vector2.ZERO, Vector2(rich.size.x, minf(rich.get_content_height(), rich.size.y)))
			# The width is the line's, not the letters': only its middle is sure to hold some.
			rect = rect.grow_individual(-rich.size.x * 0.3, 0.0, -rich.size.x * 0.3, 0.0)
	elif control is Button and (control as Button).text != "":
		var button := control as Button
		var wide := button.get_theme_font(&"font").get_string_size(button.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size(&"font_size"))
		if button.alignment == HORIZONTAL_ALIGNMENT_CENTER and button.icon == null \
				and button.autowrap_mode == TextServer.AUTOWRAP_OFF:
			rect = Rect2((button.size - wide) / 2.0, wide)
	return control.get_global_transform() * rect if rect.has_area() else rect


static func _name(control: Node) -> String:
	var text: Variant = control.get("text")
	if text is String and text != "":
		return "\"%s\"" % (text as String).left(28).replace("\n", " ")
	return "%s %s" % [control.get_class(), control.name]
