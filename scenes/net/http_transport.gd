class_name HttpTransport
extends Node
## The network side of `core/net/` (E6-1): one `HTTPRequest` per call, no addon.

const TIMEOUT_SECONDS := 10.0


## {status, body}; status 0 when the server could not be reached.
func send(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = TIMEOUT_SECONDS
	add_child(request)
	var reply := {"status": 0, "body": ""}
	if request.request(url, headers, method, body) == OK:
		var done: Array = await request.request_completed
		if done[0] == HTTPRequest.RESULT_SUCCESS:
			reply = {"status": done[1], "body": (done[3] as PackedByteArray).get_string_from_utf8()}
	request.queue_free()
	return reply
