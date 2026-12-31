class_name PawfireGame
extends UiGame
# What the interface asks for, done by the session, or by the world where it's about what the player sees and does there. The main
# scene makes one, gives it the world, and sets it as `Ui.game`.

# How strong a controller shakes, with its quick and its heavy motor, and how long, in seconds
const RUMBLE := { quick = 0.8, heavy = 0.5, lasts = 0.26 }
# How long a phone does, in ms
const BUZZ := 180
# How often it's asked how long the server takes while someone looks at that, in ms
const DELAY_EVERY := 2000
# How long a picture from Discord may take, in seconds
const TIMEOUT := 20.0
# And when to ask for it again if nobody answered
const PICTURE_AGAIN := 15.0
const UNHEARD := "This may not have arrived: \"%s\""
const UNHEARD_BY := "This may not have reached %s: \"%s\""
const TOO_QUICK := "That's a lot at once. Try again in a moment."

var session: Session
# The World. It has a `player`, `controls` and a `table`.
var world: Object

var _asked_delay_at := -DELAY_EVERY
# By their addresses, null while they are on their way or if there are none
var _pictures := {}
# Who wants to hear once one is there, by the same
var _waits_for := {}

func _init(its_session: Session, its_world: Object = null) -> void:
	session = its_session
	world = its_world

func play_sound(name: StringName) -> void: InterfaceSounds.play(name)
func set_menu_open(on: bool) -> void: world.set_menu_open(on)

# Whoever builds the page tells it where the terms are, or doesn't. With the program, the page to sign in on has them, but Steam needs none.
func website() -> String:
	if has_steam() and session.api.origin == ServerAddress.LIVE: return ServerAddress.SITE
	if not OS.has_feature("web"): return ""
	var link: JavaScriptObject = JavaScriptBridge.get_interface("document").querySelector("link[rel=terms-of-service]")
	return str(link.href).trim_suffix("/terms") if link else ""

# --- Going somewhere
func set_target(target: Dictionary) -> void: session.camp_calls.set_target(target)
func join(target: Dictionary) -> void: session.join(target)
func move(target: Dictionary) -> void: session.move_to_camp(target)
func leave() -> void: session.leave()
func respawn() -> void: world.respawn()
func quit() -> void: Ending.begin(world.get_tree())

# --- Camps
func read_camps() -> void:
	var answer: Variant = await session.camp_calls.list()
	UiState.the.change({ &"camps": answer, &"is_camps_unreachable": false } if answer is Dictionary else { &"is_camps_unreachable": true })
func invite_to(code: String) -> String: return session.camp_calls.invite_to(code)
func read_own_camp() -> Variant: return await session.camp_calls.read_own()
func change_own_camp(details: Dictionary, changes: Array) -> bool: return await session.camp_calls.change_own(details, changes)
func make_camp(details: Dictionary, changes: Array) -> Dictionary: return await session.camp_calls.make(details, changes)
func recode_camp(own: Dictionary) -> String:
	var problem := await session.camp_calls.recode(own)
	if not problem: await read_camps()
	return problem
func change_details(details: Dictionary) -> void: session.change_details(details)
func change_sky(change: Dictionary) -> void: session.change_sky(change)
func now() -> float: return session.now()

# --- The player's character
func change_name(name: String) -> void: session.update({ my_name = name })
func change_look(parts: Dictionary) -> void: session.wardrobe.change(parts)
func set_species(species: String) -> void: session.wardrobe.set_species(species)
func set_hat(hat: String) -> void: session.wardrobe.set_hat(hat)
func set_glasses(glasses: String) -> void: session.wardrobe.set_glasses(glasses)
func set_face(face: String) -> void: session.wardrobe.set_face(face)
func set_clothes(clothes: String) -> void: session.wardrobe.set_clothes(clothes)
func set_back(back: String) -> void: session.wardrobe.set_back(back)
func set_eyes(color: String) -> void: session.wardrobe.set_eyes(color)
func keep_look() -> void: session.wardrobe.keep()
func drop_look(look: Dictionary) -> void: session.wardrobe.drop(look)
func set_posing(on: bool) -> void: world.set_posing(on)
func try_floatie(on: bool) -> void: world.try_floatie(on)
func try_light(on: bool) -> void: world.try_light(on)
func look_behind(on: bool) -> void: world.view.look_behind(on)
func set_menu_size(left: float, bottom: float, top: float) -> void: world.set_menu_size(left, bottom, top)
func picture_of(look: Dictionary, then: Callable) -> Texture2D: return world.picture_of(look, then)
func picture_of_find(find: String, is_known: bool, then: Callable) -> Texture2D: return world.picture_of_find(find, is_known, then)

