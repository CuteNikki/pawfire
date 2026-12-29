extends "res://tests/checks.gd"
# godot --headless --audio-driver Dummy --path . --script tests/mix.gd: whether every sound is as loud as what it's for. New ones
# have to be in here, and nobody has to notice by ear that one has drifted away from the others.

# In LUFS, right where the player is and with all volumes at their most: the loudest 0.4 seconds of what's heard once, and all of
# what goes on, at its strongest. A voice is about -21 from close by, and nothing that goes on may get near it.
const PLACES := {
	"what the player has to notice": [-24.5, -22.0, [&"message", &"party_message", &"asked", &"friendly", &"special", &"splash", &"gurgle"]],
	"messages that matter less": [-32.0, -25.5, [&"whisper", &"joined", &"left", &"sent", &"won", &"over"]],
	"a quiet warning": [-27.5, -25.5, [&"tired"]],
	"menus": [-32.0, -27.0, [&"click", &"switch_on", &"switch_off", &"open", &"close", &"wrong", &"talk_on", &"talk_off"]],
	"every button the mouse passes": [-40.0, -38.0, [&"tick"]],
	"steps": [-34.5, -33.0, [&"grass", &"dirt", &"sand", &"wet_sand", &"snow", &"tent_floor", &"wood", &"stone"]],
	"fallen leaves beneath a step": [-37.0, -34.5, [&"litter"]],
	"steps in water": [-30.5, -28.0, [&"wade", &"swim"]],
	"steps in puddles, through the rain": [-26.0, -24.0, [&"splat", &"splat_hard"]],
	"jumps": [-37.5, -31.0, [&"jump", &"landing", &"landing_snow", &"landing_tent_floor"]],
	"jumps into water": [-30.0, -25.5, [&"splash_shallow", &"puddle", &"plop", &"struggle", &"shake"]],
	"what paws do": [-37.0, -30.5, [
		&"rustle", &"bell", &"munch", &"crunch", &"chew", &"clothes", &"pat", &"stroke", &"wings", &"floatie", &"floatie_off", &"lantern", &"out",
	]],
	"food that fries, bit by bit": [-42.0, -39.0, [&"sear"]],
	"food that is golden": [-32.0, -29.0, [&"just_right"]],
	"fishing": [-34.0, -28.0, [&"bobber", &"nibble", &"bite", &"whip", &"reel", &"missed"]],
	"something was caught": [-27.0, -26.0, [&"caught"]],
	"fire that begins": [-29.5, -27.0, [&"flare", &"torch", &"sizzle"]],
	"steam from the fire": [-34.5, -29.5, [&"hiss", &"hiss_in_snow"]],
	"snowballs": [-40.0, -29.5, [&"snow_scoop", &"snow_press", &"snow_throw", &"snow_breaks", &"snow_hits", &"snow_comes"]],
	"weather": [-37.0, -28.0, [&"rain", &"rain_in_tent", &"rain_on_tent", &"gale", &"blizzard", &"surf", &"leaves"]],
	"wind at its strongest": [-25.0, -23.0, [&"wind"]],
	"what's always there": [-40.0, -35.5, [&"fire", &"waves", &"river", &"hot_spring", &"crickets", &"bee"]],
	"animals far away": [-36.5, -23.0, [&"grasshopper", &"bird", &"gull", &"owl"]],
	"fireworks, for how far away they are": [-32.0, -24.0, [&"firework", &"firework_big"]],
	"what else there is of fireworks": [-41.0, -31.0, [&"firework_crackle", &"firework_rises"]],
	"lightning": [-19.0, -14.0, [&"strike", &"thunder"]],
}
# Variants of one sound are at most this far apart, in decibels, and those that are different on purpose
const APART := 2.0
const DIFFERENT := { &"sizzle": 6.0, &"hiss": 2.5 }
# No sound may get this high by itself
const PEAK := 0.55
const WINDOW := 0.4
# More of what goes on isn't measured, in seconds, or it would take too long
const LONGEST := 6.0
const VARIANTS := 4
# The same for music, which begins quietly, and how loud it should be
const PIECE := 30.0
const MUSIC := Vector2(-33.0, -29.0)

var _rate := AudioServer.get_mix_rate()

func run() -> void:
	var sounds := Sounds.the()
	var known := {}
	for place: String in PLACES:
		var wanted: Array = PLACES[place]
		for name: StringName in wanted[2]:
			known[name] = true
			var all := PackedFloat64Array()
			var recipe := SoundRecipes.ALL[name]
			var level: float = recipe.level * Sounds.LOUDNESS * (1.0 if recipe.has("loops") else Sounds.MIDDLE)
			var one := sounds.cooked(name)
			for i in mini(VARIANTS, one.variants.size()):
				var frames := _frames(one.variants[i])
				var most := 0.0
				for frame in frames: most = maxf(most, maxf(absf(frame.x), absf(frame.y)))
				is_true(most * level < PEAK, "%s doesn't get too high: %.2f" % [name, most * level])
				all.append(_loudness(frames, recipe.has("loops")) + linear_to_db(level))
			var usual := 0.0
			for loud in all: usual += loud / all.size()
			is_true(usual > wanted[0] and usual < wanted[1], "%s, for %s, is %.1f, and has to be from %.1f to %.1f" % [name, place, usual, wanted[0], wanted[1]])
			var sorted := Array(all)
			is_true(sorted.max() - sorted.min() < DIFFERENT.get(name, APART), "variants of %s are up to %.1f apart" % [name, sorted.max() - sorted.min()])
	# Music stays a little below the rain, all of it and not only how it begins
	for piece: StringName in [Music.HOME, Music.SUNRISE, Music.NIGHTFALL, Music.SNOW]:
		var loud := _loudness(_frames(load("res://made/music/%s.res" % piece), PIECE), true) + linear_to_db(Music.LEVEL)
		is_true(loud > MUSIC.x and loud < MUSIC.y, "%s is %.1f, and has to be from %.1f to %.1f" % [piece, loud, MUSIC.x, MUSIC.y])
	for name in SoundRecipes.ALL: is_true(known.has(name), "%s has a place in the mix" % name)

func _frames(stream: AudioStream, longest := LONGEST) -> PackedVector2Array:
	var playback := stream.instantiate_playback()
	playback.start()
	return playback.mix_audio(1.0, int(minf(stream.get_length(), longest) * _rate))

# ITU-R BS.1770, for 48000 samples a second
func _loudness(frames: PackedVector2Array, goes_on: bool) -> float:
	var x1 := Vector2.ZERO
	var x2 := Vector2.ZERO
	var y1 := Vector2.ZERO
	var y2 := Vector2.ZERO
	var z1 := Vector2.ZERO
	var z2 := Vector2.ZERO
	var sums := PackedFloat64Array([0.0])
	var sum := 0.0
	for x in frames:
		var y := 1.53512485958697 * x - 2.69169618940638 * x1 + 1.19839281085285 * x2 + 1.69065929318241 * y1 - 0.73248077421585 * y2
		var z := y - 2.0 * y1 + y2 + 1.99004745483398 * z1 - 0.99007225036621 * z2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		z2 = z1
		z1 = z
		sum += z.length_squared()
		sums.append(sum)
	if goes_on: return 10.0 * log(sum / frames.size()) / log(10.0) - 0.691
	var window := int(WINDOW * _rate)
	var most := 0.0
	for i in range(0, sums.size(), 200): most = maxf(most, sums[mini(sums.size() - 1, i + window)] - sums[i])
	return 10.0 * log(most / window) / log(10.0) - 0.691
