extends "res://tests/checks.gd"
# Where a browser brings the sign-in to, when others on this computer knock there as well

const GRANT := "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMN_-0"

var door: SignInDoor
var port := 0
var taken: Array[String] = []

func run() -> void:
	door = SignInDoor.new(func(grant: String) -> String:
		taken.append(grant)
		await create_timer(0.05).timeout
		return "https://example.test/link/done")
	port = door.open()
	is_true(port >= 1024, "somewhere free")
	var led := "HTTP/1.1 302 Found\r\nLocation: https://example.test/link/done\r\n"
	is_true((await ask(["GET /?grant=%s HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n" % GRANT])).begins_with(led), "leads on")
	is_equal(taken, [GRANT], "with what was brought")
	taken.clear()
	is_true((await ask(["GET /?gra", "nt=%s HTTP/1.1\r\nHo" % GRANT, "st: 127.0.0.1\r\n", "\r\n"])).begins_with(led), "in pieces")
	taken.clear()
	for wrong: String in [
		"GET / HTTP/1.1\r\n\r\n", "GET /favicon.ico HTTP/1.1\r\n\r\n", "GET /?grant=short HTTP/1.1\r\n\r\n", "POST /?grant=%s HTTP/1.1\r\n\r\n" % GRANT,
		"GET /?grant=%s%%0d%%0a HTTP/1.1\r\n\r\n" % GRANT, "GET /?grant=%s&more HTTP/1.1\r\n\r\n" % GRANT, "\u0001\u0002\r\n\r\n",
	]: is_true((await ask([wrong])).begins_with("HTTP/1.1 404"), "nothing for " + wrong.c_escape().left(40))
	is_equal(await ask(["x".repeat(SignInDoor.LONGEST + 1)]), "", "nor for someone who never ends")
	is_equal(taken, [] as Array[String], "none of which brings anything")
	# Browsers do that, to be quicker later
	var quiet: Array[StreamPeerTCP] = []
	for i in 5: quiet.append(come())
	is_true((await ask(["GET /?grant=%s HTTP/1.1\r\n\r\n" % GRANT])).begins_with(led), "next to others who say nothing")
	door.step(Time.get_ticks_msec() + SignInDoor.PATIENCE * 2)
	is_equal(door._callers.size(), 0, "who aren't waited for")
	door.close()
	is_equal(await ask(["GET /?grant=%s HTTP/1.1\r\n\r\n" % GRANT]), "", "closed")

func come() -> StreamPeerTCP:
	var line := StreamPeerTCP.new()
	line.connect_to_host(SignInDoor.HERE, port)
	return line

func ask(pieces: Array) -> String:
	var line := come()
	var said := ""
	for i in 240:
		await process_frame
		door.step(Time.get_ticks_msec())
		line.poll()
		if line.get_status() == StreamPeerSocket.STATUS_CONNECTING: continue
		if line.get_status() != StreamPeerSocket.STATUS_CONNECTED: break
		if pieces and i % 5 == 0: line.put_data(str(pieces.pop_front()).to_utf8_buffer())
		if line.get_available_bytes() > 0: said += line.get_string(line.get_available_bytes())
	return said