# --- The account
func sign_in() -> void: session.accounts.sign_in()
func open_sign_in() -> void: session.accounts.program.open()
func cancel_sign_in() -> void: session.accounts.program.cancel()
func has_steam() -> bool: return is_on_steam() and session.takes_steam
func is_on_steam() -> bool: return session.steam != null and session.steam.line.is_open()
func has_screen_keyboard() -> bool: return is_on_steam() and session.steam.line.is_big()
func steam_name() -> String: return session.steam.line.name_of_player() if session.steam else ""
func sign_in_with_steam() -> void: session.steam.sign_in.start()
func connect_steam() -> void: session.steam.sign_in.connect_steam()
func connect_discord() -> void: session.steam.sign_in.connect_discord()
func open_connect() -> void: session.steam.sign_in.open()
func cancel_connect() -> void: session.steam.sign_in.cancel()
func disconnect_from(place: String) -> String: return await session.accounts.disconnect_from(place)
func sign_out() -> bool: return await session.accounts.sign_out()
func delete_account() -> bool: return await session.accounts.delete_account()
func download_data() -> String: return await session.accounts.download_data()
func change_privacy(changes: Dictionary) -> bool: return await session.accounts.change_privacy(changes)

func picture_at(address: String, then: Callable) -> Texture2D:
	# Null for one that isn't there anymore
	if _pictures.has(address) and not _waits_for.has(address): return _pictures[address]
	var all: Array = _waits_for.get_or_add(address, [])
	if then not in all: all.append(then)
	if not _pictures.has(address):
		_pictures[address] = null
		_fetch_picture(address)
	return null

# Not with the session's own `Api`, as nobody else gets to see who is signed in here
func _fetch_picture(address: String) -> void:
	var request := HTTPRequest.new()
	# The browser has unpacked what comes already
	request.accept_gzip = not OS.has_feature("web")
	request.timeout = TIMEOUT
	session.add_child(request)
	var answer: Array = [HTTPRequest.RESULT_CANT_CONNECT]
	if request.request(address) == OK: answer = await request.request_completed
	request.queue_free()
	if answer[0] == HTTPRequest.RESULT_SUCCESS:
		var image := Image.new()
		if answer[1] != HTTPClient.RESPONSE_OK or image.load_png_from_buffer(answer[3]) != OK:
			_waits_for.erase(address)
			return
		image.generate_mipmaps()
		_pictures[address] = ImageTexture.create_from_image(image)
	else:
		# Nobody answered, such as right after the computer woke up. Whoever still shows it asks once more.
		await session.get_tree().create_timer(PICTURE_AGAIN).timeout
		_pictures.erase(address)
	var all: Array = _waits_for[address]
	_waits_for.erase(address)
	for then: Callable in all: if then.is_valid(): then.call()

# --- Friends
func read_friends() -> void: session.friend_calls.read()
func accept_friend(id: String) -> bool: return await session.friend_calls.accept(id)
func drop_friend(id: String) -> bool: return await session.friend_calls.drop(id)
func invite_friend(id: String) -> bool: return await session.friend_calls.invite(id)
func block_friend(id: String) -> bool: return await session.friend_calls.block(id)
func unblock(id: String) -> bool: return await session.friend_calls.unblock(id)
func ask_player(player: String, name: String) -> void: session.friend_calls.ask(player, name)
func block_player(player: String, name: String) -> void: session.friend_calls.block_player(player, name)
func unblock_player(player: String, name: String) -> void: session.friend_calls.unblock_player(player, name)

# --- The party
func create_party() -> bool: return await session.party_calls.create()
func leave_party() -> bool: return await session.party_calls.leave()
func end_party() -> bool: return await session.party_calls.end()
func set_party_public(on: bool) -> bool: return await session.party_calls.set_public(on)
func set_comes_along(on: bool) -> bool: return await session.party_calls.set_comes_along(on)
func call_party() -> bool: return await session.party_calls.call_all()
func go_to_leader() -> void: session.party_calls.go_to_leader()
func promote_member(id: String) -> bool: return await session.party_calls.promote(id)
func remove_member(id: String) -> bool: return await session.party_calls.remove(id)
func invite_to_party(id: String, name: String, look := {}) -> bool: return await session.party_calls.invite(id, name, look)
func join_party(id: String, name: String, look := {}) -> bool: return await session.party_calls.join(id, name, look)
func join_party_of(id: String, name: String) -> bool: return await session.party_calls.join_party_of(id, name)
func decline_party(id: String) -> bool: return await session.party_calls.decline(id)
func read_public_parties() -> Variant: return await session.party_calls.read_public()

