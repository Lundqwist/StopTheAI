class_name LoungeTransport
extends Node
## The real way of talking to the outside: runs the helper program and makes HTTPS requests.
## Tests use a fake with the same two methods.

signal _whoami_finished(text: String)

var _thread: Thread


## Runs `path --server <server>` and returns what it printed. Empty when the program does not exist.
func whoami(path: String, server: String) -> String:
	if path.is_empty() or not FileAccess.file_exists(path):
		return ""
	_thread = Thread.new()
	_thread.start(_run_helper.bind(path, server))
	var text: String = await _whoami_finished
	_thread.wait_to_finish()
	return text


func _run_helper(path: String, server: String) -> void:
	var output := []
	OS.execute(path, ["--server", server], output, false, false)
	_whoami_finished.emit.call_deferred(output[0] if not output.is_empty() else "")


## Returns {status, body}. Status is 0 when the server could not be reached.
func http(method: String, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = 10.0
	add_child(request)
	var verb := HTTPClient.METHOD_POST if method == "POST" else HTTPClient.METHOD_GET
	if request.request(url, headers, verb, body) != OK:
		request.queue_free()
		return {"status": 0, "body": ""}
	var done: Array = await request.request_completed
	request.queue_free()
	if done[0] != HTTPRequest.RESULT_SUCCESS:
		return {"status": 0, "body": ""}
	return {"status": done[1], "body": (done[3] as PackedByteArray).get_string_from_utf8()}
