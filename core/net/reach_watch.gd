class_name ReachWatch
extends RefCounted
## Wraps a transport and tells when a request succeeds, so that the "offline" banner never
## outlives the proof that the phone is online (#667).

signal reached


var _transport: Callable


func _init(transport: Callable) -> void:
	_transport = transport


func send(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	var reply: Dictionary = await _transport.call(method, url, headers, body)
	if reply["status"] >= 200 and reply["status"] < 300:
		reached.emit()
	return reply