# --- Looking after the game or a camp
func read_moderation() -> Dictionary: return await session.moderation.read()
func take_measure(target: Dictionary, name: String, asked: Dictionary, look: Variant = null) -> bool: return await session.moderation.take_measure(target, name, asked, look)
func lift_measure(id: String) -> bool: return await session.moderation.lift_measure(id)
func close_report(id: String) -> bool: return await session.moderation.close_report(id)
func read_report_sound(id: String) -> PackedByteArray: return await session.moderation.read_report_sound(id)
func pick_game_moderator(player: String, name: String, typed: String) -> void: await session.moderation.pick_game_moderator(player, name, typed)
func drop_game_moderator(id: String) -> bool: return await session.moderation.drop_game_moderator(id)
func read_benchmarks() -> Variant: return await session.benchmarks.read()
func read_benchmark(id: String) -> String: return await session.benchmarks.read_one(id)
func drop_benchmark(id: String) -> bool: return await session.benchmarks.drop(id)
func read_staff_history(kind: String, name: String, before: String) -> Dictionary: return await session.moderation.read_history(kind, name, before)
func report(player: String, name: String, reason: String, note: String) -> void: session.moderation.report(player, name, reason, note)
func send_out(player: String, name: String, stays: bool) -> void: session.camp_team.send_out(player, name, stays)
func read_kept_out(camp: String) -> Variant: return await session.camp_team.read_kept_out(camp)
func let_in(camp: String, id: String) -> bool: return await session.camp_team.let_in(camp, id)
func pick_camp_moderator(player: String, name: String) -> void: session.camp_team.pick(player, name)
func drop_camp_moderator(id: String, name: String, camp: String) -> void: await session.camp_team.drop(id, name, camp)
func stop_helping(camp: String) -> bool: return await session.camp_team.resign(camp)
func read_camp_moderators(camp: String) -> Variant: return await session.camp_team.read(camp)
func read_camp_history(camp: String, before: String) -> Dictionary: return await session.camp_team.read_history(camp, before)
func set_hidden(on: bool) -> void: session.set_hidden(on)
# Taking off has to wait for the server, but not coming down, so it's up to whoever moves the player
func set_flying(on: bool) -> void: world.player.flight.fly(on)
func go_to(player: String) -> void: session.go_to(player)
func look_into(its_report: String) -> void: session.look_into(its_report)
func bring(player: String) -> void: session.bring(player)
func announce(text: String) -> void: session.announce(text)

# --- The chat
func is_heard() -> bool: return session.line_anywhere() != null and session.line_anywhere().is_heard()
func write(on: bool, player: String) -> void: session.write(on, player)
func say(text: String) -> void:
	_follow_text()
	session.say(text)
func whisper(text: String, player: String) -> void:
	_follow_text()
	session.say(text, player)
func say_action(text: String) -> void:
	_follow_text()
	session.say_action(text)
func roll(of: String) -> void: session.roll(of)
func say_to_friend(text: String, friend: String) -> void:
	_follow_text()
	session.say_to_friend(text, friend)
func say_to_party(text: String) -> void:
	_follow_text()
	session.say_to_party(text)

# Nothing that the player writes vanishes without a word
func _follow_text() -> void:
	var line := session.line_anywhere()
	if line and not line.unheard.is_connected(_tell_unheard): line.unheard.connect(_tell_unheard)
# It's said a moment later, as whoever leaves takes only some of the chat along
func _tell_unheard(event: Dictionary) -> void:
	var to: Variant = event.get("to")
	var reader: String = session.players[to].name if session.players.has(to) else "the party" if event.type == "party-chat" else ""
	if event.type == "friend-chat": for friend: Dictionary in session.friends.get("friends", []): if friend.id == to: reader = friend.name
	session.chat.fail.call_deferred((UNHEARD_BY % [reader, event.text]) if reader else UNHEARD % event.text)

