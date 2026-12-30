extends Node
# Someone at a camp that others come to and leave, for tools/discord/check.ts. It has no checks of its own.

func _ready() -> void:
	var session := Session.new(Storage.new("user://test-discord-player"), ServerAddress.LIVE)
	session.update({ phase = "playing", you = "0", camp = { about = Camps.EVERYONES_CAMP } })
	var status := DiscordStatus.new(session)
	add_child(status)
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 45_000:
		var players := {}
		for i in 1 + (Time.get_ticks_msec() - from) / 6000: players[str(i)] = { isOwner = false }
		session.players = players
		await get_tree().create_timer(0.1).timeout
	get_tree().quit()
