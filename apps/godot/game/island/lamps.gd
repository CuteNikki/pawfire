class_name Lamps
extends Node3D
# The light of fires and lamps: fire-light.ts and lamp.ts of Pawfire. All others know of it only through the global uniforms that
# game/light.gdshaderinc reads. The closest fire and the closest lamp have shadows, up to twelve others are in a picture.
#
#   var lamps := Lamps.new()
#   add_child(lamps)
#   lamps.set_shadows("simple")            # as in the settings: fires and lamps only have some with "simple" and "fine"
#   lamps.count = 6                        # how many lamps give light at once, up to 12
#   var lamp := Lamps.Glow.new()           # anything that shines: a lantern in a paw, a pumpkin
#   lamp.at = Vector3(1, 2, 3)             # and so on, whenever it moves
#   lamp.glow = 1.0                        # how bright it is, from 0 to 1
#   lamps.add(lamp)                        # and `remove(lamp)`
#   # Before every picture, once all of them are where they belong:
#   lamps.update(seconds, eyes)

# The light of a fire, linear, times how bright it is: on average, and how far it flickers up and down from there
const FIRE_COLOR := "#ff9a4a"
const FIRE_BRIGHT := 16.0
const FIRE_FLICKERS := 1.6
# How far it wanders as the flames do, in metres, which its shadows show best
const WANDERS := 0.025
# How much further it wanders in the wind, for how hard it blows, and how far that takes the light along, in metres
const RESTLESS := 0.5
const BLOWN := 0.08
# How much more it flickers there. Only a little: this lights up everything around, and quick flickering is bad for some people.
const GUTTERS := 0.15
const MOST_BLOW := 1.5
# How far its light gets, in metres, and how quickly it fades on the way
const FIRE_REACH := 12.0
const FIRE_FADES := 1.25
# From this far away, in metres, its shadows fade, until they are gone and don't have to be drawn
const SHADOWS_FROM := 22.0
const SHADOWS_TO := 28.0
# Nobody would see them in the sun, which is far brighter: they come and go between these two of how dark it is, from 0 to 1
const DUSK := Vector2(0.15, 0.5)
# How long it takes to go out in one fire and to light up in another one, in seconds
const MOVES := 0.5
# The same for lamps
const LAMP_COLOR := "#ffa552"
const LAMP_BRIGHT := 2.4
const LAMP_FLICKERS := 0.12
const LAMP_REACH := 7.5
const LAMP_FADES := 0.5
const SWITCHES := 0.25
# Another lamp gets the shadows once it's this much closer, in metres
const CLOSER := 1.5
const MOST := 12
# How many pixels each has in the picture for the shaders
const PIXELS_EACH := 3
# The layer of what's drawn only once, with their light on it, but without shadows from them: its shader has `#define ONE_ROUND`,
# see game/light.gdshaderinc. Nothing that's lit and seen through can do without: Godot would draw all of them once for every light,
# one kind after the other, and where they are in front of each other, that adds up to far too much.
const ONE_ROUND := 1 << 4
# The layer of what the lamp with shadows shines through, so close to it that it would only make everything dark: the table that it
# stands on, see `_leave_out`, and the swim ring of whoever holds one
const SHINES_THROUGH := 1 << 5
# The layer of what only these two have shadows of, and the sun has not
const CASTS := 1 << 6
# The layers of what's close enough to the fire with shadows for its light and in its shadow, and the same for the lamp. `Near` has things
# in there in addition to their own layers.
const BY_FIRE := 1 << 7
const FIRE_CASTS := 1 << 8
const BY_LAMP := 1 << 9
const LAMP_CASTS := 1 << 10
const NEAR := BY_FIRE | FIRE_CASTS | BY_LAMP | LAMP_CASTS
# The layers that these two have light on once it's close
const LIGHTS := ~(Figure.IS_ONE | Figure.HAS_LIGHT | ONE_ROUND | NEAR)
# From so far away, in metres, nobody sees what a lamp shines on
const SEEN := 45.0
# A little further than the light, for its end to be where the shaders have it
const MARGIN := 1.05
# Past this share of how far they reach, nothing is left of their shadows, and the shaders have their light on in the round of the sun:
# `CAST_FADES` of game/light.gdshaderinc. Only what's closer is drawn again for them, and only that is in their shadows.
const SHADOWS_REACH := 0.55
# How much further than that it's looked for, in metres, and after how many frames all of it is told again, for whatever changed its layers
const AROUND := 0.5
const AGAIN := 10
# How many pixels wide each of the six sides of a shadow is with these settings. Godot doesn't soften this kind, so only more of
# them make edges smoother.
const PIXELS := { &"simple": 1024, &"fine": 2048 }
# Vulkan needs more of it for the same, and softens these as well
const MOST_ROOM := 4096


