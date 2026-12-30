extends "res://tests/checks.gd"
# Whether what's around a neck is all above or all below the clothes there, and never in pieces: all around it, a band is seen at every
# angle, but for one stretch behind that lies in a hood, or at none. It's moved where it's drawn, so this does the same as `on_neck`
# and `on_back` in loose_ends.gdshaderinc, with the numbers from there.

const SHADER := "res://game/characters/loose_ends.gdshaderinc"
const LEVELS: Array[int] = [0, 1, 2]
const ANGLES := 32
# At which heights it's looked at from outside, in metres, and from how far away
const FROM := 0.46
const TO := 0.52
const HEIGHTS := 11
const AWAY := 1.0
const MIDDLE := 0.05
# A band counts as seen or as hidden with this share of its heights at each level. The rest is in pieces.
const SEEN: Array[float] = [0.9, 0.8, 0.6]
# Hoods begin this far around, in degrees, and a bow is in front of everything up to there
const HOOD := 85.0
const BOW := 60.0
# From how far around on something is behind, in degrees
const BEHIND := 115.0
# What has a hood, which is on the collar of a cape
const HOODS: Array[String] = ["raincoat", "hoodie", "dragon"]

var known: Dictionary[String, Variant] = {}

func run() -> void:
	for found in RegEx.create_from_string("const (?:float|vec\\d) (\\w+) = (.*);").search_all(FileAccess.get_file_as_string(SHADER)):
		var number := Expression.new()
		number.parse(found.get_string(2).replace("vec", "Vector"))
		known[found.get_string(1)] = number.execute()
	for back: String in ["none", "cape"]: for clothes: String in Looks.CLOTHES:
		if clothes == "none" and back == "none": continue
		for neck: String in Looks.NECKWEAR: if neck != "none": _look_at(clothes, neck, back)
	for clothes: String in Looks.CLOTHES: if clothes != "none" and clothes not in HOODS: for neck: String in ["none", "bow"]: _collar_of_cape(clothes, neck)

# Without a band over it, all of the collar of a cape is seen from behind
func _collar_of_cape(clothes: String, neck: String) -> void:
	var look := Looks.parse_look(Looks.random_look(func() -> float: return 0.0)).merged({ clothes = clothes, neck = neck, back = "cape" }, true)
	var animal := Animal.new(look, 0)
	var out: Vector3 = animal.figure.mesh.get_instance_shader_parameter(&"back_out")
	for level in LEVELS:
		var cape: CharacterPart = load(CharacterShapes.FOLDER + "back-cape-%d.res" % level)
		var worn: CharacterPart = load(CharacterShapes.FOLDER + "clothes-%s-%d.res" % [clothes, level])
		var collar := PackedVector3Array()
		for corner in cape.index(): collar.append(cape.positions[corner] + _on_back(cape.positions[corner], out))
		var over := PackedVector3Array()
		for corner in worn.index(): over.append(worn.positions[corner])
		var shares := _seen_of(_faces(collar), _faces(over), false)
		var pieces := 0
		for i in ANGLES:
			var angle := absf(rad_to_deg(angle_difference(0.0, i * TAU / ANGLES)))
			if angle > BEHIND and shares[i] < SEEN[level]: pieces += 1
		is_true(pieces == 0, "a cape over %s with neck %s at level %d has a collar in pieces at %d angles: %s" % [clothes, neck, level, pieces, shares.map(func(one: float) -> int: return roundi(one * 100.0))])
	animal.free()

