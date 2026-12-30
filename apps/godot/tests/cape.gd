extends "res://tests/checks.gd"
# Whether arms and short tails stay in front of a cape, whatever they do. That's done where it's drawn, so this does the same as `on_back` and
# `cloth_moved` in loose_ends.gdshaderinc without any wind, with the numbers from there.

const SHADER := "res://game/characters/loose_ends.gdshaderinc"
const LEVELS: Array[int] = [0, 2]
const JOINTS := 4
# Arms and their sleeves, as joints of the shapes
const ARMS: Array[int] = [2, 3, 14, 15, 16, 17, 18, 19, 20, 21]
const CLOTHES: Array[String] = ["none", "sweater", "raincoat", "robe", "coat"]
# The same for tails, with whose clothes and in what that's looked at
const TAILS: Array[int] = [7]
const WITH_TAILS: Array[String] = ["none", "pinafore"]
const MOVES: Array[StringName] = [&"walk", &"run", &"jump", &"fall", &"sit", &"dance"]
const TAIL_OUT := 0.004
# How far an arm may be out at the back of a cape at each level, and how far that's looked for, in metres
const OUT: Array[float] = [0.006, 0.0, 0.015]
const DEEP := 0.5
# In seconds: when it's looked at first, how often, and the length of a step
const FROM := 0.3
const EVERY := 0.45
const STEP := 0.03
# Every so many corners of an arm at the finest level
const SOME := 5
# Cloth further down than this, from 0 to 255, is no part of a collar
const BELOW_COLLAR := 20
# The furthest any of it is from where it hangs by itself, in metres, or it would look torn
const MOST_MOVED := 0.4

# What's drawn of one character, as far as it matters here
class Shapes:
	var cape: CharacterPart
	var index := PackedInt32Array()
	var arms: Array[CharacterPart] = []
	var corners: Array[PackedInt32Array] = []
	var worst := 0.0
	var how := ""
	var moved := 0.0

var known: Dictionary[String, Variant] = {}

func run() -> void:
	for found in RegEx.create_from_string("const (?:float|vec\\d) (\\w+) = (.*);").search_all(FileAccess.get_file_as_string(SHADER)):
		var number := Expression.new()
		number.parse(found.get_string(2).replace("vec", "Vector"))
		known[found.get_string(1)] = number.execute()
	for clothes in CLOTHES:
		var all: Array[Shapes] = []
		for level in LEVELS: all.append(_shapes("cat", clothes, level, ARMS))
		for named: StringName in EveryWay.sets(): for style in Poses.ways_of(named).size(): _goes(EveryWay.new({ back = "cape", clothes = clothes }).does(named, style), all)
		for i in LEVELS.size():
			var what := "%s-%d" % [clothes, LEVELS[i]]
			print("  %s: %.1f cm at most, %s" % [what, all[i].worst * 100.0, all[i].how])
			is_true(all[i].worst < OUT[LEVELS[i]], "with %s an arm is %.1f cm out of the cape: %s" % [what, all[i].worst * 100.0, all[i].how])
			is_true(all[i].moved < MOST_MOVED, "with %s the cape is pulled %.1f cm" % [what, all[i].moved * 100.0])

	for species in Figure.SHORT_TAILS: for clothes in WITH_TAILS:
		var all: Array[Shapes] = [_shapes(species, clothes, 0, TAILS)]
		for named in MOVES: for style in Poses.ways_of(named).size(): _goes(EveryWay.new({ species = species, back = "cape", clothes = clothes }).does(named, style), all)
		print("  %s with %s: %.1f cm at most, %s" % [species, clothes, all[0].worst * 100.0, all[0].how])
		is_true(all[0].worst < TAIL_OUT, "the tail of a %s with %s is %.1f cm out of the cape: %s" % [species, clothes, all[0].worst * 100.0, all[0].how])
		is_true(all[0].moved < MOST_MOVED, "the tail of a %s with %s pulls the cape %.1f cm" % [species, clothes, all[0].moved * 100.0])

func _shapes(species: String, clothes: String, level: int, joints: Array[int]) -> Shapes:
	var all := Shapes.new()
	all.cape = load(CharacterShapes.FOLDER + "back-cape-%d.res" % level)
	var index := all.cape.index()
	for i in range(0, index.size(), 3): if range(i, i + 3).all(func(k: int) -> bool: return all.cape.rounds[index[k] * 4 + 3] > BELOW_COLLAR): all.index.append_array(index.slice(i, i + 3))
	for file: String in [species + "-body"] + ([] if clothes == "none" else ["clothes-" + clothes]):
		var part: CharacterPart = load(CharacterShapes.FOLDER + "%s-%d.res" % [file, level])
		var corners: Dictionary[int, bool] = {}
		for corner in part.index(clothes) if clothes in part.under_corners else part.index(): if part.joints[corner * JOINTS] in joints: corners[corner] = true
		var some := PackedInt32Array()
		for corner in corners: if corner % SOME == 0 or level: some.append(corner)
		all.arms.append(part)
		all.corners.append(some)
	return all

func _goes(one: EveryWay, all: Array[Shapes]) -> void:
	var animal := one.animal
	for i in roundi(one.lasts / STEP):
		one.step(i, STEP)
		if i * STEP < FROM or i % roundi(EVERY / STEP): continue
		var bones: Array[Transform3D] = []
		for bind in animal.figure.skin.get_bind_count(): bones.append(animal.figure.skeleton.get_bone_global_pose(animal.figure.skin.get_bind_bone(bind)) * animal.figure.skin.get_bind_pose(bind))
		for shapes in all: _look_at(shapes, animal, bones, "%s after %.1f s" % [one.title, i * STEP])
	animal.free()

