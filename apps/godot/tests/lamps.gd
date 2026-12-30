extends "res://tests/checks.gd"
# Lamps and fires stay as bright as they are while another one gets the shadows: godot --headless --path . --script tests/lamps.gd

const STEP := 1.0 / 60
# Until all of them are there, in frames, and how long each walk takes
const SETTLES := 60
const WALKS := 360
# How far apart the two are that someone walks between, in metres, with eyes this high up
const APART := 14.0
const FIRES_APART := 40.0
# The furthest shadows may fade in a frame. Those of a fire also do with how far away it is.
const FADES := STEP / Lamps.SWITCHES * 1.1
# How far away lamps are in a ring, how far each swings back and forth in a dance, for how many frames, and how much a camera shakes, in metres
const RING := 6.0
const SWING := 0.3
const DANCES := 480
const SHAKES := 0.05
const EYES := Vector3(0.0, 1.6, 3.0)

var lamps: Lamps

func run() -> void:
	_puts_it_out()
	_walks(Lamps.Glow.new(), Lamps.Glow.new(), APART, "a table lamp")
	_walks(Lamps.Fire.new(), Lamps.Fire.new(), FIRES_APART, "a fire")
	_someone_passes()
	_with_little_room(1, 2)
	_with_little_room(4, 5)
	_one_after_the_other()

func _begin() -> void:
	lamps = Lamps.new()
	root.add_child(lamps)
	# Nothing flickers while it stands still
	SharedTime.exact = 0.0

# Next to a table lamp, someone lights a lantern and puts it out
func _puts_it_out() -> void:
	_begin()
	var table := _add(Lamps.Glow.new(), Vector3(3.0, 1.0, 0.0))
	var lantern := _add(Lamps.Glow.new(), Vector3(0.3, 1.0, 2.7), 0.0)
	_settle(EYES)
	for glow: float in [1.0, 0.0]:
		var before := _shown(table)
		var least := before
		for i in SETTLES:
			lantern.glow = move_toward(lantern.glow, glow, STEP / 0.15)
			_step(EYES)
			least = minf(least, _shown(table))
		is_true(before > 0.9 and least > before * 0.999, "a table lamp stays while a lantern next to it goes %s: %.2f of %.2f" % ["on" if glow else "out", least, before])
		is_true(lamps.lamp_light.position.is_equal_approx((lantern if glow else table).at), "the closest lamp has the shadows then")
	lamps.free()

func _walks(from: Lamps.Glow, to: Lamps.Glow, apart: float, what: String) -> void:
	_begin()
	_add(from, Vector3.ZERO)
	_add(to, Vector3(apart, 0.0, 0.0))
	_settle(EYES)
	var before := [_shown(from), _shown(to)]
	var least := before.duplicate()
	for i in WALKS:
		_step(EYES + Vector3(apart * i / WALKS, 0.0, 0.0))
		least = [minf(least[0], _shown(from)), minf(least[1], _shown(to))]
	var light := lamps.fire_light if to is Lamps.Fire else lamps.lamp_light
	for i in 2: is_true(before[i] > 0.9 and least[i] > before[i] * 0.999, "%s stays on the way to another one: %.2f of %.2f" % [what, least[i], before[i]])
	is_true(light.visible and light.position.distance_to(to.at) < 1.0 and is_equal_approx(light.shadow_opacity, 1.0), "%s has the shadows once it's closer" % what)
	lamps.free()

# Others have lanterns, too
func _someone_passes() -> void:
	_begin()
	var table := _add(Lamps.Glow.new(), Vector3(3.0, 1.0, 0.0))
	var lantern := _add(Lamps.Glow.new(), Vector3(-15.0, 1.0, 2.0))
	_settle(EYES)
	var before := _shown(table)
	var least := before
	for i in WALKS:
		lantern.at.x = lerpf(-15.0, 15.0, float(i) / WALKS)
		_step(EYES)
		least = minf(least, minf(_shown(table), _shown(lantern)))
	is_true(before > 0.9 and least > before * 0.999, "a table lamp and a lantern that's carried by stay: %.2f of %.2f" % [least, before])
	lamps.free()

