class_name SnowballFight
extends WorldPart
# Snowballs that are thrown, and what they hit: someone, a tree, a fire or the water. How they fly is up to `Snowballs`.

# How big a snowball is for the water, where 1 is a character
const SNOW_PLOP := 0.25
# How close to the ground of a puddle one has to end to fall into it, in metres
const SNOW_ON_GROUND := 0.2
# How far from its trunk, next to what's in the way there, a snowball still hit a tree, in metres
const BY_TRUNK := 0.3

# Those in the air, and where the one in the player's paw would go
func update(seconds: float) -> void:
	world.snowballs.update(seconds, session.you, everyone)
	if me.thrower.is_ready and not world.view.is_posing(): world.snowballs.preview(player.snow.aimed(), world.things())
	else: world.snowballs.preview({})

func throw(id: String, from: Vector3, velocity: Vector3) -> void:
	world.snowballs.add(id, from, velocity, world.things())

# The player's own snowball hit someone, which the others have to hear about
func hit(to: String) -> void:
	session.hit(to)
	splat(session.you, to)

# Someone's snowball hit someone
func splat(id: String, to: String) -> void:
	var way := world.snowballs.end(id)
	var target: Avatar = everyone.get(to)
	if not target: return
	var thrower: Avatar = everyone.get(id, target)
	var animal := target.animal
	animal.pelt(thrower.at())
	if target == me: world.drowsy.stir()
	for one in animal.snow_off.get_connections(): animal.snow_off.disconnect(one.callable)
	animal.snow_off.connect(func() -> void: heaven.flying.burst(animal.head_top(), 0.8), CONNECT_ONE_SHOT)
	noises.snow(animal.head_top(), &"hits")
	heaven.flying.burst(animal.head_top(), 1.0, way)

# One hit something else than a character, or the ground
func land(at: Vector3, on: StringName, way: Vector3) -> void:
	if on == &"water" or Here.land.in_spring(at.x, Here.land.terrain_height(at.x, at.z), at.z) > 0 or (on == &"solid" and at.y < Here.land.terrain_height(at.x, at.z) + SNOW_ON_GROUND and scene.nature.puddles.is_in(at.x, at.z)):
		scene.nature.splashes.plop(at.x, at.z, SNOW_PLOP)
		return
	if scene.things.douse(at) >= 0: noises.hiss(at)
	noises.snow(at, &"breaks")
	heaven.flying.burst(at, 1.0, way)
	var tree := _tree_at(at, on)
	if not tree: return
	heaven.flying.shake_tree(tree, at, heaven.weather_now.snow_cover)
	noises.shake_tree(at)

# The one whose branches or trunk a snowball hit there, or null
func _tree_at(at: Vector3, on: StringName) -> Prop:
	var closest: Prop = null
	var least := INF
	for props: Array[Prop] in [Here.land.near(at.x, at.z), world.things()]:
		for prop in props:
			if not Particles.is_shaky(prop.kind): continue
			var away := Vector2(at.x - prop.x, at.z - prop.z).length()
			if away >= least or on == &"solid" and away > prop.radius + BY_TRUNK: continue
			least = away
			closest = prop
	return closest
