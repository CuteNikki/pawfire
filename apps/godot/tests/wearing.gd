extends "res://tests/checks.gd"
# Characters and all they can wear: that there's a shape for everything, and that it all fits together

const LEVELS := 3
# Everything a corner has several numbers of
const OWN := CharacterShapes.OWN_BYTES
const JOINTS := 4
# Where a bow is another one, by where ears are
const ASIDE: Array[String] = ["monkey", "dog", "otter", "deer", "axolotl"]
# Who has a wreath that goes around ears on top, and whose ears begin so far ahead that all else on the head goes around them too
const EARS_ON_TOP: Array[String] = ["cat", "fox", "redPanda", "raccoon", "bear", "mouse"]
const EARS_AHEAD: Array[String] = ["cat", "fox", "redPanda", "raccoon"]
# What stands on a stalk, and goes around nothing
const ON_A_STALK: Array[String] = ["sprout"]
# Those that are made for each head
const ON_ANY_HEAD: Array[String] = ["headphones", "earmuffs", "chef"]
# What has a cup over each ear, how much of its corners are the outer half of those, and how far ahead their middle may be for each metre
# it's aside
const WITH_CUPS: Array[String] = ["headphones", "earmuffs"]
const CUP_SHARE := 0.96
const CUP_AHEAD := 0.22
# The same for the middle of what goes over the head, for each metre it's up
const BAND_AHEAD := 0.36
const BAND_MIDDLE := 0.06
# How far behind the middle of a head, seen from the side, the arms of glasses may go, in metres
const ARMS_END := 0.035
# How far ahead they may end where an ear is in the way, how long the bend at their ends is, how far that goes down, and how far off an
# ear it has to be
const ARMS_END_AHEAD := 0.09
const ARMS_BEND := 0.05
const ARMS_DOWN := 0.018
const ARMS_FREE := 0.01
# In metres. Ears move, so they need a bit of room under a hat, and a bit of one looks like a mistake.
const ROOM := 0.01
# The most that ears do, and for how many frames
const EAR_MOVES := [
	{ rising = 0.0, tilting = 0.0, nodding = 0.0, turning = 0.0, soaked = 0.0, ducked = 0.0, wind = 0.0, shaking = 0.0 },
	{ rising = 6.0 }, { rising = -6.0 }, { nodding = 6.0 }, { nodding = -6.0 }, { tilting = 6.0 }, { tilting = -6.0 },
	{ turning = 8.0 }, { turning = -8.0 }, { soaked = 1.0 }, { ducked = 1.0 }, { wind = 1.0 }, { shaking = 1.0 },
]
const MOVING := 40
# How much something faces ahead to be its front
const FRONT := 0.5
const CLEARLY := 0.09
# How far a name is above whatever is on top of a head
const NAME_GAP := 0.05
const HIGH := 2.0
# The first joint of ears in the shapes, which has others than the skeleton, and those of a tail
const EARS := 24
const TAIL := 7
const BEHIND_TAIL := 11
# The two halves of each arm in the shapes
const LEFT_ARM: Array[int] = [14, 16]
const RIGHT_ARM: Array[int] = [17, 19]
# Where an arm hangs beside a body, and how much of it is within its sleeve, from low to high and to the front and back, in metres
const BESIDE := [0.17, 0.31]
const ALONG_ARM := [-0.18, -0.06]
const AROUND := 0.02
# How well it's known how far something stands off
const RIGHT := 0.003
# The largest step between two corners of the line around a tail, in radians
const RIM_GAP := 0.45
const LEFT_LEG := 4
const RIGHT_LEG := 5
const LEFT_FOOT := 22
const RIGHT_FOOT := 23
const WAIST := 6
# For how many seconds someone sits in each way
const SITS_FOR := 8
# Where a sole's soft parts are, seen from below, and how far around that no cloth may be
const SOLE_AT := Vector2(0.105, 0.03)
const SOLE_SIZE := Vector2(0.066, 0.082)
# How far off the shapes for further away may be, in metres: much less than a pixel there
const ROUGH: Array[float] = [0.0005, 0.0005, 0.003]
# The lowest puff of a vest and the ends of a knot are pressed in by feet that are pulled in all the way, by so much
const PRESSED: Dictionary[String, float] = { vest = 0.005, sailor = 0.0075 }
# Clothes that lie on top of a long tail have no line around it
const LIES_ON_TAILS: Array[String] = ["pinafore"]
# How far around a neck a coat is, and how much a chin goes up for whoever looks up, in metres
const NECK_WIDE := 0.13
const LOOKS_UP := 0.02
# Where a tail comes out of any clothes
const TAIL_OUT := -0.14