# With room for fewer lights than there are, in a ring around someone whose friends dance, none of them take turns
func _with_little_room(room: int, there: int) -> void:
	_begin()
	lamps.count = room
	var ring: Array[Lamps.Glow] = []
	for i in there: ring.append(_add(Lamps.Glow.new(), Vector3.ZERO))
	var changes := 0
	var with_shadows := 0
	var before: Array[Lamps.Glow] = []
	var had: Lamps.Glow = null
	for i in DANCES:
		for at in there: ring[at].at = EYES + Vector3.FORWARD.rotated(Vector3.UP, at * TAU / there) * (RING + SWING * sin(i * STEP * (5.0 + at)))
		_step(EYES)
		if i > SETTLES:
			changes += lamps.chosen.filter(func(lamp: Lamps.Glow) -> bool: return not before.has(lamp)).size()
			with_shadows += int(lamps.lamp_shadows.wanted != had)
			var full := lamps.slots.filter(func(slot: Lamps.Slot) -> bool: return slot.strength == 1.0).size()
			if full != room: is_true(false, "%d of %d lamps are as bright as they can be" % [full, room])
		before = lamps.chosen
		had = lamps.lamp_shadows.wanted
	is_equal(before.size(), room, "%d of %d lamps are shown" % [room, there])
	is_equal([changes, with_shadows], [0, 0], "none of %d lamps take turns, nor their shadows, with room for %d" % [there, room])
	lamps.free()

# One that's clearly closer gets the room of the other. On the way there someone steps back and forth, right where that happens.
func _one_after_the_other() -> void:
	_begin()
	lamps.count = 1
	var from := _add(Lamps.Glow.new(), Vector3(-5.0, 1.6, 3.0))
	var to := _add(Lamps.Glow.new(), Vector3(5.0, 1.6, 3.0))
	_settle(EYES + Vector3.LEFT)
	is_true(_shown(from) > 0.9 and _shown(to) == 0.0, "the closer one is shown")
	var changes := 0
	var before := from
	for i in WALKS:
		_step(EYES + Vector3.RIGHT * (Lamps.CLOSER / 2 * 1.2 * i / WALKS + SHAKES * (i % 2)))
		changes += int(lamps.chosen[0] != before)
		before = lamps.chosen[0]
	_settle(EYES + Vector3.RIGHT)
	is_true(_shown(to) > 0.9 and _shown(from) == 0.0, "then the other one")
	is_equal(changes, 1, "it changes once")
	lamps.free()

func _add(lamp: Lamps.Glow, at: Vector3, glow := 1.0) -> Lamps.Glow:
	lamp.at = at
	lamp.glow = glow
	(lamps.fires if lamp is Lamps.Fire else lamps.all).append(lamp)
	return lamp

func _settle(eyes: Vector3) -> void: for i in SETTLES: _step(eyes)

func _step(eyes: Vector3) -> void:
	var before := [lamps.fire_light.shadow_opacity * float(lamps.fire_light.visible), lamps.lamp_light.shadow_opacity * float(lamps.lamp_light.visible)]
	var were := [lamps.fire_light.position, lamps.lamp_light.position]
	# They go at once with a lamp that goes out, as its light has faded by then
	var is_out := lamps.lamp_shadows.lamp != null and lamps.lamp_shadows.lamp.glow == 0.0
	lamps.update(STEP, eyes)
	var lights := [lamps.fire_light, lamps.lamp_light]
	for i in 2:
		var now: float = lights[i].shadow_opacity * float(lights[i].visible)
		if absf(now - before[i]) > FADES and not is_out: is_true(false, "shadows fade: %.2f after %.2f" % [now, before[i]])
		if now > FADES and before[i] > FADES and lights[i].position.distance_to(were[i]) > 1.0: is_true(false, "shadows don't jump from one to another")
	# Each is either in the picture or has shadows, never both
	var lit := lamps.slots.filter(func(slot: Lamps.Slot) -> bool: return slot.bright(0.0, Vector2.ZERO) > 0.0).size()
	if lit != lamps.shown_count + int(lamps.fire_light.visible) + int(lamps.lamp_light.visible): is_true(false, "each light is there once")

# How bright it is as a share of how bright it could be
func _shown(lamp: Lamps.Glow) -> float:
	var sum := 0.0
	for slot in lamps.slots: if slot.lamp == lamp: sum += slot.bright(0.0, Vector2.ZERO)
	return sum / lamp.flickers(0.0, 0.0, Vector2.ZERO)