func _look_at(clothes: String, neck: String, back: String) -> void:
	var look := Looks.parse_look(Looks.random_look(func() -> float: return 0.0)).merged({ clothes = clothes, neck = neck, back = back }, true)
	var animal := Animal.new(look, 0)
	var out: Vector3 = animal.figure.mesh.get_instance_shader_parameter(&"back_out")
	for level in LEVELS:
		var what := "a %s with %s at level %d" % [neck, "clothes %s and back %s" % [clothes, back], level]
		var over := PackedVector3Array()
		var band := PackedVector3Array()
		for piece in CharacterShapes.key_of(look, level).split(" "):
			var part: CharacterPart = null
			if piece.begins_with("clothes-") or piece.begins_with("back-") or piece.begins_with("neck-"): part = load(CharacterShapes.FOLDER + piece + ".res")
			if not part: continue
			for corner in part.index():
				var at := part.positions[corner]
				if piece.begins_with("neck-"): band.append(at + _on_neck(at, out.z))
				else: over.append(at + (_on_back(at, out) if piece.begins_with("back-") else Vector3.ZERO))
		is_true(band.size() > 0 and over.size() > 0, "nothing to see of %s" % what)
		var is_below := out.z < 0.0
		var shares := _seen_of(_faces(band), _faces(over), is_below)
		var pieces := 0
		var hidden_in_front := 0
		var was_hidden: bool = shares[-1] <= 1.0 - SEEN[level]
		var turns := 0
		for i in ANGLES:
			var share := shares[i]
			if share < 0.0: continue
			var angle := absf(rad_to_deg(angle_difference(0.0, i * TAU / ANGLES)))
			if is_below:
				if angle > BOW and share > 1.0 - SEEN[level]: pieces += 1
				continue
			var is_hidden := share <= 0.5
			if is_hidden and angle < HOOD: hidden_in_front += 1
			if angle < HOOD and share < SEEN[level]: pieces += 1
			if is_hidden != was_hidden: turns += 1
			was_hidden = is_hidden
		is_true(pieces == 0, "%s is in pieces at %d angles: %s" % [what, pieces, shares.map(func(one: float) -> int: return roundi(one * 100.0))])
		is_true(hidden_in_front == 0, "%s is hidden at %d angles in front" % [what, hidden_in_front])
		is_true(turns <= 2, "%s comes and goes %d times" % [what, turns])
	animal.free()

func _faces(faces: PackedVector3Array) -> TriangleMesh:
	var made := TriangleMesh.new()
	made.create_from_faces(faces)
	return made

# Which share of its heights is seen at each angle, or less than 0 where there's none of it. Something below clothes may be seen in the
# opening at their top.
func _seen_of(band: TriangleMesh, over: TriangleMesh, is_below: bool) -> Array[float]:
	var shares: Array[float] = []
	for i in ANGLES:
		var way := Vector3(sin(i * TAU / ANGLES), 0.0, cos(i * TAU / ANGLES))
		var seen := 0
		var all := 0
		for k in HEIGHTS:
			var up := Vector3.UP * lerpf(FROM, TO, float(k) / (HEIGHTS - 1))
			var hit := band.intersect_segment(way * AWAY + up, way * MIDDLE + up)
			if not hit: continue
			var above := over.intersect_segment(way * AWAY + up, way * MIDDLE + up)
			if is_below and not above: continue
			all += 1
			if not above or above.position.dot(way) < hit.position.dot(way): seen += 1
		shares.append(float(seen) / all if all else -1.0)
	return shares

func _on_neck(rest: Vector3, out: float) -> Vector3:
	var around := Vector2(rest.x, rest.z).length()
	return Vector3(rest.x, 0.0, rest.z) / around * out * (1.0 - smoothstep(known.NECK_FREE, known.NECK_KEPT.x if out < 0.0 else known.NECK_KEPT.y, around))

func _on_back(rest: Vector3, out: Vector3) -> Vector3:
	var behind := smoothstep(0.0, known.BACK_BEHIND, -rest.z)
	if out.x == 0.0: behind *= 1.0 - smoothstep(known.COLLAR.x, known.COLLAR.y, rest.y)
	var chest := -out.x * smoothstep(known.CLASP.x, known.CLASP.y, absf(rest.x)) if out.x < 0.0 else out.x
	return (rest - known.BACK_MIDDLE as Vector3).normalized() * lerpf(chest, out.y, behind)
