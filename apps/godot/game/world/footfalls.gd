class_name Footfalls
extends WorldPart
# What everyone's feet do to what's below them: the sounds, the splashes, and the leaves around a paw

# From how far away a paw moves fallen leaves, in metres
const AROUND_PAW := 0.4
# How much of a puddle flies up from a jump
const PUDDLE_JUMP := 0.3

# What is below someone's feet, for steps, prints and sounds
func ground_below(at: Vector3) -> StringName:
	return Footing.felt_below(Here.land, at, heaven.weather_now.snow_cover, scene.nature.puddles, heaven.weather_now.snow_blown)

static func _is_in_water(at: Vector3) -> bool:
	# Not on the wet sand right at the edge
	return (at.y < -Footing.AWASH and Here.land.terrain_height(at.x, at.z) < 0) or Here.land.in_spring(at.x, at.y, at.z) > 0

# What the snow lies on that someone feels there, or nothing without any
static func _beneath(at: Vector3, ground: StringName) -> StringName: return Footing.felt_below(Here.land, at, 0.0, null) if ground == &"snow" else &""

func step(id: Variant, pose: Pose, at: Vector3) -> void:
	var ground := ground_below(at)
	var one: Avatar = everyone.get(id)
	if ground == &"puddle": scene.nature.splashes.puddle(at, minf(0.35, pose.speed / 18))
	# None gets further than those in the water
	if at.distance_to(Sounds.the().ears.position) > Noises.USUAL: return
	var is_me: bool = id == session.you
	noises.step(at, pose.speed, ground, _is_in_water(at), is_me, one != null and one.is_afloat(), Noises.sneaks(is_me) if pose.low else 1.0, _beneath(at, ground))
	_litter(at, ground, pose.speed, is_me, Noises.sneaks(is_me) if pose.low else 1.0)

# The fallen leaves around a paw, unless they are in a puddle or beneath snow
func _litter(at: Vector3, ground: StringName, speed: float, is_me: bool, extra := 1.0) -> void:
	if ground == &"grass" or ground == &"dirt": noises.litter(at, speed, scene.nature.growing.leaves_near(at, AROUND_PAW), heaven.feet.dry, is_me, extra)

# A foot of someone who dances or hops on the spot, or both. What it's on is as high as they are.
func stamp(id: String, foot: Vector3, both: bool, at: Vector3) -> void:
	foot = Footing.paw_on(Here.land, foot, at)
	var ground := ground_below(foot)
	noises.stamp(foot, both, ground, _is_in_water(foot), id == session.you, _beneath(foot, ground))

func jump(id: Variant, pose: Pose, from: Vector3) -> void:
	noises.jump(from, _is_in_water(from), id == session.you)
	if scene.nature.puddles.is_in(pose.x, pose.z): scene.nature.splashes.puddle(pose.place(), PUDDLE_JUMP)

func come_down(id: Variant, pose: Pose, strength: float) -> void:
	var ground := ground_below(pose.place())
	noises.land(pose.place(), pose.speed, strength, ground, _is_in_water(pose.place()), id == session.you, _beneath(pose.place(), ground))
	_litter(pose.place(), ground, pose.speed, id == session.you)
	if ground == &"puddle": scene.nature.splashes.puddle(pose.place(), 0.7 + 0.3 * minf(1.0, strength))