func _look_at(shapes: Shapes, animal: Animal, bones: Array[Transform3D], title: String) -> void:
	var at: Dictionary[int, Vector3] = {}
	for corner in shapes.index:
		if corner in at: continue
		var hangs := _on_back(_placed(shapes.cape, corner, bones), _turned(shapes.cape.normals[corner], animal), shapes.cape.positions[corner], shapes.cape.rounds[corner * 4 + 3] / 255.0, animal)
		at[corner] = hangs[1]
		shapes.moved = maxf(shapes.moved, hangs[0].distance_to(hangs[1]))
	var ahead := _turned(Vector3.BACK, animal)
	var front := -INF
	for corner in at: front = maxf(front, at[corner].dot(ahead))
	var cape: TriangleMesh = null
	for k in shapes.arms.size(): for corner in shapes.corners[k]:
		var spot := _placed(shapes.arms[k], corner, bones)
		if spot.dot(ahead) > front: continue
		if not cape:
			var faces := PackedVector3Array()
			for one in shapes.index: faces.append(at[one])
			cape = TriangleMesh.new()
			cape.create_from_faces(faces)
		var hit := cape.intersect_segment(spot, spot + ahead * DEEP)
		if not hit: continue
		var out := spot.distance_to(hit.position)
		if out <= shapes.worst: continue
		shapes.worst = out
		shapes.how = "%s, at %s" % [title, shapes.arms[k].positions[corner].snappedf(0.001)]

func _placed(part: CharacterPart, corner: int, bones: Array[Transform3D]) -> Vector3:
	var at := Vector3.ZERO
	for k in range(corner * JOINTS, (corner + 1) * JOINTS): if part.weights[k] > 0.0: at += bones[part.joints[k]] * part.positions[corner] * part.weights[k]
	return at

func _turned(way: Vector3, animal: Animal) -> Vector3:
	var turn := animal.figure._back_turned
	return Quaternion(turn.x, turn.y, turn.z, sqrt(maxf(1.0 - turn.x * turn.x - turn.y * turn.y - turn.z * turn.z, 0.0))) * way

# Where it hangs by itself, and where behind the arms
func _on_back(at: Vector3, facing: Vector3, rest: Vector3, down: float, animal: Animal) -> Array[Vector3]:
	var back_out: Vector3 = animal.figure.mesh.get_instance_shader_parameter(&"back_out")
	var by := (rest - known.BACK_MIDDLE as Vector3).normalized() * lerpf(back_out.x, back_out.y, smoothstep(0.0, known.BACK_BEHIND, -rest.z))
	var around := Vector2(rest.x, rest.z)
	if down > 0.0:
		var closer: Vector2 = around.normalized() * maxf(around.length() - known.CAPE_LIES, 0.0) * known.CAPE_FLAT * animal.figure._back_turned.w
		by -= Vector3(closer.x, 0.0, closer.y)
	at += _turned(by, animal) + _moved(at, rest, down, animal._cloth)
	if down <= 0.0: return [at, at]
	var way := _turned(Vector3(rest.x * known.CAPE_ASIDE, 0.0, -1.0).normalized(), animal)
	var arms := animal.figure._arms_shown
	var thick: float = animal.figure.mesh.get_instance_shader_parameter(&"left_shoulder").w
	var far := -INF
	for i: int in [0, 1, 3, 4]: far = maxf(far, _behind_half(at, way, arms[i], arms[i + 1], thick))
	var tail := animal.figure._tail_shown
	if tail.w > 0.0: far = maxf(far, _behind_half(at, way, Vector3(tail.x, tail.y, tail.z), Vector3(tail.x, tail.y, tail.z), tail.w))
	far += (known.CAPE_THICK.x + known.CAPE_THICK.y * maxf(far, 0.0)) * smoothstep(-known.CAPE_OUTSIDE, known.CAPE_OUTSIDE, facing.dot(way))
	far = maxf(far, 0.0) * smoothstep(known.CAPE_FREE.x, known.CAPE_FREE.y, down)
	return [at, at + way * far + Vector3.UP * far * known.CAPE_RISES]

func _behind_half(at: Vector3, way: Vector3, from: Vector3, to: Vector3, thick: float) -> float:
	var there := at - from
	var along := to - from
	var deep := there.dot(way)
	var longer := along.dot(way)
	var aside := there - way * deep
	var along_aside := along - way * longer
	var wide: float = 2.0 * thick * known.TENT
	var share := clampf((longer * wide * 0.5 + aside.dot(along_aside)) / maxf(along_aside.length_squared(), 1e-6), 0.0, 1.0)
	return longer * share - deep + thick - (aside - along_aside * share).length_squared() / wide

func _moved(at: Vector3, rest: Vector3, down: float, cloth: Cloth) -> Vector3:
	if down <= 0.0: return Vector3.ZERO
	var hem := cloth.hem
	var legs := cloth.legs
	var out := Vector2(rest.x, rest.z) / maxf(Vector2(rest.x, rest.z).length(), 0.01)
	var loose := pow(down, 1.4) * (1.0 - smoothstep(known.STANDS, known.LIES, at.distance_to(rest))) * (1.0 - legs.x)
	var aside := Vector2(hem.x, hem.y) + out * hem.w + Vector2(rest.z, -rest.x) * hem.z
	aside -= out * minf(aside.dot(out), 0.0) * (1.0 - known.CLOTH_INWARD)
	var by := Vector3(aside.x, maxf(aside.dot(out), 0.0) * known.CLOTH_RISES, aside.y) * loose
	var kick := maxf(lerpf(legs.z, legs.y, smoothstep(-0.12, 0.12, rest.x)) * out.y, 0.0) * down * (1.0 - legs.x)
	return by + Vector3(0.0, known.CLOTH_KICKED.y, known.CLOTH_KICKED.x * signf(out.y)) * kick
