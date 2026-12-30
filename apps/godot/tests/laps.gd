extends "res://tests/checks.gd"
# Whether legs stay below the cloth that lies over them, however someone sits, on the ground and over an edge. That's done where it's drawn,
# so this does the same as `cloth_moved` and `below_lap` in loose_ends.gdshaderinc, with the numbers from there.

const SHADER := "res://game/characters/loose_ends.gdshaderinc"
const LEVELS: Array[int] = [0, 1]
const JOINTS := 4
# With their feet
const LEGS: Array[int] = [4, 5, 22, 23]
# Arms and what goes along with them, as cloth hangs from the rest
const ARMS: Array[int] = [2, 3, 14, 15, 16, 17, 18, 19]
# How far a leg may be out of the cloth at each level, how deep below its skin that's looked for, and how far away an eye is, in metres
const OUT: Array[float] = [0.006, 0.012]
const DEEP := 0.07
const AWAY := 3.0
# In seconds: how long each way lasts, when it's looked at first, how often, and the length of a step
const LASTS := 6.0
const FROM := 1.0
const EVERY := 0.15
const STEP := 0.03
# From where it's looked at: so many ways around, and how high up, in radians
const TURNS := 12
const UPS: Array[float] = [0.15, 0.6]
# How much cloth faces the same way as the skin it's below, and how much of a leg faces up or aside there
const ALIKE := 0.3
const NOT_AHEAD := 0.6
const NOT_BELOW := -0.3
const TOWARDS := 0.25
# Soles are seen, so they stay nearly as they are: up to how high up they are, and how much they may move, in metres
const SOLE := 0.004
const SOLE_MOVES := 0.011

# Somebody who sits, at one moment
class Moment:
	var title := ""
	var bones: Array[Transform3D] = []
	var hips := Transform3D.IDENTITY
	var pose: Joints

var known: Dictionary[String, Variant] = {}

func run() -> void:
	for found in RegEx.create_from_string("const (?:float|vec2) (\\w+) = (.*);").search_all(FileAccess.get_file_as_string(SHADER)):
		var number := Expression.new()
		number.parse(found.get_string(2).replace("vec2", "Vector2"))
		known[found.get_string(1)] = number.execute()
	var moments := _moments()
	is_true(moments.size() > 100, "only %d ways to sit" % moments.size())
	var hangs: Dictionary = CharacterShapes.info.hangs
	for level in LEVELS: for clothes: String in Looks.CLOTHES:
		if clothes not in hangs: continue
		var shapes: Array = [clothes] + CharacterShapes.info.belowNeckwear.get(clothes, {}).values()
		for i in shapes.size(): if shapes.find(shapes[i]) == i: _stays_below(clothes, shapes[i], level, moments)

# All that are different for legs and hips
func _moments() -> Array[Moment]:
	var all: Dictionary[Array, Moment] = {}
	var done: Dictionary[Array, bool] = {}
	var one := EveryWay.new({ clothes = "coat" })
	for dangles: bool in [false, true]: for named: StringName in Fidgets.SETS:
		if not named.begins_with("sit"): continue
		var ways := Poses.ways_of(named)
		for style in ways.size():
			var what := [(ways[style] as Callable).get_method(), dangles]
			if what in done: continue
			done[what] = true
			one.again()
			one.does(named, style)
			one.state.dangling = dangles
			# It begins at any time otherwise
			one.animal._time = 0.0
			for i in roundi(LASTS / STEP):
				one.step(i, STEP)
				if i * STEP < FROM or i % roundi(EVERY / STEP): continue
				var animal := one.animal
				var lean := animal.trunk.hips_turn.get_euler()
				var alike := [snappedf(animal.pose.left_leg, 0.05), snappedf(animal.pose.right_leg, 0.05), snappedf(animal.pose.leg_spread, 0.05), snappedf(lean.x, 0.05), snappedf(lean.z, 0.05), snappedf(animal.trunk.hips.origin.y, 0.01)]
				if alike in all: continue
				var moment := Moment.new()
				moment.title = "%s%s after %.1f s" % [what[0], " over an edge" if dangles else "", i * STEP]
				moment.hips = animal.trunk.hips
				moment.pose = Joints.new().copy(animal.pose)
				for bind in animal.figure.skin.get_bind_count(): moment.bones.append(animal.figure.skeleton.get_bone_global_pose(animal.figure.skin.get_bind_bone(bind)) * animal.figure.skin.get_bind_pose(bind))
				all[alike] = moment
	one.animal.free()
	return all.values()

