extends Node
# Joins a real Pawfire server as a guest and shows everyone there, as the game in the browser does

signal welcomed(pose: Dictionary)
signal corrected(pose: Dictionary)
signal emoted(emote: String)
signal said(who: String, text: String)
signal ended(why: String)

# As in Pawfire: how often positions are sent, and how far behind the server others are shown, in ms
const INTERVAL := 1000.0 / 15.0
const BEHIND := 150.0
const STILL := 0.1
const LEAP_FAR := 4.0
const LEAP_FAST := 8.0
const CATCH_UP := 0.25
# Someone heard of less often has stood still in between if it took longer than this, in ms
const LONGEST_GAP := 1500.0
const PING_EVERY := 2000.0
const LASTING := ["dance", "sit", "lie", "lieLeft", "lieBack", "lieRight", "sleep"]
# What is shown for those that weren't exported
const SHOWN_AS := { lieLeft = "lie", lieBack = "lie", lieRight = "lie", sleep = "lie" }
const REASONS := { 4001: "The camp is full", 4002: "There is no such camp" }
const NAME_UP := 1.5
const TALKS := 6000.0

var socket: WebSocketPeer
var url := ""
var called := ""
var look := {}
var you := ""
var others := {}
var numbers := {}
var delay := -1.0
var heard := 0
# How often the server put the player back
var corrections := 0
var add_cat: Callable
var species := {}
var voice := "off"
var is_talking := false
# How many are heard talking
var talkers := 0
var stepped_at := 0.0
var font: Font

var asked := false
var offset := INF
var pinged_at := -1.0
var next_ping := 0.0
var sent_at := 0.0
var sent := {}

func now() -> float: return Time.get_ticks_usec() / 1000.0

func join(to: String, by: String, as_look: Dictionary) -> void:
	url = to
	called = by
	look = as_look
	open()

func open() -> void:
	socket = WebSocketPeer.new()
	# Everyone at a full camp comes in one message
	socket.inbound_buffer_size = 1 << 20
	socket.max_queued_packets = 4096
	asked = false
	offset = INF
	pinged_at = -1.0
	if socket.connect_to_url(url) != OK: ended.emit("Can't reach " + url)

func is_in() -> bool: return you != ""

func tell(event: Dictionary) -> void:
	if socket and socket.get_ready_state() == WebSocketPeer.STATE_OPEN: socket.send_text(JSON.stringify(event))

func _process(seconds: float) -> void:
	if not socket: return
	socket.poll()
	match socket.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not asked:
				asked = true
				tell({ type = "join", name = called, look = look, camp = null, browser = null })
			while socket.get_available_packet_count():
				var packet := socket.get_packet()
				heard += packet.size()
				if socket.was_string_packet(): hear(JSON.parse_string(packet.get_string_from_utf8()))
				else: hear_moves(packet)
			if is_in() and now() > next_ping and pinged_at < 0:
				pinged_at = now()
				tell({ type = "ping" })
		WebSocketPeer.STATE_CLOSED:
			var code := socket.get_close_code()
			socket = null
			forget()
			ended.emit(REASONS.get(code, "The connection is gone (%d)" % code))
			return
	show_others(seconds)

func forget() -> void:
	if speaks(): speaks().leave()
	voice = "off"
	for id in others.keys(): remove(id)
	you = ""

# The voice chat: the page's in the browser, and one with a plugin in the program. Both can do the same.
var chatter: Object
func speaks() -> Object:
	if chatter: return chatter
	if OS.has_feature("web"): chatter = JavaScriptBridge.get_interface("pawfireVoice")
	elif ClassDB.class_exists("LiveKitRoom"):
		chatter = load("res://program_voice.gd").new()
		add_child(chatter)
	return chatter

func talk(on: bool) -> void:
	if speaks(): speaks().press(on)

