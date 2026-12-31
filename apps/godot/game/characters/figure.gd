class_name Figure
extends RefCounted
## What's drawn of a character: its bones, the shapes on them and their colors, which shapes it has from how far away, and what those have
## to know while it moves.

# What neckwear is made of, from top to bottom, for prints to go around it: how high, how far around, how thick, and how much wider
# than deep, as in `neckwearField` of Pawfire
const TUBES := {
	collar = [Vector4(0.493, 0.139, 0.018, 1.04)],
	bandana = [Vector4(0.487, 0.158, 0.031, 1.07)],
	scarf = [Vector4(0.501, 0.158, 0.035, 1.07), Vector4(0.457, 0.17, 0.034, 1.08)],
	bow = [Vector4(0.487, 0.132, 0.021, 1.04)],
}
## Far away from any tail.
const NOWHERE := Vector4(0, 0, -9, 0)
## The layer of characters. Fires and lamps leave it out of their `light_cull_mask`, as `game/light.gdshaderinc` has their light on
## characters already: Godot would draw them once more for each, and with their own shadows on them.
const IS_ONE := 1 << 3
## The layer of whoever has a lantern or torch. A lamp needs it left out of its `shadow_caster_mask`: so close to it, they would keep
## its light off half of everything around them, and off themselves.
const HAS_LIGHT := 1 << 2
## By how much its arms or its tail can move before a cape is told, in metres.
const UNSEEN := 0.0003
## How long folds take to be closed again, in seconds, and in which steps lines get thicker, as nobody sees less.
const FOLDS_CLOSE := 1.2
const LINE_STEP := 0.05
## A back that's turned by less than this looks the same, as numbers of a quaternion. A cape falls onto someone whose chest points up
## less than the first of these, and hangs from the second.
const BACK_UNSEEN := 0.002
const CAPE_FALLS := Vector2(0.3, 0.75)
## How thick an arm is without a sleeve, with a little air around it, for a cape to stay behind it, in metres.
const BEHIND_ARM := 0.082
## The same for tails that are too short to hang below a cape: where their middle is, seen from their joint, and how thick they are.
const SHORT_TAILS: Dictionary[String, Vector4] = {
	bunny = Vector4(0.0, 0.038, -0.1, 0.1), bear = Vector4(0.0, 0.03, -0.077, 0.06),
	deer = Vector4(0.0, 0.065, -0.105, 0.06), sheep = Vector4(0.0, 0.036, -0.085, 0.085),
}
## Where on the lower joint of an arm the elbow is, as a share of the way to the wrist.
const ELBOW_ON_LOWER := 0.55
## By what share of it a distance has to be another one to look for a better shape.
const SAME_DISTANCE := 0.01
## How far away the shapes of a level begin, in metres on a usual screen, and which files they are.
const LEVELS_FROM: Array[float] = [0.0, 4.0, 7.5, 18.0]
const LEVELS_FILE: Array[int] = [0, 0, 1, 2]
## From here on it has no lines anymore.
const LINES_END := 34.0
## How much closer someone has to come again for more, for nobody to go back and forth, and how much closer all of this is in
## a crowd.
const LINGERS := 0.9
const CROWDED := 0.6
## The level that whoever just came has, until there was time for a finer shape: it's quick to make.
const ARRIVES := 3
## The shape a shadow is made of: nobody can tell from it how fine its owner is, also by a fire that throws it far, but it's drawn once
## more for every side of every light. It's drawn by itself also where its owner has the same one, whose drawn line would be in there too.
const SHADOWS_FILE := 2
## From how many metres away on it's not even that, but the simple one all of them have together: usually, and in a crowd.
const FAR := 16.0
const FAR_CROWDED := 10.0
## How much of the world a pixel covers a metre away from the camera, on a usual screen 1080 pixels high, and on this one.
static var usual_pixel := 2.0 * tan(deg_to_rad(50.0 / 2.0)) / 1080.0
static var pixel := usual_pixel
## How many are drawn for each of them along one side: fewer than one where the picture is only enlarged to that size.
static var fineness := 1.0
## Whether there are lines around everything.
static var has_lines := true

const PAINT := preload("res://game/characters/character.gdshader")
const PAINT_FADING := preload("res://game/characters/character_clear.gdshader")

