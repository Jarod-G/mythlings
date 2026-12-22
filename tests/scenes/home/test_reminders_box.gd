extends GutTest
## The "Rappels" settings and the planning around them (#749), with a fake phone.

const NOW := 1797854400  # noon UTC
const PATH := "user://test_reminders_box.cfg"


class FakePhone:
	extends RefCounted
	signal permission_result(granted: bool)
	var allowed := false
	var planned: Array = []
	var screen := ""

	func hasPermission() -> bool:
		return allowed

	func requestPermission() -> void:
		pass

	func schedule(_id: int, at_ms: int, _title: String, _text: String, to: String) -> bool:
		planned.append([at_ms, to])
		return true

	func cancelAll() -> void:
		planned.clear()

	func takeScreen() -> String:
		return screen


var _phone: FakePhone
var _service: ReminderService


func before_each() -> void:
	DirAccess.remove_absolute(PATH)
	_phone = FakePhone.new()
	_service = ReminderService.new(DataLoader.new(), ReminderPlugin.new(_phone),
			ReminderStore.new(PATH))


func after_all() -> void:
	DirAccess.remove_absolute(PATH)


func _box() -> RemindersBox:
	var box := RemindersBox.new(_service.store, _service.plugin)
	add_child_autofree(box)
	return box


func _state() -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	data["monsters"]["ember_fox"] = {"level": 1, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	return PlayerState.from_dict(data)


func _text(kind: String) -> Array:
	return [kind, kind]


func test_off_at_first_and_refusal_switches_back_off() -> void:
	var box := _box()
	assert_false(box.get_master().button_pressed)
	box.get_master().button_pressed = true
	assert_true(_service.store.is_on())
	_phone.permission_result.emit(false)
	assert_false(box.get_master().button_pressed)
	assert_false(_service.store.is_on())
	assert_true(box.is_refusal_shown())


func test_planned_on_leaving_and_cancelled_on_opening() -> void:
	_service.leave(_state(), NOW, 0, _text)
	assert_eq(_phone.planned, [], "no permission")
	_phone.allowed = true
	_service.store.set_on(true)
	_service.leave(_state(), NOW, 0, _text)
	assert_eq(_phone.planned.size(), 1)
	assert_eq(_phone.planned[0][1], "home")
	_phone.screen = "garden"
	assert_eq(_service.open(NOW, 0), "garden")
	assert_eq(_phone.planned, [])


func test_a_switch_turned_off_is_not_planned() -> void:
	_phone.allowed = true
	_service.store.set_on(true)
	_box().get_switch("chest").button_pressed = false
	_service.leave(_state(), NOW, 0, _text)
	assert_eq(_phone.planned, [])
