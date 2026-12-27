class_name LightningBolt
extends MeshInstance3D
# A crooked line down to the sea, with a few branches, as thin triangles in a glow that fades to both sides (sky.ts)

const SHADER := "res://game/sky/bolt.gdshader"
# How wide it is, how much further it glows, in metres, and how bright
const WIDE := 0.9
const GLOWS := 7.0
const BRIGHT := 0.2
# Close by, it strikes this far off the beach, in metres. Otherwise it's in the distance, wherever the player goes.
const OFF := 30.0
const STEP := 4.0
const MOST := 300.0
const DISTANT := 330.0
# How tall it is, how thick, and after how many metres it bends
const CLOSE_SHAPE := [190.0, 0.75, 0.8, 2.8]
const DISTANT_SHAPE := [250.0, 1.0, 3.0, 11.0]
const ENDS := -4.0
# How often a branch leaves it, and how many go off from one another
const BRANCHES := 0.13
const DEEP := 2
# How far away lightning may be, from 0 to 1, to strike right off the beach, and to be seen as more than a glow in the clouds
const IS_CLOSE := 0.28
const IS_SEEN := 0.7
# Less than this can't be seen, and nothing in more haze than that
const SMALL := 0.01
const HAZY := 0.9
const PRIORITY := -118

var material := ShaderMaterial.new()
var shape := -1
var corners := PackedVector3Array()
var tones := PackedColorArray()
var random: Callable

func _init() -> void:
	mesh = ArrayMesh.new()
	material.shader = load(SHADER)
	material.render_priority = PRIORITY
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-400, -10, -400), Vector3(800, 400, 800))
	visible = false

# Shows a bolt for as long as it glows. Beyond the horizon, only the clouds light up. `turn` is in which direction from the middle
# of the island it is, `far` how far away from 0 to 1, and `land` the island, or null. Returns which way it is from the camera.
func strike(turn: float, far: float, number: int, glow: float, haze: float, camera: Vector3, land: Object) -> Vector3:
	visible = false
	if glow < SMALL: return Vector3.ZERO
	var is_close := far < IS_CLOSE
	if shape != number:
		shape = number
		make(number, CLOSE_SHAPE if is_close else DISTANT_SHAPE)
		if is_close: position = off_the_beach(turn, land)
	if not is_close: position = Vector3(camera.x + sin(turn) * DISTANT, 0, camera.z + cos(turn) * DISTANT)
	# It's flat, so it faces the player
	rotation.y = atan2(camera.x - position.x, camera.z - position.z)
	material.set_shader_parameter("opacity", minf(1.0, glow * 1.4))
	visible = far < IS_SEEN and haze < HAZY
	return ((position - camera) * Vector3(1, 0, 1)).normalized()

# Where lightning strikes that's close: in the sea, off the beach in that direction
static func off_the_beach(turn: float, land: Object) -> Vector3:
	var away := 0.0
	while true:
		var at := Vector3(sin(turn) * away, 0, cos(turn) * away)
		if land and land.coast_distance(at.x, at.z) >= OFF: return at
		away += STEP
		if away >= MOST: return at
	return Vector3.ZERO

func between(low: float, high: float) -> float: return low + random.call() * (high - low)

func make(seed_of_it: int, kind: Array) -> void:
	random = SkyRandom.new(seed_of_it).next
	corners.clear()
	tones.clear()
	line(Vector3(0, kind[0], WIDE * kind[1]), ENDS, between(-0.15, 0.15), DEEP, kind[2], kind[3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_COLOR] = tones
	(mesh as ArrayMesh).clear_surfaces()
	(mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

# A piece from one spot to the next, each as x, y and how wide it is, between `left` and `right` of the line, with how bright it is
func strip(at: Vector3, next: Vector3, left: float, left_bright: float, right: float, right_bright: float) -> void:
	var spots := [Vector3(at.x + left * at.z, at.y, 0), Vector3(at.x + right * at.z, at.y, 0), Vector3(next.x + left * next.z, next.y, 0), Vector3(next.x + right * next.z, next.y, 0)]
	for i: int in [0, 1, 2, 1, 3, 2]:
		corners.append(spots[i])
		tones.append(Color(1, 1, 1, right_bright if i % 2 else left_bright))

func line(at: Vector3, end: float, leans: float, branches: int, short: float, long: float) -> void:
	while at.y > end:
		var down := between(short, long)
		var next := Vector3(at.x + (between(-1, 1) + leans) * down, at.y - down, at.z * 0.97)
		strip(at, next, -1, 1, 1, 1)
		strip(at, next, -GLOWS, 0, 0, BRIGHT)
		strip(at, next, 0, BRIGHT, GLOWS, 0)
		if branches and random.call() < BRANCHES:
			var lowest := maxf(0.0, next.y - between(2.5, 6) * long)
			var side := -1.0 if random.call() < 0.5 else 1.0
			line(Vector3(next.x, next.y, next.z * 0.5), lowest, side * between(0.35, 0.8), branches - 1, short, long)
		at = next