var known: Dictionary[String, CharacterPart] = {}

func run() -> void:
	for level in LEVELS:
		for species: String in Looks.SPECIES:
			for clothes: String in Looks.CLOTHES: is_there({ species = species, clothes = clothes }, level)
			for hat: String in Looks.HATS: is_there({ species = species, hat = hat }, level)
			for glasses: String in Looks.GLASSES: is_there({ species = species, glasses = glasses }, level)
			for face: String in Looks.FACES: is_there({ species = species, face = face }, level)
		for neck: String in Looks.NECKWEAR: is_there({ neck = neck }, level)
		for back: String in Looks.BACKS: is_there({ back = back }, level)
	for name in known: is_whole(name, known[name])
	for species: String in Looks.SPECIES:
		for level in LEVELS:
			for clothes: String in Looks.CLOTHES: if clothes != "none": fits_under("%s-body-%d" % [species, level], clothes)
			for hat: String in Looks.HATS: if CharacterShapes.covers(hat): fits_under("%s-covered-%d" % [species, level], hat)
	mouths()
	cups()
	joins()
	sits()
	arms()
	ears()
	bows()
	names()
	beside()
	feet()
	soles_free()
	closes()
	tail_rims()
	spikes()
	below_neckwear()

# Cups sit on the sides of a head, over ears or right in front of them, and never beside the eyes. What holds them goes over the top.
func cups() -> void:
	for species: String in Looks.SPECIES: for hat in WITH_CUPS:
		var most := 0.0
		var high := 0.0
		var corners := known["hat-%s-%s-0" % [hat, species]].positions
		for one in corners:
			most = maxf(most, one.x)
			high = maxf(high, one.y)
		var cup := Vector3.ZERO
		var top := Vector3.ZERO
		for one in corners:
			if one.x > most * CUP_SHARE: cup += one
			if absf(one.x) < BAND_MIDDLE and one.y > high * CUP_SHARE: top += one
		is_true(cup.z < cup.x * CUP_AHEAD, "the %s of a %s sit %.2f ahead" % [hat, species, cup.z / cup.x])
		is_true(top.z < top.y * BAND_AHEAD, "the %s of a %s go over the forehead, by %.2f" % [hat, species, top.z / top.y])

# Every mouth has a cell of its own for each shape, with something in it that keeps clear of the cells around it
func mouths() -> void:
	var picture: Image = (load("res://made/characters/faces.res") as Texture2D).get_image()
	if picture.is_compressed(): picture.decompress()
	var size := FaceCells.CELL / FaceCells.SMALL
	var columns := FaceCells.COLUMNS * FaceCells.SMALL
	var taken: Dictionary[int, String] = {}
	for kind in Looks.MOUTHS:
		for species: String in ["cat", "mouse"]:
			for shape in FaceCells.OWN_MOUTHS + FaceCells.PLAIN_MOUTHS:
				var cell := FaceCells.mouth(shape, kind, species)
				var what := "%s of a %s with %s" % [shape, species, kind]
				if shape in FaceCells.OWN_MOUTHS and species == "cat":
					is_true(cell not in taken, "%s looks like %s" % [what, taken.get(cell, "")])
					taken[cell] = what
				var one := picture.get_region(Rect2i(Vector2i(cell % columns, cell / columns) * size, size))
				var used := one.get_used_rect()
				is_true(used.has_area() and Rect2i(Vector2i.ZERO, size).grow(-1).encloses(used), "%s isn't within its cell: %s" % [what, used])
				if species == "cat": is_drawn(one, what, 2 if kind == "pout" and shape == "smile" else 1)
				# The line down from a nose ends there, so it has to come up to it
				if kind not in ["smile", "underbite"]:
					var end := floori((0.5 - (-18.4 - FaceCells.MOUTH_AT.y) / FaceCells.MOUTH_SPAN.y) * size.y)
					is_true(range(end + 1).any(func(y: int) -> bool: return one.get_pixel(size.x / 2, y).a > 0.5), "%s hangs below its nose" % what)

