extends "res://tests/checks.gd"
# Whether the drawn line stays whole around legs that swing, spread and are lifted, with everyone. It's made thinner in folds, which are
# worked out once, for legs that hang down: so wherever one of those is open it has to be there again, and that of a sole may not come
# through its foot. That's done where it's drawn, so this does the same as outline.gdshaderinc, with the numbers from there.

const SHADER := "res://game/characters/outline.gdshaderinc"
const JOINTS := 4
const LEVEL := 1
# With their feet
const LEGS: Array[int] = [4, 5, 22, 23]
# In which ways of moving that's looked at, and after how many seconds
const MOVES: Array[StringName] = [&"walk", &"run", &"jump", &"fly", &"dance", &"sit"]
const AFTER: Array[float] = [0.45, 0.8]
# A fold is open where nothing else is this close in front of it, neither straight ahead nor aside from that, in metres
const OPEN := 0.045
const ASIDE := 1.2
const OFF := 0.004
# The inside of legs and what's below the body, seen from who stands: how high up and how far back that is
const HIGH := 0.36
const BACK := -0.1
# A line that has less of its width than this can hardly be seen, and how many of those that are open may be so
const SEEN := 0.4
const TORN := 0.02
# What's below this is a sole, and it's looked at through where a foot is at least this thick, in metres
const SOLE := 0.012
const THICK := 0.02
const THICKEST := 0.2
const THROUGH := 0.02

var known: Dictionary[String, Variant] = {}

func run() -> void:
	for found in RegEx.create_from_string("const (?:float|vec2) (\\w+) = (.*);").search_all(FileAccess.get_file_as_string(SHADER)):
		var number := Expression.new()
		number.parse(found.get_string(2).replace("vec2", "Vector2"))
		known[found.get_string(1)] = number.execute()
	for species: String in Looks.SPECIES: _stays_whole(species)
	_stands_as_before()

func _stays_whole(species: String) -> void:
	var one := EveryWay.new({ species = species, clothes = "none", back = "none" })
	var body: CharacterPart = load(CharacterShapes.FOLDER + "%s-body-%d.res" % [species, LEVEL])
	var index := body.index()
	var folds := PackedInt32Array()
	var soles := PackedInt32Array()
	for corner in body.positions.size():
		var at := body.positions[corner]
		if body.own.decode_half(corner * 8 + 6) >= 8.0: continue
		if at.y < SOLE and body.normals[corner].y < -0.9: soles.append(corner)
		elif at.y < HIGH and at.z > BACK and 1.0 - _fold(body, corner) < SEEN: folds.append(corner)
	var open := 0
	var torn := 0
	var seen := 0
	var through := 0
	for named in MOVES: for style in EveryWay.styles(named):
		one.again()
		one.does(named, style)
		one.animal._time = 0.0
		var done := 0
		for time in AFTER:
			while done < roundi(time / EveryWay.FRAME):
				one.step(done)
				done += 1
			var bones: Array[Transform3D] = []
			var animal := one.animal
			for bind in animal.figure.skin.get_bind_count(): bones.append(animal.figure.skeleton.get_bone_global_pose(animal.figure.skin.get_bind_bone(bind)) * animal.figure.skin.get_bind_pose(bind))
			var at := PackedVector3Array()
			for corner in body.positions.size(): at.append(_placed(body, corner, bones))
			var faces := PackedVector3Array()
			for corner in index: faces.append(at[corner])
			var fur := TriangleMesh.new()
			fur.create_from_faces(faces)
			var moved := animal.figure._legs_moved_shown
			for corner in folds:
				var out := _faces(body, corner, bones)
				if not _is_open(fur, at[corner], out): continue
				open += 1
				torn += int((1.0 - _fold(body, corner) * (1.0 - moved * _in_legs(body.positions[corner]))) < SEEN)
			for corner in soles:
				var out := _faces(body, corner, bones)
				var hit := fur.intersect_segment(at[corner] - out * OFF, at[corner] - out * THICKEST)
				if not hit or at[corner].distance_to(hit.position) < THICK: continue
				seen += 1
				through += int(_forward(body, corner, moved) > at[corner].distance_to(hit.position))
	is_true(open > 0 and torn < open * TORN, "%s: %.1f%% of open folds have no line" % [species, 100.0 * torn / maxi(open, 1)])
	is_true(seen > 0 and through < seen * THROUGH, "%s: the lines of %.1f%% of a sole come through the foot" % [species, 100.0 * through / maxi(seen, 1)])
	one.animal.free()

# Those who only stand there keep the lines they were drawn with
func _stands_as_before() -> void:
	for species: String in Looks.SPECIES:
		var one := EveryWay.new({ species = species, clothes = "none", back = "none" })
		one.does(&"idle", 0)
		for i in 60: one.step(i)
		is_equal(one.animal.figure._legs_moved_shown, 0.0, "%s stands" % species)
		one.animal.free()

func _fold(body: CharacterPart, corner: int) -> float: return fposmod(body.own.decode_half(corner * 8 + 6) + 0.01, 1.0) / 0.9

func _in_legs(at: Vector3) -> float: return (1.0 - smoothstep(known.LEGS_BELOW.x, known.LEGS_BELOW.y, at.y)) * (1.0 - smoothstep(known.TAIL_BEHIND.x, known.TAIL_BEHIND.y, -at.z))

# How far the line of something that faces straight away is brought forward
func _forward(body: CharacterPart, corner: int, moved: float) -> float:
	var round_there: float = body.rounds[corner * 4] / 255.0 * known.ROUNDEST
	round_there *= 1.0 - (1.0 - known.SOLE_ROUND) * moved * (1.0 - smoothstep(known.SOLE_UP_TO.x, known.SOLE_UP_TO.y, body.positions[corner].y))
	return minf(known.NEARER, round_there * known.NEARER_SHARE) + round_there

func _is_open(fur: TriangleMesh, at: Vector3, out: Vector3) -> bool:
	var side := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
	var other := out.cross(side)
	for way: Vector3 in [out, out + side * ASIDE, out - side * ASIDE, out + other * ASIDE, out - other * ASIDE]:
		if fur.intersect_segment(at + out * OFF, at + out * OFF + way.normalized() * OPEN): return false
	return true

func _placed(part: CharacterPart, corner: int, bones: Array[Transform3D]) -> Vector3:
	var at := Vector3.ZERO
	for k in range(corner * JOINTS, (corner + 1) * JOINTS): if part.weights[k] > 0.0: at += bones[part.joints[k]] * part.positions[corner] * part.weights[k]
	return at

func _faces(part: CharacterPart, corner: int, bones: Array[Transform3D]) -> Vector3:
	var out := Vector3.ZERO
	for k in range(corner * JOINTS, (corner + 1) * JOINTS): if part.weights[k] > 0.0: out += bones[part.joints[k]].basis * part.normals[corner] * part.weights[k]
	return out.normalized()
