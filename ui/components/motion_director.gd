class_name MotionDirector
extends Node
## Gives every screen under a root its moves (E10-12), those built later included: buttons squash
## and bounce and their monsters hop, panels over a dim background pop in, badges wiggle when they
## appear, scrollbars fade out. Display only.

var _root: Node


## Watches `root`, which this node must be a child of.
func watch(root: Node) -> void:
	_root = root
	for node in root.find_children("*", "Control", true, false):
		_attach(node)
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if _root.is_ancestor_of(node):
		_attach(node)


func _attach(node: Node) -> void:
	# Checked again each time: a card built before its screen was moved into a list (E10-31).
	if node is BaseButton or node is PanelContainer:
		_let_drags_scroll(node)
	if node.has_meta(&"motion_attached"):
		return
	node.set_meta(&"motion_attached", true)
	if node is BaseButton:
		var button: BaseButton = node
		button.button_down.connect(Motion.press.bind(button))
		button.button_up.connect(Motion.release.bind(button))
		button.pressed.connect(_hop_monsters.bind(button))
	elif node is ScrollContainer:
		ScrollFade.attach(node)
	elif node is Badge:
		_on_shown(node, Motion.wiggle.bind(node))
	elif node is PanelContainer and node.get_parent() is ColorRect:
		_on_shown(node.get_parent(), Motion.pop_in.bind(node))


## Calls `move` each time `control` appears.
func _on_shown(control: Control, move: Callable) -> void:
	control.visibility_changed.connect(func() -> void:
		if control.is_visible_in_tree():
			move.call())


func _hop_monsters(button: BaseButton) -> void:
	for portrait: MonsterPortrait in button.find_children("*", "MonsterPortrait", true, false):
		portrait.hop()


## A card in a scrolling list (a button or a panel) lets a drag through to the list (E10-58): a
## button's press is cancelled once the list starts to scroll, a tap still presses it. Done here for
## every card, not per screen.
func _let_drags_scroll(card: Control) -> void:
	if card.mouse_filter != Control.MOUSE_FILTER_STOP:
		return
	var parent := card.get_parent()
	while parent:
		if parent is ScrollContainer:
			card.mouse_filter = Control.MOUSE_FILTER_PASS
			return
		parent = parent.get_parent()
