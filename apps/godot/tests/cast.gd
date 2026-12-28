extends Node3D
# Characters that stand where they're told to, for tools/pair.ts: `both.cast([...])` puts the same ones into both games. Each goes
# through its own time in steps of a 60th of a second and then stands still, so that both are seen in the very same moment.
#   look, x, z, y, yaw, who, emote, times, dance: { seed, since }     who it is, where and what it does
#   seconds     how long it has been at it
#   state: { speed, grounded, ... }     as in `Animal.State`
#   after: { at, emote, state }     what changes that many seconds into it
#   holds: "lantern", "torch", "snowball", { rod = [x, z] }, { snack = {...} }     what it has in its paws, all of it out already
#   face: ["happy", "grin"]     that one instead of what it would make
#   distance, crowded     drawn as if it were that far away

const STEP := 1.0 / 60.0
# When all of them began, on the server's clock in ms
const BEGINS := 1000000.0

var _all: Array[Avatar] = []

func show_all(people: Array) -> void:
	for one in _all: one.queue_free()
	_all.clear()
	for person: Dictionary in people: _add(person)

func _add(person: Dictionary) -> void:
	var one := Avatar.new(person.look)
	add_child(one)
	_all.append(one)
	var animal := one.animal
	animal.set_who(person.get("who", "test"))
	animal.position = Vector3(person.x, person.get("y", Here.land.floor_height(person.x, person.z)), person.z)
	animal.rotation.y = person.get("yaw", 0.0)
	if person.get("floatie", false): animal.has_floatie = true
	var state := Animal.State.new()
	state.moment = BEGINS
	_tell(animal, state, person)
	_hand(one, person.get("holds"))
	var after: Dictionary = person.get("after", {})
	var steps := roundi(person.get("seconds", 1.0) / STEP)
	for i in steps:
		if after and i == roundi(after.at / STEP): _tell(animal, state, after)
		state.moment = BEGINS + (i + 1) * STEP * 1000.0
		state.time = state.moment
		one.lamp.reach(STEP, one.has_no_paws())
		animal.update(state, STEP)
		one.thrower.update(STEP, one.has_no_paws())
		one.angler.update(STEP, one.has_no_paws())
		one.skewer.update(STEP, state.time, one.has_no_paws(), [animal] as Array[Animal])
		one.lamp.update(STEP)
	if person.has("face"): animal._face.wear(StringName(person.face[0]), StringName(person.face[1]))
	if person.has("distance"):
		for i in 200: animal.set_distance(person.distance, person.get("crowded", false))

func _tell(animal: Animal, state: Animal.State, what: Dictionary) -> void:
	for key: String in what.get("state", {}): state.set(key, what.state[key])
	if what.has("ground"): state.ground = Vector3(what.ground[0], what.ground[1], what.ground[2]).normalized()
	if what.has("burns"): animal.burn()
	if what.has("pelt"): animal.pelt(animal.position + Vector3(what.pelt[0], 0, what.pelt[1]))
	if what.has("talks"): animal.talk(what.talks)
	if not what.has("emote"): return
	var dance: Variant = what.get("dance")
	animal.play(StringName(what.emote), Choreography.new(int(dance.seed), state.moment + dance.get("since", 0.0)) if dance else null, "", int(what.get("times", 1)))

func _hand(one: Avatar, holds: Variant) -> void:
	if holds is String and holds == "snowball": one.thrower.have()
	elif holds is String: one.lamp.hold()
	elif holds is Dictionary and holds.has("rod"): one.angler.cast(Vector2(holds.rod[0], holds.rod[1]), true)
	elif holds is Dictionary and holds.has("snack"): one.skewer.take(holds.snack, true)

# Where the joints of all of them are, seen from where they stand, and how they're bent
func numbers() -> Array:
	var all := []
	for one in _all:
		var animal := one.animal
		var bent := {}
		for property in animal.pose.get_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE: bent[String(property.name).to_camel_case()] = animal.pose.get(property.name)
		var bones := {}
		var names := { hips = Animal.HIPS, head = Animal.HEAD, leftArm = Animal.LEFT_ARM, rightArm = Animal.RIGHT_ARM, leftLeg = Animal.LEFT_LEG, rightLeg = Animal.RIGHT_LEG, chest = Animal.CHEST, tail3 = Animal.TAIL + 3 }
		for key: String in names:
			var place: Transform3D = animal._skeleton.get_bone_global_pose(names[key])
			var ahead := place * Vector3(0, 0.1, 0.1)
			bones[key] = [place.origin.x, place.origin.y, place.origin.z, ahead.x, ahead.y, ahead.z]
		var ears := []
		for turned: Quaternion in animal._ears.turns: ears.append([turned.x, turned.y, turned.z, turned.w])
		all.append({ joints = bent, bones = bones, ears = ears, face = [animal._face_eyes, animal._face_mouth], way = "%s %d" % [animal._way_name, animal._way_style] })
	return all