static var _line: ShaderMaterial

var skeleton := Skeleton3D.new()
var mesh := MeshInstance3D.new()
## What its shadow is made of, while that's not the same.
var caster := MeshInstance3D.new()
var both: Array[MeshInstance3D] = [mesh, caster]
var skin: Skin
var paint := ShaderMaterial.new()
## Which of the shapes it has, as in `LEVELS_FROM`.
var level := 0
## Whether it's so far away that `FarShadows` has its shadow, and whether it has no lines there.
var is_far := false
var is_plain := false
## How much of it is left out, from 0 to 1, as the camera is about to be in it, and the line it has meanwhile.
var gone := 0.0
var _fading_line: ShaderMaterial
## What it wears, as in `Looks`.
var look: Dictionary = {}
## How far its legs have moved from how they were made, from 0 to 1, and what the lines know of that.
var legs_moved := 0.0
var _legs_moved_shown := 0.0
## The names of the shapes it has and of those it should have, as in `CharacterShapes`.
var _key := ""
var _wanted_key := ""
var _caster_key := ""
var _wanted_caster := ""
## How far away it was the last time that was looked at, and what else decides about its shapes.
var _seen_from := -1.0
var _seen_how := Vector4.ZERO
## What the mesh knows about how its back is turned.
var _back_turned := Vector4.ZERO
## Only with a cape: where a shoulder, an elbow and a paw are as far as that knows, for both arms.
var _arms_shown := PackedVector3Array()
## And where the middle of a short tail is.
var _tail_shown := Vector4.ZERO


func _init() -> void:
	paint.shader = PAINT
	paint.set_shader_parameter(&"bell_middle", Bell.MIDDLE)
	paint.set_shader_parameter(&"soles", CharacterShapes.info.soles)
	_draw_lines()
	mesh.material_override = paint
	for one in both:
		one.layers = IS_ONE
		# Around it in any pose. Without it that would be worked out anew for every one.
		one.custom_aabb = AABB(Vector3(-1.4, -0.9, -1.4), Vector3(2.8, 2.9, 2.8))
		skeleton.add_child(one)
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## The drawn line around everything about characters, to be drawn after something's paint.
static func line() -> ShaderMaterial:
	if not _line:
		_line = ShaderMaterial.new()
		_line.shader = preload("res://game/characters/outline.gdshader")
	return _line


func _draw_lines() -> void:
	if is_plain or not has_lines: paint.next_pass = null
	else: paint.next_pass = _fading_line if gone > 0.0 else line()


## Leaves out this much of it, from 0 to 1. Its shadow stays.
func fade(to: float) -> void:
	if to == gone: return
	gone = to
	if to > 0.0 and not _fading_line:
		_fading_line = ShaderMaterial.new()
		_fading_line.shader = preload("res://game/characters/outline_clear.gdshader")
	var shader := PAINT_FADING if to > 0.0 else PAINT
	if paint.shader != shader:
		paint.shader = shader
		_draw_lines()
	if to > 0.0: for one: ShaderMaterial in [paint, _fading_line]: one.set_shader_parameter(&"left_out", to)
	_cast()


## For pictures in the `Studio`, which has a light of its own.
func set_studio(as_what: int) -> void: paint.set_shader_parameter(&"studio", as_what)