# Has voices come from where everyone is, and shows who talks
func step_voices(at: Vector3, yaw: float) -> void:
	if not is_in() or not speaks() or now() - stepped_at < 100.0: return
	stepped_at = now()
	var places := {}
	for id in others:
		var place: Vector3 = others[id].cat.position
		if place.distance_squared_to(at) < 900.0: places[id] = [place.x, place.y, place.z]
	var heard_now: Dictionary = JSON.parse_string(speaks().step(JSON.stringify({ ears = { x = at.x, y = at.y, z = at.z, yaw = yaw }, others = places })))
	voice = heard_now.state
	is_talking = heard_now.isOn
	talkers = heard_now.talking.size()
	for id in others: others[id].label.modulate = Color("#8df0a0") if heard_now.talking.has(id) else Color.WHITE

# Tells the server where the player is, as often as the game does and only if something changed
func tell_pose(at: Vector3, yaw: float, speed: float, grounded: bool) -> void:
	if not is_in() or now() - sent_at < INTERVAL: return
	var pose := { x = snappedf(at.x, 0.001), y = snappedf(at.y, 0.001), z = snappedf(at.z, 0.001), yaw = snappedf(yaw, 0.001), speed = snappedf(speed, 0.01), grounded = grounded }
	if pose == sent: return
	sent = pose
	sent_at = now()
	tell({ type = "move", pose = pose })

func hear(event: Dictionary) -> void:
	match event.type:
		"pong":
			delay = now() - pinged_at
			pinged_at = -1.0
			next_ping = now() + PING_EVERY
		"welcome":
			forget()
			sync(event.time)
			you = event.you
			for player in event.players:
				if player.id == you: welcomed.emit(player.pose)
				else: add(player)
		"joined":
			add(event.player)
			said.emit("", event.player.name + " joined")
		"left":
			if others.has(event.id): said.emit("", others[event.id].name + " left")
			remove(event.id)
		"correct":
			corrections += 1
			corrected.emit(event.pose)
		"emote":
			var emote: String = event.emote if event.emote else ""
			if event.id == you: emoted.emit(emote)
			elif others.has(event.id):
				others[event.id].emote = emote
				others[event.id].began = true
		"voice":
			if speaks(): speaks().join(event.url, event.token)
			else: voice = "the plugin is missing"
		"look":
			if others.has(event.id): dress(others[event.id], event.look)
		"chat":
			said.emit(event.name, event.text)
			if others.has(event.id): say(others[event.id], event.text)

func sync(time: float) -> void:
	var between := time - now()
	# The fastest message is the most accurate. Giving a little every time follows clocks that drift apart.
	offset = between if offset == INF else maxf(between, offset - 0.05)

func hear_moves(packet: PackedByteArray) -> void:
	var from := StreamPeerBuffer.new()
	from.big_endian = true
	from.data_array = packet
	var time := from.get_double()
	sync(time)
	for i in (packet.size() - 8) / 11:
		var number := from.get_u8()
		var doing := from.get_u8()
		var flies := (doing & 2) > 0
		var x := from.get_16() / 128.0
		var y := from.get_16() / (128.0 if flies else 256.0)
		var z := from.get_16() / 128.0
		var yaw := from.get_16() / 65536.0 * TAU
		var speed := from.get_u8() / (5.0 if flies else 20.0)
		if numbers.has(number): add_pose(numbers[number], [time, Vector3(x, y, z), yaw, speed, (doing & 1) > 0, flies])

func add_pose(other: Dictionary, pose: Array) -> void:
	var samples: Array = other.samples
	var before: Array = samples[-1]
	if pose[0] <= before[0]: return
	var gap: float = pose[0] - before[0]
	# Nothing is sent while a player stands still, so they only set off just before this
	if gap > INTERVAL * 2 and (before[3] < STILL or gap > LONGEST_GAP):
		var still := before.duplicate()
		still[0] = pose[0] - INTERVAL
		samples.append(still)
	else: other.wanted = gap - INTERVAL if gap > INTERVAL * 1.5 else 0.0
	samples.append(pose)
	if pose[1] != before[1]: other.emote = ""