func _stays_below(clothes: String, shape: String, level: int, moments: Array[Moment]) -> void:
	var cloth: CharacterPart = load(CharacterShapes.FOLDER + "clothes-%s-%d.res" % [shape, level])
	var body: CharacterPart = load(CharacterShapes.FOLDER + "cat-body-%d.res" % level)
	var skin := body.index(clothes)
	var skirt := PackedInt32Array()
	var others := PackedInt32Array()
	var index := cloth.index()
	for i in range(0, index.size(), 3): (others if cloth.joints[index[i] * JOINTS] in ARMS else skirt).append_array(index.slice(i, i + 3))
	var legs: Dictionary[int, bool] = {}
	for corner in skin: if body.joints[corner * JOINTS] in LEGS: legs[corner] = true
	var worst := 0.0
	var how := ""
	var moved := 0.0
	for moment in moments:
		var lies := Cloth.new(CharacterShapes.info.hangs[clothes])
		lies.update(moment.pose, 0.0, 0.0, 0.0, 0.0, false, 1.0, moment.hips)
		var fur: Dictionary[int, Vector3] = {}
		for corner in skin:
			if corner in fur: continue
			var at := _placed(body, corner, moment.bones)
			var by := Vector3.ZERO if body.joints[corner * JOINTS] in ARMS else _below_lap(at, body.positions[corner], lies)
			fur[corner] = at + by
			if body.positions[corner].y < SOLE: moved = maxf(moved, by.length())
		var at_cloth: Dictionary[int, Vector3] = {}
		for corner in index: if corner not in at_cloth: at_cloth[corner] = _laid(cloth, corner, moment.bones, lies)
		var faces := _faces(skirt, at_cloth)
		var over := TriangleMesh.new()
		over.create_from_faces(faces)
		# With all that can be in front of it, which is only needed where there's something
		var all: TriangleMesh = null
		for corner in legs:
			var out := Vector3.ZERO
			for k in range(corner * JOINTS, (corner + 1) * JOINTS): out += moment.bones[body.joints[k]].basis * body.normals[corner] * body.weights[k]
			out = out.normalized()
			var aside := Vector3(out.x, out.y, 0.0)
			if aside.length() < NOT_AHEAD or out.y < NOT_BELOW: continue
			var deep := _deep(over, faces, fur[corner], aside.normalized())
			if deep <= worst: continue
			if not all:
				all = TriangleMesh.new()
				all.create_from_faces(faces + _faces(others, at_cloth) + _faces(skin, fur))
			if not _is_seen(all, fur[corner], out): continue
			worst = deep
			how = "%s, at %s" % [moment.title, body.positions[corner].snappedf(0.001)]
	is_true(worst < OUT[level], "a leg is %.3f out of %s-%d: %s" % [worst, shape, level, how])
	is_true(moved < SOLE_MOVES, "a sole is pressed in by %.3f in %s-%d" % [moved, shape, level])

func _faces(corners: PackedInt32Array, at: Dictionary[int, Vector3]) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for corner in corners: faces.append(at[corner])
	return faces

func _placed(part: CharacterPart, corner: int, bones: Array[Transform3D]) -> Vector3:
	var at := Vector3.ZERO
	for k in range(corner * JOINTS, (corner + 1) * JOINTS): if part.weights[k] > 0.0: at += bones[part.joints[k]] * part.positions[corner] * part.weights[k]
	return at

# How far below the skin there's cloth that faces the same way, or 0
func _deep(over: TriangleMesh, faces: PackedVector3Array, at: Vector3, out: Vector3) -> float:
	var from := at
	for i in JOINTS:
		var hit := over.intersect_segment(from, at - out * DEEP)
		if not hit: return 0.0
		var first: int = hit.face_index * 3
		if (faces[first + 2] - faces[first]).cross(faces[first + 1] - faces[first]).normalized().dot(out) > ALIKE: return at.distance_to(hit.position)
		from = hit.position - out * 0.0005
	return 0.0

