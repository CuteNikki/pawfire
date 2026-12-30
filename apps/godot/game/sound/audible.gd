class_name Audible
extends RefCounted
# What someone does right now, as far as it can be heard. Whoever moves a character keeps one and changes what it knows about, and
# `Noises.update` hears the difference. Names of phases are those of Pawfire (angler.ts, skewer.ts, thrower.ts).

# Whether nothing about it is different from the last time
var is_same := false
# Whether there's nothing to hear of them right now but their feet, and their torch
var is_quiet := false
# Their feet, how fast they are over the ground in m/s, and the top of their head
var at := Vector3.ZERO
var speed := 0.0
# How many steps they made so far, and whether the last one was with both feet at once
var steps := 0
var hops := false
var head := Vector3.ZERO
# What they do, or nothing
var emote := &""
# How hard they shake themselves, up to 1, and how much of them got wet: 'feet', 'belly' or 'all'
var shaking := 0.0
var soaked := &"all"
# Whether they fly
var flies := false
# Whether they, or their tail, are on fire
var burning := false
var floatie := false
# Whether they swim in it instead of standing on the ground
var afloat := false
# What's in their hand and burns: 'lantern', 'torch' or nothing, and where it is
var light := &""
var light_at := Vector3.ZERO
# Whether it's out for as long as they have no paw left for it, as when they lie down
var is_light_away := false
# How fast the bell on their collar swings, in radians per second, or 0 without one
var bell := 0.0
# How often their paw came down on someone's head, whether that's a 'pat' or a 'stroke', and how often they pulled through the
# water or beat it with their paws
var pats := 0
var pats_how := &"pat"
var strokes := 0
# For how long they've been going under, in seconds, or below 0 if they don't
var sinking := -1.0
# Fishing: 'cast', 'wait', 'bite', 'reel', 'pull', 'carry', 'toss' or nothing, for how long, where the bobber is, how often something
# nibbled, and whether what they caught is something special: a new kind, a rare one or a huge one
var fishing := &""
var fishing_time := 0.0
var bobber := Vector3.ZERO
var nibbles := 0
var is_special := false
# Food on a stick: 'get', 'hold', 'roast', ... or nothing, how it is by now ('golden', 'burning', ...), where it is, how many bits of it
# have fried so far, and how many bites they took, chewed and sticks they dropped
var meal := &""
var stage := &""
var food_at := Vector3.ZERO
var fried := 0
var is_crisp := false
var charred := false
var bites := 0
var chews := 0
var sticks := 0
var stick_is_wet := false
# A snowball: 'scoop', 'throw' or nothing, and for how long
var snow := &""
var snow_time := 0.0

# Only for `Noises`: how many seconds nothing changed, whether the bell's swing gets faster, and how fast it got lately, how long ago
# and at which step it rang, and whether because of that, how long until the next bubbles come up, what plays the water of a bite, how
# high up they were, whether they fell, and how long they've been doing what they do
var _owed := 0.0
var _rises := false
var _rang_for := INF
var _rang_at := 0
var _rang_with_step := false
var _swung := 0.0
var _gurgles := 0.0
var _bite: Node = null
var _was_at := 0.0
var _goes_down := false
var _emotes_for := INF

# Takes everything that a change can be heard of
func copy(from: Audible) -> void:
	is_quiet = from.is_quiet
	steps = from.steps
	emote = from.emote
	shaking = from.shaking
	flies = from.flies
	burning = from.burning
	floatie = from.floatie
	light = from.light
	is_light_away = from.is_light_away
	bell = from.bell
	pats = from.pats
	strokes = from.strokes
	fishing = from.fishing
	fishing_time = from.fishing_time
	nibbles = from.nibbles
	meal = from.meal
	stage = from.stage
	fried = from.fried
	charred = from.charred
	bites = from.bites
	chews = from.chews
	sticks = from.sticks
	snow = from.snow
	snow_time = from.snow_time