# A line goes around all that's colored, and it's all in one piece, or as many as there are
func is_drawn(one: Image, what: String, pieces: int) -> void:
	var size := one.get_size()
	var solid: Dictionary[Vector2i, bool] = {}
	for y in size.y: for x in size.x: if one.get_pixel(x, y).a > 0.5: solid[Vector2i(x, y)] = true
	var open := 0
	for spot in solid:
		if one.get_pixelv(spot).b > 0.5: continue
		for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]: if spot + way not in solid: open += 1
	is_equal(open, 0, "%s has a gap in its line" % what)
	var found := 0
	while solid:
		found += 1
		var next: Array[Vector2i] = [solid.keys()[0]]
		solid.erase(next[0])
		while next:
			var spot: Vector2i = next.pop_back()
			for y in range(-1, 2): for x in range(-1, 2): if solid.erase(spot + Vector2i(x, y)): next.append(spot + Vector2i(x, y))
	is_equal(found, pieces, "pieces of %s" % what)

func wearing(what: Dictionary) -> Dictionary:
	return { species = "cat", clothes = "none", hat = "none", glasses = "none", neck = "none", back = "none" }.merged(what, true)

func is_there(what: Dictionary, level: int) -> void:
	for name in CharacterShapes.key_of(wearing(what), level).split(" "):
		var file := name.get_slice("/", 0)
		if file not in known:
			var path := CharacterShapes.FOLDER + file + ".res"
			var part: CharacterPart = load(path) if ResourceLoader.exists(path) else null
			is_true(part != null, "there's no %s" % file)
			if not part: continue
			known[file] = part
		if "/" in name:
			var by := name.get_slice("/", 1)
			is_true(by in known[file].under_corners, "%s doesn't know what's seen under %s" % [file, by])

func is_whole(name: String, part: CharacterPart) -> void:
	var count := part.positions.size()
	var index := part.index()
	is_true(count > 0 and index.size() > 0 and index.size() % 3 == 0, "%s has no triangles" % name)
	is_equal([part.normals.size(), part.own.size(), part.joints.size(), part.weights.size()], [count, count * OWN, count * JOINTS, count * JOINTS], "numbers for each corner of %s" % name)
	is_true(range_of(index) < count, "%s has triangles without corners" % name)
	is_true(part.rounds.size() == count * CharacterShapes.ROUND_BYTES, "%s: not all corners know how round they are for their line" % name)

func range_of(index: PackedInt32Array) -> int:
	var most := -1
	for one in index: most = maxi(most, one)
	return most

# What's left of a part is some of its own triangles, and nothing is left out that shows
func fits_under(name: String, by: String) -> void:
	var part: CharacterPart = known.get(name)
	if not part or by not in part.under_corners: return
	var what := "%s under %s" % [name, by]
	var corners := PackedInt32Array()
	var pairs := part.under_corners[by]
	var in_order := pairs.size() % 2 == 0
	var before := 0
	for i in range(0, pairs.size(), 2):
		in_order = in_order and pairs[i] >= before and pairs[i + 1] > pairs[i] and pairs[i + 1] <= part.positions.size()
		before = pairs[i + 1]
		for corner in range(pairs[i], pairs[i + 1]): corners.append(corner)
	is_true(in_order, "%s: corners are out of order" % what)
	var index := part.index(by)
	if range_of(index) >= corners.size():
		is_true(false, "%s: triangles without corners" % what)
		return
	var left: Dictionary[Vector3i, bool] = {}
	for i in range(0, index.size(), 3): left[Vector3i(corners[index[i]], corners[index[i + 1]], corners[index[i + 2]])] = true
	var found := 0
	var missing := 0
	var whole := part.index()
	for i in range(0, whole.size(), 3):
		var one := Vector3i(whole[i], whole[i + 1], whole[i + 2])
		if one in left: found += 1
		elif is_shown(part, one): missing += 1
	is_equal(found, left.size(), "%s: triangles that it has itself" % what)
	# From far away there may be so few that all of them show
	is_true(found > 0 and (found * 3 < whole.size() or name.ends_with("2")), "%s: %d of %d triangles are left" % [what, found, whole.size() / 3])
	is_equal(missing, 0, "%s: missing triangles of a tail or an ear" % what)

# Those that move on their own, and so aren't always where they'd be covered
func is_shown(part: CharacterPart, triangle: Vector3i) -> bool:
	for i in 3:
		var joint := part.joints[triangle[i] * JOINTS]
		var is_tail := joint >= TAIL and joint < BEHIND_TAIL and part.positions[triangle[i]].z < TAIL_OUT
		if joint < EARS and not is_tail: return false
	return true

