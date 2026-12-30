class_name Rustling
extends WorldPart
# What moves in trees and bushes by itself: a rustle, a bird that flies up, snow that slides off, and leaves that fall

# How loud snow lands that slides off a tree by itself, next to a snowball, and from how far away it's heard, in metres
const SLIDES_LOUD := 0.5
const SLIDES_HEARD := 17.0

# A bush rustles by itself, for those who look and listen. Birds only fly out of them by day, as they sleep at night.
func stir(bush: Stirs.Stir, shake: Stirs.Shake) -> void:
	noises.stir(bush.middle, shake)
	if bush.middle.distance_to(player.eyes()) < Particles.FALLING: heaven.flying.shake_off(bush, shake, heaven.weather_now.snow_cover)
	if shake == bush.shakes[0]: causes.stir(bush, shake.from, null)
	if shake != bush.shakes[-1] or not bush.has_bird or world.camp_now.dark > Flock.BEDTIME.x: return
	var bird := scene.creatures.flush(bush, shake.from)
	if bird: causes.stir(bush, shake.from, bird)

# Some of the snow slides off a pine, and falls into the snow below
func let_snow_go(tree: Prop, at: Vector3) -> void:
	if at.distance_to(player.eyes()) < Particles.FALLING: heaven.flying.shake_tree(tree, at, heaven.weather_now.snow_cover, true)

func land_snow(at: Vector3, take: int, higher: float) -> void:
	if at.distance_to(player.eyes()) < Particles.FALLING: heaven.flying.land_snow(at)
	Sounds.play_take(&"snow_hits", take, higher, at, SLIDES_HEARD, SLIDES_LOUD)

# Not where the player sees bare trees
func drop_leaf(tree: Prop, at: Vector3, nature: StringName, moment: float) -> void:
	if Season.nature_of(heaven.season) == "winter": return
	var random := Rounds.Chance.new(Rounds.seed_of(["looked at", roundi(at.x * 10), roundi(at.z * 10), floori(moment)]))
	heaven.flying.let_go(tree, at, nature, random, moment - SharedTime.exact, true)
