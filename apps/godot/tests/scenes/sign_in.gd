extends Node
# The whole game, whose player signs in with a browser: see tools/compare/run-program.ts, which is that browser. It finds
# what to do there in SAYS: yes, no, nothing, or fresh for a browser that isn't signed in. Not headless, it leaves pictures of what the menu shows.

const PATIENCE := 20.0

var main: Main
var folder := ""
var old_server := ""
var has_failed := false

func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--pictures="): folder = argument.trim_prefix("--pictures=")
		if argument.begins_with("--old="): old_server = argument.trim_prefix("--old=")
	main = load("res://game/main.tscn").instantiate()
	add_child(main)
	await run()
	print("PROGRAM ", "failed" if has_failed else "worked")
	get_tree().quit(1 if has_failed else 0)

func until(is_so: Callable, what: String) -> void:
	var began := Time.get_ticks_msec()
	while not is_so.call() and Time.get_ticks_msec() - began < PATIENCE * 1000: await get_tree().process_frame
	print("  right: " if is_so.call() else "  WRONG: ", what)
	if not is_so.call(): has_failed = true

func button(words: String, node: Node = main.ui) -> UiButton:
	if node is UiButton and node.accessibility_name == words and node.is_visible_in_tree() and not node.disabled: return node
	for child in node.get_children():
		var found := button(words, child)
		if found: return found
	return null

func press(words: String) -> void:
	await until(func() -> bool: return button(words) != null, "there is '%s'" % words)
	if button(words): button(words).pressed.emit()

func picture(called: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for i in 20: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(called + ".png"))

func run() -> void:
	var session := main.session
	var shows := func(state: String) -> Callable: return func() -> bool: return session.signing_in.get("state", "") == state
	await until(func() -> bool: return session.account != "", "the server has said who they are")
	if "--again" in OS.get_cmdline_user_args():
		await until(func() -> bool: return session.account == "signed-in" and session.person.get("name", "") != "", "still signed in after a restart")
		main.ui.show_page(&"account")
		await press("Sign out")
		await until(func() -> bool: return session.account == "guest" and session.api.cookies.is_empty(), "signed out")
		OS.set_environment("SAYS", "fresh")
		await press("Continue with Discord")
		await until(func() -> bool: return session.account == "signed-in" and session.signing_in.is_empty(), "signed in without a press in the browser")
		return
	session.update({ my_name = "Ada" })
	main.ui.show_page(&"account")
	await picture("1-guest")
	OS.set_environment("SAYS", "nothing")
	await press("Continue with Discord")
	await until(shows.call("waiting"), "waits with a code")
	await picture("2-waiting")
	await press("Open again")
	await press("Cancel")
	await until(shows.call(""), "cancelled")
	await picture("3-cancelled")
	OS.set_environment("SAYS", "no")
	await press("Continue with Discord")
	await until(shows.call("over"), "someone said no")
	await picture("4-over")
	OS.set_environment("SAYS", "nothing")
	await press("Continue with Discord")
	await until(shows.call("waiting"), "waits again")
	# Ten minutes later
	session.accounts.program.ends_at = 0
	await until(shows.call("over"), "expired")
	var origin := session.api.origin
	session.api.origin = "http://127.0.0.1:1"
	await press("Continue with Discord")
	await until(shows.call("failed"), "no server")
	await picture("5-failed")
	session.api.origin = old_server
	await press("Continue with Discord")
	await until(shows.call("too_old"), "a server that can't do that")
	await picture("6-too-old")
	session.api.origin = origin
	# At a camp this time, where they go on as who they are
	session.join({})
	await until(func() -> bool: return session.phase == "playing", "plays as a guest")
	var was := session.you
	var pose := main.world.player.pose()
	pose.x += 4
	pose.z += 3
	pose.y = Here.land.floor_height(pose.x, pose.z)
	main.world.player.move_to(pose)
	await get_tree().create_timer(0.5).timeout
	main.ui.show_page(&"account")
	await press("Continue with Discord")
	await until(shows.call("waiting"), "waits at the camp")
	await picture("7-at-a-camp")
	OS.set_environment("SAYS", "yes")
	await press("Open again")
	await until(func() -> bool: return session.account == "signed-in" and session.signing_in.is_empty(), "signed in")
	await until(func() -> bool: return session.you != was and session.phase == "playing" and not session.is_moving and session.players.size() == 1, "still there, once")
	var now := main.world.player.pose()
	await until(func() -> bool: return Vector2(now.x - pose.x, now.z - pose.z).length() < 0.5, "in the same place")
	await until(func() -> bool: return not session.friends.is_empty(), "with their friends")
	main.ui.show_page(&"account")
	await picture("8-signed-in")