# Something that shines. Those with `reach` and `fades` of their own can be brighter or smaller than a lamp.
class Glow:
	extends RefCounted
	var at := Vector3.ZERO
	# From 0 to 1
	var glow := 0.0
	# Linear, times how bright it is
	var color := Color(LAMP_COLOR).srgb_to_linear() * LAMP_BRIGHT
	var reach := LAMP_REACH
	var fades := LAMP_FADES
	# Which way the table is turned that it stands on, as its cosine and sine, and whatever has that table's shadow. The shaders work out the one
	# from its own lamp.
	var table := Vector2.ZERO
	var cast: MeshInstance3D


# What's close to one of the two lights with shadows. Godot goes by how far a light reaches, and would draw everything up to there once more,
# and all of its shadows six times.
class Near:
	extends RefCounted
	var lit: int
	var casts: int
	# The layers it has light on, and those it has shadows of
	var lights: int
	var casters: int
	# Whether something close may have changed its layers just now
	static var is_due := false
	var _ids := PackedInt64Array()
	var _frames := 0

	func _init(its_lit: int, its_casts: int, its_lights: int, its_casters: int) -> void:
		lit = its_lit
		casts = its_casts
		lights = its_lights
		casters = its_casters

	# A reach of 0 is for a light that's off
	func look(world: World3D, at: Vector3, reach: float) -> void:
		var ids := PackedInt64Array()
		if reach: ids = RenderingServer.instances_cull_aabb(AABB(at, Vector3.ZERO).grow(reach + AROUND), world.scenario)
		_frames = (_frames + 1) % AGAIN if not is_due else 0
		if ids == _ids and _frames: return
		for id in _ids: if not ids.has(id): _tell(id, false)
		for id in ids: if not _frames or not _ids.has(id): _tell(id, true)
		_ids = ids

	func _tell(id: int, is_near: bool) -> void:
		var node := instance_from_id(id) as GeometryInstance3D
		if not node: return
		var layers := node.layers & ~(lit | casts)
		# Without what's only there because it's close to the other one
		var its := layers & ~NEAR
		if is_near: layers |= (lit if its & lights else 0) | (casts if its & casters else 0)
		if node.layers != layers: node.layers = layers


# A light that goes from one lamp to another
class Slot:
	extends RefCounted
	var lamp: Glow
	var strength := 0.0
	var beat := 0.0

	func shine(wanted: Glow, seconds: float) -> void:
		var stays := lamp == wanted and wanted != null
		strength = clampf(strength + (seconds if stays else -seconds) / SWITCHES, 0, 1)
		if strength == 0: lamp = wanted

	func bright(time: float) -> float:
		if not lamp: return 0
		return lamp.glow * strength * (1 + (sin(time * 10.3 + beat) + sin(time * 6.9 + beat)) * LAMP_FLICKERS / LAMP_BRIGHT)


# How many lamps give light at once
var count := MOST:
	set(value):
		count = clampi(value, 1, MOST)
		for i in range(count, MOST): slots[i] = _slot(i)
# Those that are always asked, and the fires, of which the closest one that burns is the brightest thing there is
var all: Array[Glow] = []
var fires: Array[Glow] = []
var fire: Glow
var fire_strength := 0.0
var slots: Array[Slot] = []
var has_shadows := true
# How dark it is, from 0 to 1
var dark := 1.0
var fire_light := make_light(true)
var lamp_light := make_light(false)
var _by_fire := Near.new(BY_FIRE, FIRE_CASTS, LIGHTS, ~(Crowd.SUN_ONLY | Crowd.PLANTS))
var _by_lamp := Near.new(BY_LAMP, LAMP_CASTS, LIGHTS, ~(Crowd.SUN_ONLY | Crowd.PLANTS | Figure.HAS_LIGHT | SHINES_THROUGH))
var picture: ImageTexture
var numbers := PackedFloat32Array()
var fire_color := Color(FIRE_COLOR).srgb_to_linear()
var shown_count := -1
var _eyes := Vector3.ZERO
var _left_out: MeshInstance3D


func _init() -> void:
	for i in MOST: slots.append(_slot(i))
	for light in [fire_light, lamp_light]: add_child(light)
	numbers.resize((MOST + 1) * PIXELS_EACH * 4)
	picture = ImageTexture.create_from_image(_image())
	RenderingServer.global_shader_parameter_set("lamps", picture)


