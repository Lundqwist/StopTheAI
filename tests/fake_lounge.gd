class_name FakeLounge
extends RefCounted
## Stands in for the helper program and the server in tests: nothing goes over the network.

var whoami_reply := ""
var scores_status := 200
var scores_body := '{"entries":[]}'
var submit_status := 204
## Every call: ["whoami", path, server] or [method, url, headers, body].
var calls: Array = []


## Makes the Lounge autoload use a new fake. Returns the fake.
static func install(whoami_reply := "") -> FakeLounge:
	var fake := FakeLounge.new()
	fake.whoami_reply = whoami_reply
	Lounge.transport = fake
	Lounge.whoami_path = "fake-helper"
	Lounge.server = "https://lounge.test"
	Lounge.state = "unknown"
	Lounge.player_name = ""
	Lounge.scores = []
	Lounge.scores_ok = false
	return fake


func whoami(path: String, server: String) -> String:
	calls.append(["whoami", path, server])
	return whoami_reply


func http(method: String, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	calls.append([method, url, headers, body])
	if method == "GET":
		return {"status": scores_status, "body": scores_body}
	return {"status": submit_status, "body": ""}


func calls_to(method: String) -> Array:
	return calls.filter(func(c): return c[0] == method)
