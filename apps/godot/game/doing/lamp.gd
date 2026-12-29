class_name Lamp
extends Node3D
# Someone's lantern or torch, in the left paw, as the other one is for the fishing rod: Lamp in lamp.ts of Pawfire.
#
#   var lamp := Lamp.new(animal, look)     # for the player and for everyone else
#   world.add_child(lamp)                  # it hangs or stands upright whatever the animal does, so it's not a part of that
#   lamps.add(lamp.light)                  # to the `Lamps` of game/island, which picks the closest ones and those with shadows
#   lamp.on = true                         # gets it out. `hold()` has it out already. `tried` shows it while they pick one.
#   # Every frame, before `animal.update`, and after it, before `lamps.update`:
#   lamp.reach(seconds, has_no_paws)
#   lamp.update(seconds)
#
# `kind` is what to hear, while `is_out`, and `at` is where that comes from. `strength` is how bright it is, from 0 to 1.

# How long it takes to get it out and to put it away, in seconds. It's gone about when the paw is down, see `Animal.LETS_GO`.
const DRAW_OUT := 0.55
const DRAW_AWAY := 0.6
# From where on it shines on the way out. On the way back it goes out first, and only then the paw goes down.
const LIGHTS_UP := 0.75
# Where the paw holds it, seen from the chest, in metres. The arm goes there from wherever it is, and back, and it grows and shrinks in
# the paw: nobody reaches behind their back for it, where an arm this short would only fold up.
const IN_FRONT := Vector3(0.3, 0.09, 0.17)
# How much further out and up it's held while sitting, for a lantern to clear the legs, in metres
const SITTING := Vector3(0.1, 0.07, -0.02)
# The same in water that comes up to it, for every metre that gets deeper than `WADES_FROM`, up to `WADES_MOST`
const WADES_FROM := 0.08
const WADES_MOST := 0.24
const WADES_OUT := 0.4
# How far a torch leans away from the face of whoever holds it, to the side and to the front
const LEAN_SIDE := 0.55
const LEAN_AHEAD := 0.2
# From the paw to the middle of the light, in metres, how big the flames are as a share of a campfire's, and where they begin
const MIDDLE := { &"lantern": -0.168, &"torch": 0.33 }
const FLAME_SIZE := { &"lantern": 0.085, &"torch": 0.21 }
const FLAME_AT := { &"lantern": -0.208, &"torch": 0.255 }
const HALO := { &"lantern": 0.62, &"torch": 0.95 }
# How far the wind of walking blows a flame over, for every m/s, and at most
const BLOWN_BY := 0.13
const BLOWN_MOST := 0.8
const FASTEST := 8.0
# The same for the wind of the weather, and how far that swings a lantern, as a share of how long it hangs
const WEATHER_BLOWS := 0.55
const WEATHER_SWINGS := 0.3
# How many of its colors, from the first on, are the player's
const COLORED := 2
# The glass over the flame behind it, and the halo over all
const GLASS_PRIORITY := 2
const HALO_PRIORITY := 3

static var _glass_mesh: CapsuleMesh
static var _glass_paint: ShaderMaterial
static var _halo_mesh: QuadMesh
static var _halo_paint: ShaderMaterial

# Whether its owner wants to have it out
var on := false
# Shows it to its owner, for as long as they pick one
var tried := false
var kind := &"lantern"
# What `Lamps` wants to know
var light := Lamps.Glow.new()
# Where its light comes from
var at: Vector3:
	get: return light.at
# How bright it is, from 0 to 1. It lights up once it's out.
var strength: float:
	get: return light.glow
# Whether there's nothing of it left to see
var is_idle: bool:
	get: return not on and not tried and _drawn == 0.0
var is_out: bool:
	get: return on and strength > 0.0

var _animal: Animal
var _body := MeshInstance3D.new()
var _glass := MeshInstance3D.new()
var _halo := MeshInstance3D.new()
var _flames := Flames.new()
var _paint: ShaderMaterial
# How far it's out, from 0 for not at all to 1 for all of it
var _drawn := 0.0
# From 0 to 1, how much it sits
var _seated := 0.0
var _before := Vector3.INF
# How fast it moves, in m/s, a moment late
var _wind := Vector3.ZERO
var _swing := Pendulum.new()


func _init(animal: Animal, look: Dictionary) -> void:
	_animal = animal
	_make_shared()
	_paint = HeldShapes.paint(HeldShapes.open("tools").colors_of("lantern"), HeldShapes.USUAL_LINE * HeldShapes.SMALL)
	_body.material_override = _paint
	_glass.mesh = _glass_mesh
	_glass.material_override = _glass_paint
	_glass.position.y = -0.166
	_halo.mesh = _halo_mesh
	_halo.material_override = _halo_paint
	for part: MeshInstance3D in [_body, _glass, _halo, _flames]:
		# Its own light would only see it from inside
		part.layers = Crowd.SUN_ONLY
		if part != _body: part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
	visible = false
	set_look(look)