## New bones for another kind of animal, as it stands there.
func become(species: String) -> void:
	var known := CharacterShapes.species(species)
	var parts: int = known.ears.size()
	skeleton.clear_bones()
	var add := func(bone_name: String, parent: int, at: Vector3) -> int:
		var bone := skeleton.add_bone(bone_name)
		skeleton.set_bone_rest(bone, Transform3D(Basis.IDENTITY, at))
		skeleton.set_bone_pose_position(bone, at)
		if parent >= 0: skeleton.set_bone_parent.call_deferred(bone, parent) if parent > bone else skeleton.set_bone_parent(bone, parent)
		return bone
	add.call("hips", -1, Trunk.HIPS_AT)
	# On its own, not on the chest, so it keeps its shape whatever the body does
	add.call("head", -1, Trunk.HEAD_AT)
	add.call("left arm", -1, Arm.LEFT_SHOULDER)
	add.call("right arm", -1, Arm.RIGHT_SHOULDER)
	add.call("left leg", Bones.HIPS, Trunk.LEG_AT - Trunk.HIPS_AT)
	add.call("right leg", Bones.HIPS, Vector3(-Trunk.LEG_AT.x, Trunk.LEG_AT.y, Trunk.LEG_AT.z) - Trunk.HIPS_AT)
	add.call("chest", Bones.HIPS, Trunk.CHEST_AT - Trunk.HIPS_AT)
	for bone: int in [Bones.LEFT_ARM, Bones.RIGHT_ARM]: skeleton.set_bone_parent(bone, Bones.CHEST)
	var spine: Array = CharacterShapes.info.tail
	for i in Tail.PARTS:
		add.call("tail %d" % i, Bones.TAIL + i - 1 if i else Bones.HIPS, vector(spine[i]) - (vector(spine[i - 1]) if i else Trunk.HIPS_AT))
	add.call("bell", Bones.CHEST, Bell.AT - Trunk.CHEST_AT)
	add.call("left upper", Bones.LEFT_ARM, Vector3.ZERO)
	add.call("left paw", Bones.LEFT_ARM, Vector3.ZERO)
	add.call("right upper", Bones.RIGHT_ARM, Vector3.ZERO)
	add.call("right paw", Bones.RIGHT_ARM, Vector3.ZERO)
	add.call("left lower", Bones.LEFT_ARM, Vector3.ZERO)
	add.call("right lower", Bones.RIGHT_ARM, Vector3.ZERO)
	add.call("left foot", Bones.LEFT_LEG, Vector3.ZERO)
	add.call("right foot", Bones.RIGHT_LEG, Vector3.ZERO)
	for side: float in [1.0, -1.0]:
		var before := Vector3.ZERO
		for i in parts:
			var at := vector(known.ears[i].at)
			at.x *= side
			var bone := skeleton.get_bone_count()
			add.call("ear %d" % bone, bone - 1 if i else Bones.HEAD, at - before)
			before = at
	# What the joints of the shapes are, with where they were when those were made. Some are the same ones, but the shape on
	# them was made around 0, 0, 0.
	skin = Skin.new()
	var bind := func(bone: int, at: Vector3) -> void: skin.add_bind(bone, Transform3D(Basis.IDENTITY, -at))
	bind.call(Bones.HIPS, Trunk.HIPS_AT)
	bind.call(Bones.HEAD, Trunk.HEAD_AT)
	bind.call(Bones.LEFT_ARM, Arm.AT)
	bind.call(Bones.RIGHT_ARM, Vector3(-Arm.AT.x, Arm.AT.y, Arm.AT.z))
	bind.call(Bones.LEFT_LEG, Trunk.LEG_AT)
	bind.call(Bones.RIGHT_LEG, Vector3(-Trunk.LEG_AT.x, Trunk.LEG_AT.y, Trunk.LEG_AT.z))
	bind.call(Bones.CHEST, Trunk.CHEST_AT)
	for i in Tail.PARTS: bind.call(Bones.TAIL + i, vector(spine[i]))
	bind.call(Bones.HEAD, Vector3.ZERO)
	bind.call(Bones.CHEST, Trunk.CHEST_AT)
	bind.call(Bones.BELL, Vector3.ZERO)
	for arm: Array in [[Bones.LEFT_ARM, Bones.STRETCH], [Bones.RIGHT_ARM, Bones.STRETCH + 2]]:
		bind.call(arm[0], Vector3.ZERO)
		bind.call(arm[1], Vector3.ZERO)
		bind.call(arm[1] + 1, Vector3.ZERO)
	bind.call(Bones.LOWER_ARM, Vector3.ZERO)
	bind.call(Bones.LOWER_ARM + 1, Vector3.ZERO)
	bind.call(Bones.LEFT_FOOT, Trunk.LEG_AT)
	bind.call(Bones.RIGHT_FOOT, Vector3(-Trunk.LEG_AT.x, Trunk.LEG_AT.y, Trunk.LEG_AT.z))
	for side in 2:
		for i in parts:
			var at := vector(known.ears[i].at)
			bind.call(Bones.EARS + side * parts + i, Vector3(at.x if side == 0 else -at.x, at.y, at.z))
	for one in both:
		one.skin = skin
		one.skeleton = one.get_path_to(skeleton) if skeleton.is_inside_tree() else NodePath("..")