func add(player: Dictionary) -> void:
	remove(player.id)
	var at: Dictionary = player.pose
	var other := { id = player.id, name = player.name, number = int(player.number), cat = null, near = true, emote = player.emote if player.emote else "", began = true, late = 0.0, wanted = 0.0, shown = 0.0, quiet_at = 0.0,
		samples = [[0.0, Vector3(at.x, at.y, at.z), float(at.yaw), float(at.speed), bool(at.grounded), false]] }
	var above := Node3D.new()
	add_child(above)
	other.above = above
	other.label = write(above, player.name, 44, 0.0)
	other.bubble = write(above, "", 48, 0.34)
	other.bubble.modulate = Color("#fff3d6")
	others[player.id] = other
	numbers[other.number] = other
	dress(other, player.look)

func dress(other: Dictionary, wears: Dictionary) -> void:
	if other.cat: other.cat.queue_free()
	other.cat = add_cat.call(species.get(wears.species, 1))
	other.near = true

func write(above: Node3D, text: String, size: int, up: float) -> Label3D:
	var label := Label3D.new()
	label.font = font
	label.text = text
	label.font_size = size
	label.outline_size = 14
	label.outline_modulate = Color("#2b1a21")
	label.pixel_size = 0.0055
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.width = 560
	label.position.y = up
	above.add_child(label)
	return label

func say(other: Dictionary, text: String) -> void:
	other.bubble.text = text
	other.quiet_at = now() + TALKS

func remove(id: String) -> void:
	if not others.has(id): return
	var other: Dictionary = others[id]
	other.cat.queue_free()
	other.above.queue_free()
	if numbers.get(other.number) == other: numbers.erase(other.number)
	others.erase(id)

func show_others(seconds: float) -> void:
	if offset == INF: return
	var most := seconds * 1000.0 * CATCH_UP
	var moment := now() + offset - BEHIND
	var time_now := now()
	for id in others:
		var other: Dictionary = others[id]
		other.late += clampf(other.wanted - other.late, -most, most)
		var time: float = moment - other.late
		var samples: Array = other.samples
		while samples.size() > 2 and samples[1][0] <= time: samples.pop_front()
		var pose: Array = samples[0]
		var at: Vector3 = pose[1]
		var yaw: float = pose[2]
		var speed: float = pose[3]
		if samples.size() > 1 and time > pose[0]:
			var to: Array = samples[1]
			var far: float = Vector2(to[1].x - at.x, to[1].z - at.z).length()
			if time >= to[0]:
				pose = to
				at = to[1]; yaw = to[2]; speed = to[3]
			elif far <= maxf(LEAP_FAR, (60.0 if to[5] else LEAP_FAST) * (to[0] - pose[0]) / 1000.0):
				var t: float = (time - pose[0]) / (to[0] - pose[0])
				at = at.lerp(to[1], t)
				yaw = lerp_angle(yaw, to[2], t)
				speed = lerpf(speed, to[3], t)
				pose = to
		var cat: Node3D = other.cat
		cat.position = at
		cat.rotation.y = yaw
		other.above.position = at + Vector3(0, NAME_UP, 0)
		if other.quiet_at and time_now > other.quiet_at:
			other.bubble.text = ""
			other.quiet_at = 0.0
		animate(cat, speed, pose[4], pose[5], other)

# Plays what someone does. `what` keeps the emote they are at.
func animate(cat: Node3D, speed: float, grounded: bool, flies: bool, what: Dictionary) -> void:
	var moves: AnimationPlayer = cat.get_node("Moves")
	if flies: play(moves, "fly")
	elif not grounded: play(moves, "jump")
	elif speed > 5.0: play(moves, "run", speed / 6.4)
	elif speed > STILL: play(moves, "walk", maxf(0.4, speed / 3.6))
	elif what.emote == "": play(moves, "idle")
	else:
		var move: String = SHOWN_AS.get(what.emote, what.emote)
		if not moves.has_animation(move): move = "cheer"
		if what.began: moves.stop()
		elif not what.emote in LASTING and not moves.is_playing():
			what.emote = ""
			move = "idle"
		what.began = false
		play(moves, move)

func play(moves: AnimationPlayer, move: String, pace := 1.0) -> void:
	if moves.assigned_animation != move or not moves.is_playing(): moves.play(move, 0.2)
	moves.speed_scale = pace