# All of it in one mesh, each with its own triangles
func joins() -> void:
	for species: String in Looks.SPECIES:
		var key := CharacterShapes.key_of(wearing({ species = species, clothes = "sweater", hat = "beanie", glasses = "round", neck = "scarf" }), 1)
		var mesh := CharacterShapes.take(key, true)
		var arrays := mesh.surface_get_arrays(0)
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var at := 0
		var off := 0
		for name in key.split(" "):
			var part := known[name.get_slice("/", 0)]
			var by := name.get_slice("/", 1) if "/" in name else ""
			var wanted := part.index(by)
			var corners := PackedVector3Array()
			if by: for i in range(0, part.under_corners[by].size(), 2): corners.append_array(part.positions.slice(part.under_corners[by][i], part.under_corners[by][i + 1]))
			else: corners = part.positions
			for i in wanted.size():
				if not positions[index[at + i]].is_equal_approx(corners[wanted[i]]): off += 1
			at += wanted.size()
		is_equal([at, off], [index.size(), 0], "a whole %s" % species)
		CharacterShapes.release(key)

# Only what leaves the top of a head free has another shape for wool
func sits() -> void:
	for hat: String in Looks.HATS:
		if hat == "none": continue
		var open: bool = CharacterShapes.info.hats[hat].open
		for species: String in Looks.SPECIES:
			var on := CharacterShapes.hat_on({ hat = hat, species = species })
			is_equal(on, hat + fit_of(hat, species) if open else hat, "%s of a %s" % [hat, species])
			is_true(on in CharacterShapes.info.crowns, "nobody knows how high %s is" % on)
		if open: is_true(top_of(hat, "sheep") > top_of(hat, "cat"), "%s is as low on wool as on fur" % hat)

# What the shape of something open on a head is called after, for an animal
func fit_of(hat: String, species: String) -> String:
	if hat in ON_ANY_HEAD: return "-" + species
	if species == "sheep": return "-wool"
	if hat == "ribbon": return "-aside" if species in ASIDE else "-" + species
	if hat in ON_A_STALK: return ""
	return "-" + species if species in (EARS_ON_TOP if hat == "flowers" else EARS_AHEAD) else ""

# The arms of glasses end at the sides of a head, on everyone: nothing goes around behind it
func arms() -> void:
	for glasses: String in Looks.GLASSES:
		if glasses == "none": continue
		for species: String in Looks.SPECIES:
			for level in LEVELS:
				var back := INF
				var parts := parts_of({ glasses = glasses, species = species }, "glasses", level)
				for part in parts: for at in part.positions: back = minf(back, at.z)
				is_true(back > -ARMS_END and back < ARMS_END_AHEAD, "%s glasses of a %s end at %.3f at level %d" % [glasses, species, back, level])
				var end := end_of_arm(parts, back, known["%s-bare-%d" % [species, level]])
				is_true(end.x > ARMS_DOWN, "%s glasses of a %s don't bend down at their ends, but by %.4f at level %d" % [glasses, species, end.x, level])
				is_true(end.y > ARMS_FREE, "%s glasses of a %s end %.4f from an ear at level %d" % [glasses, species, end.y, level])

# How far down the end of an arm goes from its highest spot nearby, and how far it is from an ear, or whatever else moves on a head
func end_of_arm(parts: Array[CharacterPart], back: float, head: CharacterPart) -> Vector2:
	var ends := PackedVector3Array()
	for part in parts: for at in part.positions: if at.x > 0.0 and at.z < back + ARMS_BEND: ends.append(at)
	var tip := ends[0]
	var highest := -INF
	for at in ends:
		if at.z < tip.z: tip = at
		highest = maxf(highest, at.y)
	var free := INF
	for i in head.positions.size(): if head.joints[i * JOINTS] >= EARS: free = minf(free, head.positions[i].distance_to(tip))
	return Vector2(highest - tip.y, free)

func top_of(hat: String, species: String) -> float:
	var top := -INF
	for part in parts_of({ hat = hat, species = species }, "hat", 0): for at in part.positions: top = maxf(top, at.y)
	return top

# All shapes that something worn is made of, on someone
func parts_of(what: Dictionary, begins: String, level: int) -> Array[CharacterPart]:
	var all: Array[CharacterPart] = []
	for name in CharacterShapes.key_of(wearing(what), level).split(" "): if name.begins_with(begins + "-"): all.append(known[name])
	return all