static func _make_shared() -> void:
	if _glass_mesh: return
	_glass_mesh = CapsuleMesh.new()
	_glass_mesh.radius = 0.05
	_glass_mesh.height = 0.135
	_glass_mesh.radial_segments = 18
	_glass_mesh.rings = 4
	_halo_mesh = QuadMesh.new()
	_glass_paint = ShaderMaterial.new()
	_glass_paint.shader = preload("res://game/doing/lamp_glass.gdshader")
	_glass_paint.render_priority = GLASS_PRIORITY
	_halo_paint = ShaderMaterial.new()
	_halo_paint.shader = preload("res://game/doing/lamp_halo.gdshader")
	_halo_paint.render_priority = HALO_PRIORITY


func set_look(look: Dictionary) -> void:
	kind = StringName(look.light)
	var tools := HeldShapes.open("tools")
	_body.mesh = tools.meshes[kind]
	var colors := tools.colors_of(kind)
	var cloth := Paints.linear(Paints.cloth(look.lightColor))
	for i in COLORED: colors[i] *= cloth
	_paint.set_shader_parameter(&"palette", colors)
	_glass.visible = kind == &"lantern"


# Has it out already
func hold() -> void:
	on = true
	_drawn = 1.0


# Before the animal moves. It's put away while there's no paw left for it.
func reach(seconds: float, has_no_paws := false) -> void:
	var out := (on or tried) and not has_no_paws
	# From the start it's held the way they sit by then
	if _drawn == 0.0: _seated = float(_animal.emote == &"sit")
	_drawn = clampf(_drawn + (seconds / DRAW_OUT if out else -seconds / DRAW_AWAY), 0.0, 1.0)
	_seated += (float(_animal.emote == &"sit") - _seated) * (1.0 - exp(-8.0 * seconds))
	_animal.has_lamp = out or _drawn > LIGHTS_UP
	if not _animal.has_lamp: return
	var deep := clampf(-_animal.global_position.y - WADES_FROM, 0.0, WADES_MOST)
	_animal.lamp = IN_FRONT + SITTING * _seated + Vector3(deep * WADES_OUT, deep, 0.0)


# After the animal has moved
func update(seconds: float) -> void:
	visible = _drawn > 0.1 and _animal.is_visible_in_tree()
	light.glow = Poses.smooth(LIGHTS_UP, 1.0, _drawn)
	if _drawn == 0.0:
		_before = Vector3.INF
		_swing.reset()
		return
	var grip := _animal.paw_spot(true)
	_feel_wind(grip, seconds)
	var yaw := _animal.global_rotation.y
	var ahead := Vector3(sin(yaw), 0.0, cos(yaw))
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	var up := Vector3.UP
	var weather := Wind.at(grip) * _animal.in_wind
	var wind := Vector3(weather.x, 0.0, weather.y)
	if kind == &"lantern":
		up = grip - _swing.update(grip, -MIDDLE.lantern, seconds)
		up = up.normalized() - wind * WEATHER_SWINGS * (0.8 + 0.3 * sin(SharedTime.short() * 4.7 + grip.x))
	else: up += side * LEAN_SIDE + ahead * LEAN_AHEAD
	up = up.normalized()
	ahead = (ahead - up * ahead.dot(up)).normalized()
	var size := Poses.smooth(0.05, 0.6, _drawn)
	light.at = grip + up * MIDDLE[kind]
	if not visible: return
	global_transform = Transform3D(Basis(up.cross(ahead), up, ahead) * maxf(0.001, size), grip)

	var glow := light.glow
	_flames.visible = glow > 0.0
	_halo.visible = glow > 0.0
	if glow == 0.0: return
	# It flares up as it's lit. Flames go up, whichever way it's held, and only a lantern keeps the wind off them.
	var flame: float = FLAME_SIZE[kind] * glow * (1.0 + sin(glow * PI) * 0.6)
	var blown := (wind * WEATHER_BLOWS - _wind * BLOWN_BY).limit_length(BLOWN_MOST) if kind == &"torch" else Vector3.ZERO
	var upright := Basis(Quaternion(Vector3.UP, (blown + Vector3.UP).normalized())) * flame * size
	_flames.global_transform = Transform3D(upright, global_transform * Vector3(0.0, FLAME_AT[kind], 0.0))
	_halo.position.y = MIDDLE[kind]
	_halo.scale = Vector3.ONE * HALO[kind] * glow * (1.0 + sin(_animal.moment() * 9.0) * 0.03)


func _feel_wind(grip: Vector3, seconds: float) -> void:
	if not _before.is_finite(): _wind = Vector3.ZERO
	elif seconds > 0.0: _wind = _wind.lerp(((grip - _before) / seconds).limit_length(FASTEST), 1.0 - exp(-9.0 * seconds))
	_before = grip