## Puts on what `look` has, dyed in `colors`. Its first shape is there at once.
func wear(look_: Dictionary, colors: Dictionary[String, Color]) -> void:
	look = look_
	_make_room()
	_dye(colors)
	_want_shapes()
	_show_shape(_key == "")


## Has clothes let its tail out, and a hat its ears.
func _make_room() -> void:
	skeleton.set_bone_pose_position(Bones.TAIL, skeleton.get_bone_rest(Bones.TAIL).origin + Vector3.FORWARD * float(CharacterShapes.info.tailOut[look.clothes]))
	var room := CharacterShapes.ear_room(look)
	var parts: int = CharacterShapes.species(look.species).ears.size()
	for ear: int in [Bones.EARS, Bones.EARS + parts]:
		skeleton.set_bone_pose_position(ear, skeleton.get_bone_rest(ear).origin + Vector3.DOWN * float(room.down))
		skeleton.set_bone_pose_scale(ear, Vector3.ONE * float(room.size))


## Colors and prints for all of it.
func _dye(colors: Dictionary[String, Color]) -> void:
	var known := CharacterShapes.species(look.species)
	var soft := Looks.color_of(Looks.NOSE_COLORS, look.beans)
	var patched: bool = look.pattern == "patches"
	var one_ear: bool = patched and look.species not in Paints.OWN_EARS
	var kinds: Array[String] = ["plain", "ringed", "bare", "dappled", "woolly"]
	var kind: String = known.tail.kind
	if look.species == "deer" and look.pattern != "tabby": kind = "dappled"
	elif look.species == "sheep": kind = "woolly"
	var tip: Variant = known.tail.light
	var edge: Array = CharacterShapes.info.hats["none" if known.aside else look.hat].edge
	for part: Array in [
		[&"coat", colors.coat], [&"fair", colors.belly], [&"paws", colors.paws], [&"beans", soft],
		[&"inner_ear", Paints.inside_ear(soft, colors.coat if look.species == "fox" else colors.ears)],
		[&"bands", colors.bands], [&"marks", colors.marks], [&"spots", colors.spots],
		[&"left_ear", colors.spots if one_ear else colors.ears], [&"right_ear", colors.ears],
		[&"cloth_color", Paints.cloth(look.neckColor)], [&"cloth_mark", Paints.cloth(look.neckMark)],
		[&"hat_dye", Paints.cloth(look.hatColor)], [&"hat_mark", Paints.cloth(look.hatMark)],
		[&"glasses_dye", Paints.cloth(look.glassesColor)],
		[&"face_dye", Paints.cloth(look.get("faceColor", Looks.LATER.faceColor))],
		[&"clothes_dye", Paints.cloth(look.clothesColor)], [&"clothes_mark", Paints.cloth(look.clothesMark)],
		[&"back_dye", Paints.cloth(look.backColor)], [&"back_mark", Paints.cloth(look.backMark)],
	]: paint.set_shader_parameter(part[0], Paints.linear(part[1]))
	paint.set_shader_parameter(&"kind", kinds.find(kind))
	paint.set_shader_parameter(&"spotted", patched)
	paint.set_shader_parameter(&"hat_line", Vector2(edge[0], edge[1]))
	paint.set_shader_parameter(&"tail_end", Vector4(tip.middle[0], tip.middle[1], tip.middle[2], tip.size) if tip else NOWHERE)
	var tubes: Array = TUBES.get(look.neck, TUBES.bandana)
	paint.set_shader_parameter(&"neck_top", tubes[0])
	paint.set_shader_parameter(&"neck_bottom", tubes[-1])
	paint.set_shader_parameter(&"cloth_print", Paints.PRINTS.find(look.neckPattern))
	paint.set_shader_parameter(&"hat_print", Paints.PRINTS.find(look.hatPattern))
	paint.set_shader_parameter(&"clothes_print", Paints.PRINTS.find(look.clothesPattern))
	paint.set_shader_parameter(&"back_print", Paints.PRINTS.find(look.backPattern))
	var out: Array = CharacterShapes.info.backOut[look.clothes]
	var caped: bool = look.back == "cape"
	var around := neck_out()
	# The clasp and the collar of a cape are below what's around the neck. Below a bow, whose band isn't seen, it's only the clasp.
	var chest: float = out[0]
	if caped and look.neck != "none": chest = 0.0 if around >= 0.0 else -chest
	for one in both: one.set_instance_shader_parameter(&"back_out", Vector3(chest, out[2 if caped else 1], around))
	_arms_shown.clear()
	_tail_shown = Vector4.ZERO
	for one in both: one.set_instance_shader_parameter(&"short_tail", _tail_shown)
	if caped: _arms_shown.resize(6)
	else: for one in both: for side: String in ["left", "right"]: one.set_instance_shader_parameter(StringName(side + "_shoulder"), Vector4.ZERO)