# On an animal that wears it, ears come clearly out of a hat or are under it
func ears() -> void:
	var look := Looks.random_look(PawRandom.new(3).next)
	var animal := Animal.new(look)
	root.add_child(animal)
	for hat: String in Looks.HATS:
		if not CharacterShapes.covers(hat): continue
		var part := known["hat-%s-1" % hat]
		var faces := PackedVector3Array()
		for corner in part.index(): faces.append(part.positions[corner])
		var shape := TriangleMesh.new()
		shape.create_from_faces(faces)
		for species: String in Looks.SPECIES:
			animal.set_look(look.merged({ species = species, hat = hat }, true))
			var bones := animal.figure.skeleton
			var was := bones.get_bone_global_rest(Bones.EARS).origin - bones.get_bone_global_rest(Bones.HEAD).origin
			var place := bones.get_bone_pose_position(Bones.EARS)
			var size := bones.get_bone_pose_scale(Bones.EARS)
			var last: int = EARS + CharacterShapes.species(species).ears.size()
			var head := known["%s-covered-1" % species]
			var count := 0
			var above := -INF
			for i in head.positions.size():
				var joint := head.joints[i * JOINTS]
				if joint < EARS or joint >= last: continue
				count += 1
				var at := (head.positions[i] - was) * size + place
				var hit := shape.intersect_ray(Vector3(at.x, HIGH, at.z), Vector3.DOWN)
				if hit: above = maxf(above, at.y - hit.position.y)
			is_true(count > 0, "a %s has no ears" % species)
			is_true(above < -ROOM or above > CLEARLY, "ears of a %s are %.3f above its %s" % [species, above, hat])
	animal.queue_free()

# However ears move, a bow at the foot of one stays in front of it
func bows() -> void:
	var animal := Animal.new(Looks.random_look(PawRandom.new(3).next))
	root.add_child(animal)
	for species: String in Looks.SPECIES:
		var look := { species = species, hat = "ribbon" }
		animal.set_look(animal.look.merged(look, true))
		var bow := parts_of(look, "hat", 1)
		var spots := PackedVector3Array()
		for part in bow: spots.append_array(part.positions)
		var middle := Vector3.ZERO
		for at in spots: middle += at / spots.size()
		var faces := PackedVector3Array()
		var out := middle.normalized()
		for part in bow:
			var corners_of := part.index()
			for i in range(0, corners_of.size(), 3):
				var corners := corners_of.slice(i, i + 3)
				if part.normals[corners[0]].dot(out) > FRONT: for corner in corners: faces.append(part.positions[corner])
		var shape := TriangleMesh.new()
		shape.create_from_faces(faces)
		var through := {}
		for moved: Dictionary in EAR_MOVES:
			for what: String in EAR_MOVES[0]: animal._ears.set(what, moved.get(what, EAR_MOVES[0][what]))
			for frame in MOVING:
				animal._ears.update(&"open", &"cat", 0.0, 1, frame / 60.0, 1.0 / 60.0)
				if frame % 5 == 0 and cuts(animal, known["%s-bare-1" % species], shape): through[moved.keys()[0] if moved.size() == 1 else "rest"] = true
		is_true(through.is_empty(), "an ear of a %s comes through its bow: %s" % [species, through.keys()])
	animal.queue_free()

# Whether an ear comes through something on a head
func cuts(animal: Animal, head: CharacterPart, shape: TriangleMesh) -> bool:
	var bones := animal.figure.skeleton
	for i in animal._ears.turns.size(): bones.set_bone_pose_rotation(Bones.EARS + i, animal._ears.turns[i])
	var back := bones.get_bone_global_pose(Bones.HEAD).affine_inverse()
	var turned: Array[Transform3D] = []
	for bind in animal.figure.skin.get_bind_count():
		turned.append(back * bones.get_bone_global_pose(animal.figure.skin.get_bind_bone(bind)) * animal.figure.skin.get_bind_pose(bind))
	var at: Dictionary[int, Vector3] = {}
	for i in head.positions.size():
		if head.joints[i * JOINTS] < EARS: continue
		at[i] = Vector3.ZERO
		for j in range(i * JOINTS, (i + 1) * JOINTS): at[i] += turned[head.joints[j]] * head.positions[i] * head.weights[j]
	var corners_of := head.index()
	for i in corners_of.size():
		var from := corners_of[i]
		var to := corners_of[i - i % 3 + (i + 1) % 3]
		if from in at and to in at and shape.intersect_segment(at[from], at[to]): return true
	return false