func _is_seen(all: TriangleMesh, at: Vector3, out: Vector3) -> bool:
	for turn in TURNS: for up in UPS:
		var way := Vector3(sin(turn * TAU / TURNS) * cos(up), sin(up), cos(turn * TAU / TURNS) * cos(up))
		if way.dot(out) > TOWARDS and not all.intersect_segment(at + way * 0.003 + out * 0.002, at + way * AWAY): return true
	return false

func _laid(cloth: CharacterPart, corner: int, bones: Array[Transform3D], lies: Cloth) -> Vector3:
	var at := _placed(cloth, corner, bones)
	var rest := cloth.positions[corner]
	var down := cloth.rounds[corner * 4 + 3] / 255.0
	if down <= 0.0: return at
	var legs := lies.legs
	var around := Vector2(rest.x, rest.z) / maxf(Vector2(rest.x, rest.z).length(), 0.01)
	var leg := lerpf(legs.z, legs.y, smoothstep(-0.12, 0.12, rest.x))
	var kick := maxf(minf(leg, 1.0) * around.y, 0.0) * down * (1.0 - legs.x)
	var by := Vector3(0.0, known.CLOTH_KICKED.y, known.CLOTH_KICKED.x * signf(around.y)) * kick
	if legs.x <= 0.0: return at + by
	var size := Vector2(lies._around.x, lies._around.z).lerp(Vector2(lies._around.y, lies._around.w), down)
	var across := rest.x / maxf(size.y, 0.01)
	var above := clampf(rest.z - size.x * sqrt(maxf(1.0 - across * across, 0.0)), -known.LAP_THICK, known.LAP_THICK)
	var bends := smoothstep(known.LAP_SHARES.x, known.LAP_SHARES.y, down)
	var to := Vector2(lerpf(lies._around.x, known.LAP_BEND.x, minf(down / known.LAP_SHARES.x, 1.0)), known.LAP_BEND.y).lerp(known.LAP_HEM, bends * bends * (down - known.LAP_SHARES.x) / (1.0 - known.LAP_SHARES.x))
	to += Vector2(bends, 1.0 - bends * 0.8).normalized() * above
	to.y += maxf(leg - 1.0, 0.0) * known.LAP_RISES * minf(down / known.LAP_SHARES.x, 1.0)
	to.y -= known.LAP_SINKS * (1.0 - smoothstep(0.0, known.BETWEEN_LEGS, absf(rest.x)))
	var there := smoothstep(0.0, known.LAP_BEGINS, down) * legs.x
	var front := smoothstep(known.LAP_FRONT.x, known.LAP_FRONT.y, rest.z) * there * (1.0 - smoothstep(known.BESIDE_LEGS.x, known.BESIDE_LEGS.y, absf(rest.x)))
	var wider: float = smoothstep(known.LAP_SIDES.x, known.LAP_SIDES.y, absf(rest.x)) * smoothstep(known.LAP_WIDENS.x, known.LAP_WIDENS.y, rest.z) * known.LAP_WIDER * there
	by += Vector3(signf(rest.x) * wider, (to.y - at.y) * front, (to.x - at.z) * front)
	return at + by + Vector3(around.x * known.CLOTH_SPREADS, 1.0, around.y * known.CLOTH_SPREADS) * maxf(known.CLOTH_LIES - at.y - by.y, 0.0) * legs.x

func _below_lap(at: Vector3, rest: Vector3, lies: Cloth) -> Vector3:
	if lies.legs.x <= 0.0 or rest.y >= lies.waist.w or rest.z < known.TAILS: return Vector3.ZERO
	var up := Vector3(lies.waist.x, sqrt(1.0 - lies.waist.x * lies.waist.x - lies.waist.y * lies.waist.y), lies.waist.y)
	var over := maxf(at.dot(up) - lies.waist.z + known.BELOW_WAIST, 0.0) * smoothstep(known.SOLES.x, known.SOLES.y, rest.y)
	return -up * over * minf(lies.legs.x / known.GIVES_WAY, 1.0)