## How much further out than on fur the band around its neck goes, for clothes and the collar of a cape to be below it, in metres.
func neck_out() -> float:
	if look.neck == "none": return 0.0
	var known: Dictionary = CharacterShapes.info.neckOut
	var out: float = known[look.clothes][look.neck]
	if look.back != "cape" or (out < 0.0): return out
	return known.cape[look.neck] if look.clothes == "none" or known.cape[look.neck] < 0.0 else maxf(out, known.cape[look.neck])


## Whether it has a lantern or a torch, whose light has to leave it out.
func carry_light(does: bool) -> void: for one in both: one.layers = HAS_LIGHT if does else IS_ONE


## Leaves out what can't be seen from this far away, in metres.
func set_distance(distance: float, crowded: bool) -> void:
	var view := Vector4(pixel, fineness, float(crowded), float(has_lines))
	# Hardly anyone is so much closer from one frame to the next that it matters
	if absf(distance - _seen_from) < SAME_DISTANCE * distance and view == _seen_how and _key == _wanted_key and _caster_key == _wanted_caster: return
	_seen_from = distance
	_seen_how = view
	var away := distance / (CROWDED if crowded else 1.0)
	is_plain = away * smaller() > LINES_END * (LINGERS if is_plain else 1.0)
	# Bigger pixels hide more of a shape, also those that are only drawn that big
	away *= maxf(1.0, pixel / minf(1.0, fineness) / usual_pixel)
	var next := _level_at(away)
	if next < level: next = mini(level, _level_at(away / LINGERS))
	var far := distance > (FAR_CROWDED if crowded else FAR) * (LINGERS if is_far else 1.0)
	if next != level or far != is_far:
		level = next
		is_far = far
		_want_shapes()
		_cast()
	_draw_lines()
	if _key != _wanted_key or _caster_key != _wanted_caster: _show_shape(false, away)


## How many times smaller everyone looks on this screen than on a usual one, or 1 if they're larger, in its own pixels.
static func smaller() -> float: return maxf(1.0, pixel / usual_pixel)


## Whether it looks like it should by now, or still like before, as its shape is made when there's time.
func has_its_shape() -> bool:
	_show_shape(false)
	return _key == _wanted_key


static func _level_at(away: float) -> int:
	for i in range(LEVELS_FROM.size() - 1, 0, -1): if away >= LEVELS_FROM[i]: return i
	return 0


func _want_shapes() -> void:
	var file := LEVELS_FILE[level]
	_wanted_key = CharacterShapes.key_of(look, file)
	_wanted_caster = "" if is_far else CharacterShapes.key_of(look, SHADOWS_FILE)


## Until there's time to make the right one, it keeps the shape it has.
func _show_shape(now: bool, away := 0.0) -> void:
	_key = _change_shape(mesh, _key, _wanted_key, now, away)
	_caster_key = _change_shape(caster, _caster_key, _wanted_caster, now, away)
	_cast()


## Its own shape is good enough until there's one for its shadow.
func _cast() -> void:
	var casts := not is_far and not _caster_key
	# Once all of it is left out, only its shadow is still drawn
	mesh.visible = casts or gone < 1.0
	if not casts: mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else: mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if gone < 1.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Returns the key of the shape it has from now on.