# A name is above whatever is on a head, but not far off
func names() -> void:
	for hat: String in Looks.HATS:
		if hat == "none": continue
		for species: String in Looks.SPECIES:
			var taller: float = CharacterShapes.info.hats[hat].taller[species]
			var gap := Avatar.LABEL_HEIGHT + taller - top_of(hat, species)
			is_true(gap > NAME_GAP, "the name of a %s is %.3f above its %s" % [species, gap, hat])
			is_true(taller >= 0.0 and taller < 0.4, "%s makes a %s %.3f taller" % [hat, species, taller])

# Bodies end where they stand
func feet() -> void:
	var soles: float = CharacterShapes.info.soles
	for species: String in Looks.SPECIES:
		var lowest := INF
		var body: CharacterPart = known["%s-body-0" % species]
		for i in body.positions.size(): if body.joints[i * JOINTS] not in LEFT_ARM + RIGHT_ARM: lowest = minf(lowest, body.positions[i].y)
		is_true(absf(lowest - soles) < 0.002, "a %s ends %.3f from its soles" % [species, lowest - soles])

# Whichever way someone sits or lies, no cloth is in front of their soles. All animals have the same feet, and both are alike.
func soles_free() -> void:
	var animal := Animal.new(Looks.random_look(PawRandom.new(3).next))
	var ways: Array[Callable] = [Poses.sit, Poses.lie, Poses.lie_on_side, Poses.lie_on_back]
	for some: Array in Fidgets.SITTING: for way: Callable in some: if way not in ways: ways.append(way)
	is_true(ways.size() > 30, "only %d ways to sit" % ways.size())
	# Many of them are the same for the legs and the waist
	var bent: Dictionary[Array, String] = {}
	for way in ways: for i in SITS_FOR * 10:
		var pose := Joints.new()
		way.call(pose, i / 10.0, 1.0)
		for leg: float in [pose.left_leg, pose.right_leg]: bent[[snappedf(leg, 0.02), snappedf(pose.leg_spread, 0.02), snappedf(pose.chest_lean, 0.03), snappedf(pose.chest_twist, 0.03), snappedf(pose.chest_sway, 0.03)]] = way.get_method()
	var to_hips := Transform3D(Basis.IDENTITY, -Trunk.HIPS_AT)
	for level in LEVELS:
		var foot := foot_of(known["cat-body-%d" % level])
		for clothes: String in Looks.CLOTHES:
			# Hems that hang are laid over the legs when they're drawn
			if clothes == "none" or clothes in CharacterShapes.info.hangs: continue
			var cloth: CharacterPart = known["clothes-%s-%d" % [clothes, level]]
			var near: Array[int] = []
			for i in cloth.positions.size():
				var at := cloth.positions[i]
				if cloth.joints[i * JOINTS] not in LEFT_ARM + RIGHT_ARM and at.z > 0.0 and at.y < 0.45 and at.x > -0.06: near.append(i)
			var most := 0.0
			var how := ""
			for one: Array in bent:
				animal.pose = Joints.new()
				animal.pose.rest = 1.0
				animal.pose.leg_spread = one[1]
				var leg := animal.left_leg.at(animal.pose, one[0], 0.0, 0.0, 0.0, animal._planting(), animal._ring)
				var bones: Dictionary[int, Transform3D] = {
					0: to_hips,
					LEFT_LEG: leg * Transform3D(Basis.IDENTITY, -Trunk.LEG_AT),
					RIGHT_LEG: animal.right_leg.at(animal.pose, one[0], 0.0, 0.0, 0.0, animal._planting(), animal._ring) * Transform3D(Basis.IDENTITY, -Trunk.LEG_AT * Vector3(-1.0, 1.0, 1.0)),
					WAIST: Transform3D(Basis(Trunk.turned(one[2], one[3], one[4])), Trunk.CHEST_AT - Trunk.HIPS_AT) * Transform3D(Basis.IDENTITY, -Trunk.CHEST_AT),
				}
				# Those of someone who sits do the same as their legs
				bones[LEFT_FOOT] = bones[LEFT_LEG]
				bones[RIGHT_FOOT] = bones[RIGHT_LEG]
				# As seen from the foot
				var back := bones[LEFT_LEG].affine_inverse()
				for joint in bones: bones[joint] = back * bones[joint]
				for i in near:
					var at := Vector3.ZERO
					for k in range(i * JOINTS, (i + 1) * JOINTS): if cloth.weights[k] > 0.0: at += bones[cloth.joints[k]] * cloth.positions[i] * cloth.weights[k]
					if Vector2((at.x - SOLE_AT.x) / SOLE_SIZE.x, (at.z - SOLE_AT.y) / SOLE_SIZE.y).length() > 1.0: continue
					var sole := foot.intersect_ray(Vector3(at.x, -1.0, at.z), Vector3.UP)
					if sole and sole.position.y - at.y > most:
						most = sole.position.y - at.y
						how = "%s, legs at %.2f" % [bent[one], one[0]]
			is_true(most < ROUGH[level] + PRESSED.get(clothes, 0.0), "%s-%d is %.4f in front of a sole: %s" % [clothes, level, most, how])
	animal.free()

