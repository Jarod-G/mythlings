class_name ReminderPlugin
extends RefCounted
## The local notifications of Android (#749), over the `MythlingsReminders` plugin. Without the
## plugin (desktop, tests) it is not available: nothing is planned and every call answers false.

## The player answered the system's permission question.
signal permission_answered(granted: bool)

const PLUGIN := "MythlingsReminders"

var _plugin: Object


## `plugin` stands for the Android one in tests.
func _init(plugin: Object = null) -> void:
	_plugin = plugin
	if _plugin == null and Engine.has_singleton(PLUGIN):
		_plugin = Engine.get_singleton(PLUGIN)
	if _plugin != null and _plugin.has_signal("permission_result"):
		_plugin.connect("permission_result",
				func(granted: bool) -> void: permission_answered.emit(granted))


func is_available() -> bool:
	return _plugin != null


func has_permission() -> bool:
	return is_available() and _plugin.hasPermission()


## The answer comes with `permission_answered`.
func request_permission() -> void:
	if is_available():
		_plugin.requestPermission()


## Shows `title` and `text` at `at` (Unix seconds); a tap opens the game on `screen`.
func schedule(id: int, at: int, title: String, text: String, screen: String) -> bool:
	return is_available() and _plugin.schedule(id, at * 1000, title, text, screen)


func cancel_all() -> void:
	if is_available():
		_plugin.cancelAll()


## The screen of the reminder the player tapped, "" for none; asked once.
func take_screen() -> String:
	return str(_plugin.takeScreen()) if is_available() else ""
