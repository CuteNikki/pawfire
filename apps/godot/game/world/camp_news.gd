class_name CampNews
extends WorldPart
# What the server says is going on at the camp, and what that means for the characters and things there

# How long it shows what someone offers, that an empty hook came up, and what a die or a coin shows, in seconds
const OFFER_SECONDS := 4.0
const MISSED_SECONDS := 2.0
const ROLL_SECONDS := 5.0

# Whether the player just won a game with a move, and is still to be happy about it
var _is_winner := false

func hear(event: Dictionary, now: float) -> void:
	var id: String = event.id if event.get("id") is String else ""
	var is_me := id == session.you
	match event.type:
		"welcome": _be_welcomed(event)
		"joined":
			world.company.add(event.player)
			if others.has(event.player.id): others[event.player.id].come()
			causes.arrive(event.player.id, vector(event.player.pose), session.now())
		"left": world.company.remove(id)
		"table":
			var ends := scene.boards.end_for(session.you, int(event.table), event.state)
			scene.boards.set_table(int(event.table), session.tables[int(event.table)])
			if not event.state.ended: _is_winner = false
			if ends: scene.boards.once_landed(int(event.table), _celebrate.bind(ends, event.state.ended.how))
			table.check(int(event.table), player.body.place())
		"played":
			scene.boards.played(int(event.table), session.tables[int(event.table)])
			table.check(int(event.table), player.body.place())
		"emote":
			if not is_me:
				if others.has(id): others[id].play_later(event, now)
			elif event.emote == "hug": me.animal.play(&"hug", RemoteAvatar.dance_of(event.get("dance")), event.to)
			elif event.get("dance"): me.animal.correct(RemoteAvatar.dance_of(event.dance))
		"look": if others.has(id): others[id].set_look(event.look)
		"floatie": if others.has(id): others[id].animal.has_floatie = event.on
		"light": if others.has(id): others[id].lamp.on = event.on
		"afk": if others.has(id): others[id].tag.is_afk = event.on
		"fishing": world.company.once_seen(id, now, func(one: Avatar) -> void:
			if event.at: one.angler.cast(Vector2(event.at.x, event.at.z))
			# What came up already is theirs to keep
			elif one.angler.is_fishing: one.angler.stop())
		"bite": world.company.once_seen(id, now, func(one: Avatar) -> void: one.angler.bite())
		"catch": world.company.once_seen(id, now, func(one: Avatar) -> void:
			if is_me and not event.catch: me.warn("Too early!", MISSED_SECONDS)
			one.angler.reel(event.catch if event.catch else {}))
		"release": world.company.once_seen(id, now, func(one: Avatar) -> void: one.angler.release(Vector2(event.at.x, event.at.z)))
		"snack":
			var with: String = event.other if event.get("other") else ""
			if is_me and with: player.errands.hand_over(with)
			world.company.once_seen(id, now, func(one: Avatar) -> void: one.serve(event, everyone.get(with), session.now()))
		"snowball": world.company.once_seen(id, now, func(one: Avatar) -> void:
			if event.on: one.thrower.scoop()
			else: one.thrower.stop())
		"throw": world.company.once_seen(id, now, func(one: Avatar) -> void:
			one.thrower.throw(atan2(event.velocity.x, event.velocity.z))
			world.fight.throw(id, vector(event.from), vector(event.velocity)))
		"splat": world.company.once_seen(id, now, func(_one: Avatar) -> void: world.fight.splat(id, event.to))
		"fire":
			var fire: Point = Here.land.fires[int(event.fire)]
			noises.fire(Vector3(fire.x, Here.land.terrain_height(fire.x, fire.z), fire.z), event.lit)
		"offer": _hear_offer(event, now)
		"chat":
			var one: Avatar = everyone.get(id)
			if one and event.get("action"): one.say_action(event.text, session.players.values())
			elif one: one.say(event.text, event.get("to") != null, session.players.values())
		"roll":
			var one: Avatar = everyone.get(id)
			if one: one.tag.tell("Rolled a " + Session.side_of(event) if event.of == "dice" else Session.side_of(event).capitalize(), ROLL_SECONDS)
		"typing": if others.has(id): others[id].is_typing = event.on
		"ghost": player.flight.be_ghost(event.hidden, event.flying)
		"correct": _correct(event)