# Only a left leg
func foot_of(body: CharacterPart) -> TriangleMesh:
	var faces := PackedVector3Array()
	var corners_of := body.index()
	for i in range(0, corners_of.size(), 3):
		var three := corners_of.slice(i, i + 3)
		if Array(three).all(func(corner: int) -> bool: return body.joints[corner * JOINTS] in [LEFT_LEG, LEFT_FOOT]): for corner in three: faces.append(body.positions[corner])
	var foot := TriangleMesh.new()
	foot.create_from_faces(faces)
	return foot

# A raincoat goes on up into the head all around, with room to look up, so no fur of the neck shows above its collar
func closes() -> void:
	var up := Trunk.HEAD_AT
	for level in LEVELS:
		var coat: CharacterPart = known["clothes-raincoat-%d" % level]
		var top := -INF
		for at in coat.positions: top = maxf(top, at.y)
		for species: String in Looks.SPECIES:
			var head: CharacterPart = known["%s-bare-%d" % [species, level]]
			var faces := PackedVector3Array()
			var corners_of := head.index()
			for corner in corners_of: faces.append(head.positions[corner] + up)
			var shape := TriangleMesh.new()
			shape.create_from_faces(faces)
			var most := -INF
			for i in 24:
				var from := Vector3(0, up.y - 0.35, 0) + Vector3.BACK.rotated(Vector3.UP, i / 24.0 * TAU) * NECK_WIDE
				var chin := shape.intersect_ray(from, Vector3.UP)
				if chin: most = maxf(most, chin.position.y)
			is_true(top - most > LOOKS_UP, "a raincoat ends %.3f above the chin of a %s at level %d" % [top - most, species, level])

# Wherever a tail comes out of clothes there's a line around it. The raincoat and the overalls go on below it, so it's all around there.
func tail_rims() -> void:
	for clothes: String in Looks.CLOTHES:
		if clothes == "none": continue
		for species: String in Looks.SPECIES:
			var what := "%s-%s" % [clothes, species]
			is_true(what in CharacterShapes.info.rims or clothes in LIES_ON_TAILS and not CharacterShapes.species(species).tail.short, "%s has no line around its tail" % what)
			if clothes not in ["raincoat", "overalls"] or not CharacterShapes.species(species).tail.short: continue
			for level in LEVELS:
				var rim: CharacterPart = known["tail-%s-%d" % [what, level]]
				var middle := Vector3.ZERO
				for at in rim.positions: middle += at / rim.positions.size()
				var ways: Array[float] = []
				for at in rim.positions: ways.append(atan2(at.x - middle.x, at.y - middle.y))
				ways.sort()
				var most := ways[0] + TAU - ways[-1]
				for i in ways.size() - 1: most = maxf(most, ways[i + 1] - ways[i])
				is_true(most < RIM_GAP, "the line around the tail of %s-%d has a gap of %.2f" % [what, level, most])

# What hangs loosely gives way to a paw, and a wide sleeve to the chest, by so much, in metres
const GIVES_WAY: Dictionary[String, Dictionary] = { pinafore = { body = 0.0575 }, robe = { body = 0.013, sleeve = 0.02 }, coat = { body = 0.013 } }

# How far clothes stand off beside an arm is what's known about them, for arms to hang down next to them and not in them
func beside() -> void:
	for clothes: String in Looks.CLOTHES:
		var off: Dictionary = CharacterShapes.info.besideArm[clothes]
		var measured := { body = 0.0, sleeve = 0.0 }
		if clothes != "none":
			measured.body = stands_off("clothes-%s-0" % clothes, false, BESIDE)
			measured.sleeve = stands_off("clothes-%s-0" % clothes, true, ALONG_ARM)
		for what: String in measured: is_true(absf(measured[what] - GIVES_WAY.get(clothes, {}).get(what, 0.0) - off[what]) < RIGHT, "the %s of %s stands off by %.4f and not %.4f" % [what, clothes, measured[what], off[what]])

