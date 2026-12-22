extends RefCounted
## The request to LunaLounge must finish while the game is paused (the result screen is shown paused).
## Uses the real transport against a tiny server on this PC, not the network.

const REPLY := "HTTP/1.1 204 No Content\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"


func run(t) -> void:
	t.check(Lounge.process_mode == Node.PROCESS_MODE_ALWAYS, "Lounge keeps running while the game is paused")

	var server := TCPServer.new()
	if server.listen(0, "127.0.0.1") != OK:
		t.check(false, "could not start the local test server")
		return
	var port := server.get_local_port()
	var transport := LoungeTransport.new()
	Lounge.add_child(transport)

	t.paused = true
	var result := {"reply": null}
	_post(transport, port, result)
	var connection: StreamPeerTCP = null
	var answered := false
	var start := Time.get_ticks_msec()
	while result["reply"] == null and Time.get_ticks_msec() - start < 5000:
		await t.physics_frame
		if connection == null and server.is_connection_available():
			connection = server.take_connection()
		if connection != null and not answered:
			connection.poll()
			if connection.get_available_bytes() > 0:
				connection.get_data(connection.get_available_bytes())
				connection.put_data(REPLY.to_utf8_buffer())
				answered = true
	t.paused = false

	t.check(result["reply"] != null, "the request finishes while the game is paused")
	t.check(result["reply"] != null and result["reply"]["status"] == 204, "the answer is read while paused")
	server.stop()
	transport.queue_free()


func _post(transport: LoungeTransport, port: int, result: Dictionary) -> void:
	result["reply"] = await transport.http("POST", "http://127.0.0.1:%d/v1/games/stop-the-ai/scores" % port,
			PackedStringArray(["Content-Type: application/json"]), '{"score":1,"rounds":1}')