# How bright a fire is at a time, for how hard it blows there
static func fire_flickers(time: float, blow: float) -> float:
	return FIRE_BRIGHT + (sin(time * 11) + sin(time * 7.3)) * FIRE_FLICKERS * (1.0 + minf(blow, MOST_BLOW) * GUTTERS)


# For the shadows of the closest fire, or of the closest lamp. It only says where there are some: see game/light.gdshaderinc
static func make_light(is_fire: bool) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = Color.RED if is_fire else Color.GREEN
	light.omni_attenuation = 0
	light.omni_range = (FIRE_REACH if is_fire else LAMP_REACH) * MARGIN
	light.light_specular = 0
	light.shadow_enabled = true
	light.light_cull_mask = BY_FIRE if is_fire else BY_LAMP
	light.shadow_caster_mask = FIRE_CASTS if is_fire else LAMP_CASTS
	light.shadow_normal_bias = 1.0
	light.shadow_bias = 0.05
	light.visible = false
	return light


# For the shadows of both. Each gets all of a quarter of the room there is. With Vulkan, one has two halves, each in a place of its own next to
# the other, so a quarter for each has to be split up. Both take the first one then, with all four places.
static func make_room(screen: Viewport, pixels: int) -> void:
	if ScreenColors.are_needed():
		screen.positional_shadow_atlas_size = mini(pixels * 4, MOST_ROOM)
		screen.set_positional_shadow_atlas_quadrant_subdiv(0, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4)
		for quarter in [1, 2, 3]: screen.set_positional_shadow_atlas_quadrant_subdiv(quarter, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_DISABLED)
		return
	screen.positional_shadow_atlas_size = pixels * 2
	for quarter in 2: screen.set_positional_shadow_atlas_quadrant_subdiv(quarter, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1)
	for quarter in [2, 3]: screen.set_positional_shadow_atlas_quadrant_subdiv(quarter, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_DISABLED)


func add(lamp: Glow) -> void: all.append(lamp)
func remove(lamp: Glow) -> void: all.erase(lamp)


func set_shadows(kind: String) -> void:
	var had_shadows := has_shadows
	has_shadows = PIXELS.has(StringName(kind))
	# At once, or the next picture would have shadows of lamps but none of the sun, which takes shaders of its own
	if has_shadows != had_shadows: update(0, _eyes)
	# Everything that's in their shadows is drawn once more for each of them, on phones far too much: plants take a third of that, and hardly show any
	var plants_once := kind != "fine"
	RenderingServer.global_shader_parameter_set("plants_once", plants_once)
	for one: Near in [_by_fire, _by_lamp]: one.lights = LIGHTS & ~Crowd.PLANTS if plants_once else LIGHTS
	Near.is_due = true
	if has_shadows and is_inside_tree(): make_room(get_viewport(), PIXELS[StringName(kind)])