static func _change_shape(node: MeshInstance3D, key: String, wanted: String, now: bool, away: float) -> String:
	if key == wanted: return key
	var shape: ArrayMesh = null
	if wanted:
		shape = CharacterShapes.take(wanted, now, away)
		if not shape: return key
	if key: CharacterShapes.release(key)
	node.mesh = shape
	return wanted


## What's on the back is moved out by what's below it: which way that is depends on how the chest is turned. A cape falls onto someone
## who lies there, and is held close to the body by a swim ring.
## `turn` is how the chest is turned, `rest` how much it lies there and `ring` how much of a swim ring it wears.
func turn_back(turn: Quaternion, rest: float, ring: float) -> void:
	if turn.w < 0.0: turn = -turn
	var lies := rest * (1.0 - smoothstep(CAPE_FALLS.x, CAPE_FALLS.y, (turn * Vector3.UP).y))
	lies = lerpf(lies, 1.0, ring)
	var now := Vector4(turn.x, turn.y, turn.z, lies)
	if (now - _back_turned).length_squared() < BACK_UNSEEN * BACK_UNSEEN: return
	_back_turned = now
	for one in both: one.set_instance_shader_parameter(&"back_turned", now)


## Tells a cape where the arms are that it hangs behind, and a short tail.
func show_to_cape() -> void:
	if not _arms_shown: return
	_show_arms()
	if look.species in SHORT_TAILS: _show_tail()


func _show_arms() -> void:
	var is_new := false
	for i in _arms_shown.size():
		var is_left := i < 3
		var at := Vector3.ZERO
		if i % 3 == 0: at = skeleton.get_bone_global_pose(Bones.LEFT_ARM if is_left else Bones.RIGHT_ARM).origin
		elif i % 3 == 1: at = skeleton.get_bone_global_pose(Bones.LOWER_ARM if is_left else Bones.LOWER_ARM + 1) * Vector3(0.0, Arm.WRIST * ELBOW_ON_LOWER, 0.0)
		else: at = skeleton.get_bone_global_pose(Bones.STRETCH + 1 if is_left else Bones.STRETCH + 3) * Vector3(0.0, -Arm.LENGTH, 0.0)
		if at.distance_squared_to(_arms_shown[i]) < UNSEEN * UNSEEN: continue
		_arms_shown[i] = at
		is_new = true
	if not is_new: return
	var thick: float = BEHIND_ARM + CharacterShapes.info.besideArm[look.clothes].sleeve
	for one in both:
		one.set_instance_shader_parameter(&"left_shoulder", Vector4(_arms_shown[0].x, _arms_shown[0].y, _arms_shown[0].z, thick))
		one.set_instance_shader_parameter(&"left_elbow", _arms_shown[1])
		one.set_instance_shader_parameter(&"left_paw", _arms_shown[2])
		one.set_instance_shader_parameter(&"right_shoulder", Vector4(_arms_shown[3].x, _arms_shown[3].y, _arms_shown[3].z, thick))
		one.set_instance_shader_parameter(&"right_elbow", _arms_shown[4])
		one.set_instance_shader_parameter(&"right_paw", _arms_shown[5])


func _show_tail() -> void:
	var tail := SHORT_TAILS[look.species]
	var at := skeleton.get_bone_global_pose(Bones.TAIL) * Vector3(tail.x, tail.y, tail.z)
	var now := Vector4(at.x, at.y, at.z, tail.w)
	if now.distance_squared_to(_tail_shown) < UNSEEN * UNSEEN: return
	_tail_shown = now
	for one in both: one.set_instance_shader_parameter(&"short_tail", now)


## Lines are thinner in folds, and those between the legs are open once those move: by `most` from 0 to 1. They're closed again after a while.
func open_folds(most: float, seconds: float) -> void:
	legs_moved = maxf(most, legs_moved - seconds / FOLDS_CLOSE)
	var shown := snappedf(legs_moved, LINE_STEP)
	if shown == _legs_moved_shown: return
	_legs_moved_shown = shown
	mesh.set_instance_shader_parameter(&"legs_moved", shown)


## It's gone, and nobody needs its shapes for it anymore.
func let_go() -> void: for key: String in [_key, _caster_key]: if key: CharacterShapes.release(key)


static func vector(from: Array) -> Vector3: return Vector3(from[0], from[1], from[2])
