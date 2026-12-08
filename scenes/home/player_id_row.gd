class_name PlayerIdRow
extends HBoxContainer
## Réglages > Compte (E10-65): the player id, short, and a button copying the whole id for support.
## Hidden while the game has no online account yet.

const SHORT := 8

## Returns the full id, "" without an account; set by the owner.
var id_source: Callable = func() -> String: return ""
var _label := Label.new()
var _copy := Button.new()
var _id := ""


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_label.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	add_child(_label)
	_copy.text = tr("ui.settings.copy_id")
	_copy.custom_minimum_size = Vector2(0, 48)
	_copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_id)
		Toast.show_on(Toast.host_of(self), tr("ui.toast.id_copied")))
	add_child(_copy)
	refresh()


func refresh() -> void:
	_id = id_source.call()
	visible = _id != ""
	_label.text = tr("ui.settings.player_id") % _id.left(SHORT).to_upper()
	_copy.text = tr("ui.settings.copy_id")


func get_text() -> String:
	return _label.text


func get_copy_button() -> Button:
	return _copy