# At most, to the side, and for an arm on the side that faces the body
func stands_off(name: String, is_arm: bool, heights: Array) -> float:
	var cloth := solid(known[name], is_arm)
	if not cloth: return 0.0
	var fur := solid(known["cat-body-0"], is_arm)
	var side := Vector3.LEFT if is_arm else Vector3.RIGHT
	var most := 0.0
	for up in 12: for along in 7:
		var from := Vector3(0.0, lerpf(heights[0], heights[1], up / 11.0), lerpf(-AROUND, AROUND, along / 6.0)) + side
		var on := cloth.intersect_ray(from, -side)
		var below := fur.intersect_ray(from, -side)
		if on and below: most = maxf(most, (on.position - below.position).dot(side))
	return most

# Only an arm of it, which is around the middle there, or only all the rest
func solid(part: CharacterPart, is_arm: bool) -> TriangleMesh:
	var faces := PackedVector3Array()
	var corners_of := part.index()
	for i in range(0, corners_of.size(), 3):
		var joint := part.joints[corners_of[i] * JOINTS]
		if joint in LEFT_ARM if is_arm else joint not in LEFT_ARM + RIGHT_ARM: for k in 3: faces.append(part.positions[corners_of[i + k]])
	if not faces: return null
	var shape := TriangleMesh.new()
	shape.create_from_faces(faces)
	return shape

# Where the lowest spike of a dragon is, which corners of it are outside of the cloth, and how far it stays away from any tail, in metres
const SPIKE_AT := Vector2(0.335, 0.385)
const SPIKE_OUT := -0.185
const SPIKE_WIDE := 0.02
const SPIKE_FREE := 0.004
const TAIL_JOINTS: Array[int] = [7, 8, 9, 10]

func spikes() -> void:
	var spike: Array[Vector3] = []
	for at in known["clothes-dragon-0"].positions: if absf(at.x) < SPIKE_WIDE and at.y > SPIKE_AT.x and at.y < SPIKE_AT.y and at.z < SPIKE_OUT: spike.append(at)
	is_true(spike.size() > 5, "a dragon has no spike above its tail")
	for species: String in Looks.SPECIES:
		var body: CharacterPart = known["%s-body-0" % species]
		var least := INF
		for i in body.positions.size():
			var pull := 0.0
			for k in JOINTS: if body.joints[i * JOINTS + k] in TAIL_JOINTS: pull += body.weights[i * JOINTS + k]
			if pull < 0.5: continue
			var at := body.positions[i] + Vector3.FORWARD * float(CharacterShapes.info.tailOut.dragon) * pull
			for tip in spike: least = minf(least, at.distance_to(tip))
		is_true(least > SPIKE_FREE, "the spike of a dragon is %.4f from the tail of a %s" % [least, species])

# A coat has no thick collar below what's tied over it, and is the usual one with everything else. Its neck still goes up into the head.
func below_neckwear() -> void:
	for level in LEVELS:
		for clothes: String in Looks.CLOTHES: for neck: String in Looks.NECKWEAR:
			if clothes == "none": continue
			var shape := "coatTied" if clothes == "coat" and neck != "none" else clothes
			var pieces := CharacterShapes.key_of(wearing({ clothes = clothes, neck = neck }), level).split(" ")
			is_true("clothes-%s-%d" % [shape, level] in pieces, "%s with %s isn't made of %s at level %d" % [clothes, neck, shape, level])
			if shape != clothes: is_true("clothes-%s-%d" % [clothes, level] not in pieces, "%s with %s is there twice" % [clothes, neck])
		var tied: CharacterPart = load(CharacterShapes.FOLDER + "clothes-coatTied-%d.res" % level)
		var usual: CharacterPart = known["clothes-coat-%d" % level]
		is_true(absf(top_at(tied) - top_at(usual)) < NECK_RIGHT, "the neck of a tied coat ends at %.3f" % top_at(tied))

const NECK_RIGHT := 0.01

func top_at(part: CharacterPart) -> float:
	var top := -INF
	for at in part.positions: top = maxf(top, at.y)
	return top