func update(seconds: float, eyes: Vector3) -> void:
	_eyes = eyes
	var time := SharedTime.exact
	var in_picture := 0
	# The fire
	var wanted: Glow = null
	var least := INF
	for one in fires:
		var away := one.at.distance_squared_to(eyes)
		if one.glow > 0 and away < least:
			least = away
			wanted = one
	fire_strength = clampf(fire_strength + (seconds if wanted == fire else -seconds) / MOVES, 0, 1)
	if fire_strength == 0: fire = wanted
	var fire_bright := 0.0
	# Nothing of the wind is in it for those who want less motion
	var blow := Wind.at(fire.at) if fire and not WeatherNow.less_motion else Vector2.ZERO
	var restless := 1.0 + minf(blow.length(), MOST_BLOW) * RESTLESS
	if fire: fire_bright = fire_flickers(time, blow.length()) * fire_strength * fire.glow
	var at := fire.at + Vector3(sin(time * 8.1), sin(time * 6.7), sin(time * 9.7)) * WANDERS * restless + Vector3(blow.x, 0.0, blow.y) * BLOWN if fire else Vector3.ZERO
	var shown := smoothstep(DUSK.x, DUSK.y, dark) if has_shadows else 0.0
	var shadows := shown * (1 - smoothstep(SHADOWS_FROM, SHADOWS_TO, eyes.distance_to(at)))
	fire_light.visible = fire_bright > 0 and shadows > 0
	if fire_light.visible:
		fire_light.position = at
		fire_light.shadow_opacity = shadows
		_tell("fire", at, FIRE_REACH, fire_color * fire_bright, FIRE_FADES)
	else:
		RenderingServer.global_shader_parameter_set("fire_light", Vector4.ZERO)
		if fire_bright > 0: in_picture = _put(in_picture, at, FIRE_REACH, fire_color * fire_bright, FIRE_FADES)
	# Lamps, and the other fires, which only shine like one
	var shining: Array[Glow] = []
	var far := {}
	for list: Array[Glow] in [all, fires]:
		for one in list:
			if one.glow <= 0 or one == fire: continue
			var away := one.at.distance_to(eyes)
			if away - one.reach > SEEN: continue
			far[one] = away
			shining.append(one)
	shining.sort_custom(func(a: Glow, b: Glow) -> bool: return far[a] < far[b])
	if shining.size() > count: shining.resize(count)
	var first := slots[0]
	var closest: Glow = shining[0] if shining else null
	var stays: bool = first.lamp and closest and far.has(first.lamp) and far[first.lamp] < far[closest] + CLOSER
	var shadowed := first.lamp if stays else closest
	shining.erase(shadowed)
	first.shine(shadowed, seconds)
	var taken: Array[Glow] = []
	for i in range(1, count):
		if slots[i].lamp: taken.append(slots[i].lamp)
	var waiting := shining.filter(func(one: Glow) -> bool: return not taken.has(one))
	for i in range(1, count):
		var slot := slots[i]
		slot.shine((slot.lamp if shining.has(slot.lamp) else null) if slot.lamp else (waiting.pop_front() if waiting else null), seconds)
	lamp_light.visible = false
	for i in count:
		var slot := slots[i]
		var bright := slot.bright(time)
		if bright <= 0: continue
		var lamp := slot.lamp
		if i == 0 and shown > 0 and lamp.at.distance_to(eyes) < SHADOWS_FROM:
			lamp_light.visible = true
			lamp_light.position = lamp.at
			lamp_light.shadow_opacity = shown
			lamp_light.omni_range = lamp.reach * MARGIN
			_tell("lamp", lamp.at, lamp.reach, lamp.color * bright, lamp.fades)
			RenderingServer.global_shader_parameter_set("lamp_table", lamp.table)
			# It goes with its island, which its light outlasts by a moment
			_leave_out(lamp.cast if is_instance_valid(lamp.cast) else null)
		else: in_picture = _put(in_picture, lamp.at, lamp.reach, lamp.color * bright, lamp.fades, lamp.table)
	if not lamp_light.visible: RenderingServer.global_shader_parameter_set("lamp_light", Vector4.ZERO)
	if is_inside_tree():
		_by_fire.look(get_world_3d(), fire_light.position, FIRE_REACH * SHADOWS_REACH if fire_light.visible else 0.0)
		_by_lamp.look(get_world_3d(), lamp_light.position, first.lamp.reach * SHADOWS_REACH if lamp_light.visible else 0.0)
		Near.is_due = false
	if in_picture: picture.update(_image())
	if in_picture != shown_count:
		shown_count = in_picture
		RenderingServer.global_shader_parameter_set("lamp_count", in_picture)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("lamp_count", 0)
	shown_count = -1


static func _slot(i: int) -> Slot:
	var slot := Slot.new()
	slot.beat = i * 2.3
	return slot


# The table that the lamp with shadows stands on, or null for none, has no shadow from it but that of the shaders
func _leave_out(cast: MeshInstance3D) -> void:
	if not is_instance_valid(_left_out): _left_out = null
	if cast == _left_out: return
	if _left_out: _left_out.layers = 1
	_left_out = cast
	if cast: cast.layers = SHINES_THROUGH
	Near.is_due = true


# For one of the two with shadows
static func _tell(which: String, at: Vector3, reach: float, color: Color, fades: float) -> void:
	RenderingServer.global_shader_parameter_set(which + "_at", Vector4(at.x, at.y, at.z, reach))
	RenderingServer.global_shader_parameter_set(which + "_light", Vector4(color.r / PI, color.g / PI, color.b / PI, fades))


func _put(i: int, at: Vector3, reach: float, color: Color, fades: float, table := Vector2.ZERO) -> int:
	var to := i * PIXELS_EACH * 4
	numbers[to] = at.x
	numbers[to + 1] = at.y
	numbers[to + 2] = at.z
	numbers[to + 3] = reach
	numbers[to + 4] = color.r / PI
	numbers[to + 5] = color.g / PI
	numbers[to + 6] = color.b / PI
	numbers[to + 7] = fades
	numbers[to + 8] = table.x
	numbers[to + 9] = table.y
	return i + 1


func _image() -> Image: return Image.create_from_data((MOST + 1) * PIXELS_EACH, 1, false, Image.FORMAT_RGBAF, numbers.to_byte_array())