static func vector(at: Dictionary) -> Vector3: return Vector3(at.x, at.y, at.z)

# The player is there now, maybe again
func _be_welcomed(event: Dictionary) -> void:
	world.company.clear()
	heaven.arrive()
	world.camp_now.arrive()
	causes.forget_weather()
	for part: Object in [me.angler, me.skewer, me.thrower]: part.stop()
	world.snowballs.clear()
	everyone.erase(session.was_you)
	everyone.erase("")
	world.walkers.forget(session.was_you)
	world.listening.forget(session.was_you)
	everyone[session.you] = me
	world.walkers.own_id = session.you
	me.animal.set_who(session.you)
	me.called = session.my_name
	me.tag.is_afk = session.myself().get("afk", false)
	causes.arrive(session.you, vector(session.players[session.you].pose), session.now())
	world.follow_session(&"lit")
	for at in session.tables.size(): scene.boards.set_table(at, session.tables[at])
	# Until the server knows that they are back, the seat belongs to who they were
	if not session.was_you or not event.tables.any(func(state: Dictionary) -> bool: return session.was_you in state.seats): table.forget()
	var before := player.body.place()
	var before_yaw := player.yaw
	player.move_to(Pose.from(session.players[session.you].pose))
	player.is_hidden = session.ghost.hidden
	world.company.expect(event.players)
	var was_playing := player.is_playing
	player.is_playing = true
	world.show_animals()
	_bring_camera(before, before_yaw, was_playing)
	HeldMouse.start()
	# A press from before joining doesn't count
	world.controls.take_jump()
	world.controls.take_sink()
	world.stick.is_on = true
	world.view.resize()

# Behind them, wherever they are now. Someone who only was away for a moment keeps looking where they did.
func _bring_camera(before: Vector3, before_yaw: float, was_playing: bool) -> void:
	var here := player.body.place()
	orbit.spins = false
	if not was_playing:
		orbit.pitch = MenuView.PLAY_PITCH
		orbit.distance = MenuView.play_distance()
		orbit.yaw = ViewAside.on_arrival(orbit, player.eyes(), player.yaw + PI, world.things())
		orbit.carry(here - before, player.yaw - before_yaw)
	elif here.distance_to(before) > Player.LEAP:
		orbit.yaw = ViewAside.on_arrival(orbit, player.eyes(), player.yaw + PI, world.things())
		orbit.snap(player.eyes())

func _hear_offer(event: Dictionary, now: float) -> void:
	var giver: Avatar = everyone.get(event.id)
	if not giver or not giver.skewer.offers: return
	world.awareness.offer(event.id, event.to, Cooking.OFFER_TIME / 1000)
	if event.to == session.you: player.neighbors.treat = { from = event.id, until = now + Cooking.OFFER_TIME }
	var what := Cooking.describe_snack(giver.skewer.offers, session.now())
	giver.tag.tell(what.left(1).to_upper() + what.substr(1) + "?", OFFER_SECONDS)

# The server has put the player somewhere else
func _correct(event: Dictionary) -> void:
	world.drowsy.stir()
	# Whoever is going under ends up on the beach anyway, and would only start over
	if player.water.sinking >= 0 and not event.get("by"): return
	var to := Pose.from(event.pose)
	var is_far := Exact.hypot(to.x - player.body.x, to.z - player.body.z) > Player.LEAP
	player.move_to(to)
	table.forget()
	if is_far or event.get("by"): player.stop_everything()
	# Unless the server still has them at a table
	table.check(-1, player.body.place())
	if not is_far: return
	# Nobody wants to watch the whole way there
	orbit.snap(player.eyes())
	Sounds.listen(player.body.place(), orbit.yaw)
	noises.arrive(player.body.place(), world.footfalls.ground_below(player.body.place()))

# Whoever played hears that it's over, see `Boards.end_for`. Whoever won it with a move is happy about it, once, and not again for
# whatever they want next. That's when both have seen how it ended and look at each other, or right away for those who look around.
func _celebrate(ends: StringName, how: String) -> void:
	Sounds.play(ends)
	_is_winner = ends == &"won" and how == "played"
	if not table.wants_panel: cheer()

# Once, for whoever won
func cheer() -> void:
	if _is_winner and player.emote_now() == &"sit": player.act(&"cheer")
	_is_winner = false
