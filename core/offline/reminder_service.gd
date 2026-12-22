class_name ReminderService
extends RefCounted
## Plans the reminders when the game goes to the background and cancels them when it opens (#749).

## Where a tap on each reminder leads.
const SCREENS := {Reminders.CHEST: "home", Reminders.GARDEN: "garden", Reminders.TITAN: "titan"}

var store: ReminderStore
var plugin: ReminderPlugin
var _expeditions: Expeditions
var _garden: Garden
var _titan: Titan


func _init(loader: DataLoader, the_plugin: ReminderPlugin = ReminderPlugin.new(),
		the_store: ReminderStore = ReminderStore.new()) -> void:
	plugin = the_plugin
	store = the_store
	_expeditions = Expeditions.load_from(loader)
	_garden = Garden.load_from(loader)
	_titan = Titan.load_from(loader)


## `text_of` gives [title, text] of a kind. Nothing without the plugin or the permission.
func leave(state: PlayerState, now: int, utc_offset: int, text_of: Callable) -> void:
	if not plugin.is_available():
		return
	plugin.cancel_all()
	if not plugin.has_permission():
		store.set_planned([])
		return
	var times := Reminders.ready_times(state, now, utc_offset, _expeditions, _garden, _titan)
	var planned: Array = Reminders.plan(times, utc_offset, store.enabled_kinds(), store.shown_day())
	for i in planned.size():
		var kind: String = planned[i]["kind"]
		var words: Array = text_of.call(kind)
		plugin.schedule(i + 1, planned[i]["at"], words[0], words[1], SCREENS[kind])
	store.set_planned(planned)


## Cancels what is planned; returns the screen of the reminder tapped, "" for none.
func open(now: int, utc_offset: int) -> String:
	if not plugin.is_available():
		return ""
	plugin.cancel_all()
	store.close_plan(now, utc_offset)
	return plugin.take_screen()


## The phone's offset from UTC, in seconds.
static func phone_offset() -> int:
	return int(Time.get_time_zone_from_system()["bias"]) * 60
