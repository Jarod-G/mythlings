class_name ApkDownload
extends Node
## Downloads a new build into a file (E9-11), with its progress. A failure or a cancel leaves no
## file; the file only has its final name once complete.

signal finished(ok: bool)

const PARTIAL := ".part"

## Gives up when nothing more arrives for this long.
var stall_seconds := 30.0
var _request: HTTPRequest
var _path := ""
var _received := 0
var _still := 0.0


func _ready() -> void:
	set_process(false)


func start(url: String, path: String) -> void:
	cancel()
	_path = path
	_received = 0
	_still = 0.0
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	DirAccess.remove_absolute(path)
	_request = HTTPRequest.new()
	_request.download_file = path + PARTIAL
	_request.request_completed.connect(_on_completed)
	add_child(_request)
	if _request.request(url) != OK:
		_end.call_deferred(false)
		return
	set_process(true)


func cancel() -> void:
	if _request == null:
		return
	_close()
	DirAccess.remove_absolute(_path + PARTIAL)


## The share downloaded, 0 to 1, or -1 while the size is unknown.
func progress() -> float:
	if _request == null or _request.get_body_size() <= 0:
		return -1.0
	return clampf(float(_request.get_downloaded_bytes()) / _request.get_body_size(), 0.0, 1.0)


func _process(delta: float) -> void:
	var received := _request.get_downloaded_bytes()
	_still = 0.0 if received != _received else _still + delta
	_received = received
	if _still >= stall_seconds:
		_end(false)


func _on_completed(result: int, code: int, _headers: PackedStringArray,
		_body: PackedByteArray) -> void:
	_end(result == HTTPRequest.RESULT_SUCCESS and code == 200)


func _end(ok: bool) -> void:
	if _request == null:
		return
	# Freeing the request closes the file.
	_close()
	if ok:
		ok = DirAccess.rename_absolute(_path + PARTIAL, _path) == OK
	if not ok:
		DirAccess.remove_absolute(_path + PARTIAL)
	finished.emit(ok)


func _close() -> void:
	set_process(false)
	_request.cancel_request()
	remove_child(_request)
	_request.queue_free()
	_request = null
