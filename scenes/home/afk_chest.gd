class_name AfkChest
extends Button
## The chest of the AFK gains on Home (E10-13): the gold waiting, a red "!" when there is
## something to collect. Display only: the gains come from `Expeditions`.

const BADGE_SIZE := 24.0

var _badge := Badge.new()


func _init() -> void:
	theme_type_variation = &"NavButton"
	icon = UiIcons.texture("mode_expeditions", 24)
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	text = "0"
	_badge.show_alert()
	_badge.hide()
	_badge.set_anchors_preset(PRESET_TOP_RIGHT)
	_badge.offset_left = -BADGE_SIZE
	_badge.offset_top = -8.0
	add_child(_badge)


## `gains` as `Expeditions.pending` returns them.
func show_gains(gains: Dictionary) -> void:
	text = NumberFormat.compact(gains["gold"])
	_badge.visible = not Expeditions.is_nothing(gains)


func is_claimable() -> bool:
	return _badge.visible
