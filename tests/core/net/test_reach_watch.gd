extends GutTest
## #667: any successful request proves the phone is online.

var _status := 0


func _transport(_m: int, _u: String, _h: PackedStringArray, _b: String) -> Dictionary:
	return {"status": _status, "body": "x"}


func test_only_a_success_counts_and_the_reply_is_passed_on() -> void:
	var watch := ReachWatch.new(_transport)
	watch_signals(watch)
	for status: int in [0, 404, 500]:
		_status = status
		await watch.send(HTTPClient.METHOD_GET, "u", PackedStringArray(), "")
	assert_signal_not_emitted(watch, "reached")
	_status = 201
	var reply := await watch.send(HTTPClient.METHOD_POST, "u", PackedStringArray(), "")
	assert_eq(reply, {"status": 201, "body": "x"})
	assert_signal_emit_count(watch, "reached", 1)