func add_line(title: String, text: String, tone := "") -> void: session.chat.add_line(title, text, tone)
func add_about(id: String, name: String, text: String, tone := "") -> void: session.chat.add_about(session.chat.who_is(id, name), text, tone)
func has_account() -> bool: return session.friend_calls.has_account()
func has_parties() -> bool: return session.party_calls.has_parties()
func is_barred(from: String) -> bool: return session.moderation.is_barred(from)
func is_too_quick(whom: StringName) -> bool:
	if session.paces[whom].has_room(ServerClock.here()): return false
	session.chat.fail(TOO_QUICK)
	return true
func relation_to(id: String) -> String: return session.friend_calls.relation_to(id)
func is_blocking() -> bool: return session.friend_calls.is_blocking()

# --- Playing
func emote(name: String, its_move := "") -> void: world.player.emote(StringName(name), its_move)
func stop_emote() -> void: world.player.stop_emote()
func current_emote() -> String: return String(world.player.emote_now())
func pace() -> StringName:
	if not world.controls.direction(): return &""
	return &"run" if world.player.speed > lerpf(Movement.WALK_SPEED, Movement.RUN_SPEED, 0.5) else &"walk"
func is_on_foot() -> bool: return world.player.water.sinking < 0 and not world.player.water.is_in_it() and not world.player.flight.phase and not world.player.is_busy()
func jump() -> void: world.controls.jump()
func sink(is_down: bool) -> void: world.controls.sink(is_down)
func snowball() -> void: world.player.snow.make_or_throw()
func is_throwing() -> bool: return world.me.thrower.phase == &"throw"
func set_light(on: bool) -> void: world.set_light(on)
func toggle_floatie() -> void: world.player.offers.toggle_floatie()
func set_away(on: bool) -> void: world.player.set_away(on)
func take_offer() -> void: world.player.offers.take()
func keep_neighbor(on: bool) -> void: world.player.neighbors.keeps = on
func touch(its_touch: String) -> void: world.player.errands.touch(StringName(its_touch))
func touch_someone(its_touch: String, id: String) -> void: world.player.errands.touch_someone(StringName(its_touch), id)
func dance_along() -> void: world.player.neighbors.dance_along()
func cook(food: String) -> void: world.player.at_fire.cook(food)
func offer_food() -> void: world.player.neighbors.offer_food()
func accept_food() -> void: world.player.errands.accept_food()
func play_game(game: String) -> void: world.player.way_to_table.play_game(game)
func next_at_table() -> void: world.table.next()
func promote_pawn(into: String) -> void: world.table.promote(into)
func give_up() -> void: session.give_up()
func get_up() -> void: session.get_up()
func whereabouts() -> Dictionary: return world.whereabouts()
func point_out(id: String) -> void: world.point_out(id)
func picture_of_island(size: String, its_seed: int, then: Callable) -> Texture2D: return world.picture_of_island(size, its_seed, then)
func sharpen_island(size: String, its_seed: int, on: bool) -> void: world.maps.sharpen(size, its_seed, on)

# --- The voices of others, and the player's own
func set_muted(id: String, name: String, on: bool) -> void: session.voices.set_muted(id, name, on)
func set_volume(id: String, percent: int) -> void: session.voices.set_volume(id, percent)
func volume_of(id: String) -> int: return session.voices.volume_of_player(id)
func set_talking(on: bool, channel := &"near") -> void: world.set_talking(on, channel)
func press_talk(channel: StringName, is_down: bool) -> void: world.voice.press(channel, is_down)
func loudness_in_party(id: String) -> float: return world.voice.in_party[id].level if id in world.voice.in_party else -1.0
func has_voices() -> bool: return Voice.is_possible()
func has_discord() -> bool: return DiscordStatus.is_possible()
func microphones() -> Array: return world.microphones()
func try_microphone(on: bool) -> bool: return await world.try_microphone(on)
func microphone_level() -> float: return world.microphone_level()

# --- Settings
func open_benchmark() -> void: world.open_benchmark()

func buzz() -> void:
	if not Settings.of(&"vibration"): return
	if Ui.device == &"pad": for pad in Input.get_connected_joypads(): Input.start_joy_vibration(pad, RUMBLE.quick, RUMBLE.heavy, RUMBLE.lasts)
	elif Ui.device == &"touch" and can_vibrate(): Input.vibrate_handheld(BUZZ)

func performance() -> Dictionary:
	var at := Time.get_ticks_msec()
	if at - _asked_delay_at >= DELAY_EVERY:
		_asked_delay_at = at
		session.measure_delay()
	return world.performance().merged({ delay = session.delay() }, true)
