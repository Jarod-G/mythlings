class_name RemindersBox
extends VBoxContainer
## The "Rappels" section of the settings (#749): the master switch, then one per reminder. Turning it
## on asks Android's permission; refused, it goes back off with a short explanation. Display only.

var _store: ReminderStore
var _plugin: ReminderPlugin
var _master := CheckButton.new()
var _kinds := VBoxContainer.new()
var _refused := Label.new()
var _card := SettingsCard.new()


func _init(store: ReminderStore, plugin: ReminderPlugin) -> void:
	_store = store
	_plugin = plugin
	add_theme_constant_override("separation", 8)


func _ready() -> void:
	add_child(SettingsCard.title(tr("ui.reminder.section")))
	add_child(_card)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", SettingsCard.GAP)
	_card.add_row(rows)
	_add_switch(rows, _master, "ui.reminder.on",
			_store.is_on() and _plugin.has_permission(), _on_master)
	rows.add_child(_kinds)
	_kinds.add_theme_constant_override("separation", SettingsCard.GAP)
	for kind in Reminders.KINDS:
		_add_switch(_kinds, CheckButton.new(), "ui.reminder.%s.switch" % kind,
				_store.is_kind_on(kind),
				func(on: bool) -> void: _store.set_kind_on(kind, on))
		_kinds.get_child(-1).set_meta(&"kind", kind)
	_refused.theme_type_variation = &"SmallLabel"
	_refused.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_refused.text = tr("ui.reminder.refused")
	_refused.hide()
	add_child(_refused)
	_kinds.visible = _master.button_pressed
	_plugin.permission_answered.connect(_on_permission)


func get_master() -> CheckButton:
	return _master


func get_switch(kind: String) -> CheckButton:
	for child in _kinds.get_children():
		if child.get_meta(&"kind") == kind:
			return child
	return null


func is_refusal_shown() -> bool:
	return _refused.visible


func _add_switch(parent: Control, button: CheckButton, key: String, on: bool,
		toggled_to: Callable) -> void:
	button.text = tr(key)
	button.button_pressed = on
	SettingsCard.dress_switch(button)
	button.toggled.connect(toggled_to)
	parent.add_child(button)


func _on_master(on: bool) -> void:
	_refused.hide()
	_store.set_on(on)
	_kinds.visible = on
	if on and not _plugin.has_permission():
		_plugin.request_permission()


func _on_permission(granted: bool) -> void:
	if granted:
		return
	_master.set_pressed_no_signal(false)
	_store.set_on(false)
	_kinds.hide()
	_refused.show()
