class_name Animal
extends Node3D
## A character: what it looks like, how it moves and which face it makes. `set_look` takes a look as the server sends it,
## `update` goes on by some seconds.

## From where on anything looks like running, in m/s, and how fast someone runs.
const WALK_SPEED := 3.6
const RUN_SPEED := 6.4
const RUNNING := (WALK_SPEED + RUN_SPEED) / 2.0
## How long an emote plays, in seconds. The others go on until the player moves.
const EMOTE_SECONDS: Dictionary[StringName, float] = {
	&"wave": 2.2, &"bow": 2.2, &"yes": 1.7, &"no": 1.9, &"shrug": 1.8, &"kiss": 2.2, &"cheer": 2.2, &"laugh": 2.4, &"love": 2.8, &"shy": 2.8,
	&"gasp": 1.9, &"cry": 3.2, &"grumpy": 2.6, &"stretch": 2.8, &"pat": 3.0, &"hug": 4.2,
}

# Bones, in the order of the skeleton
const HIPS := 0
const HEAD := 1
const LEFT_ARM := 2
const RIGHT_ARM := 3
const LEFT_LEG := 4
const RIGHT_LEG := 5
const CHEST := 6
const TAIL := 7
const BELL := 11
const STRETCH := 12
const LOWER_ARM := 16
const LEFT_FOOT := 18
const RIGHT_FOOT := 19
const EARS := 20
## How much of the wind is left under a roof, how quickly it gets there, as a share of the rest per second, and what's close enough.
const LEFT_UNDER_ROOF := 0.1
const FEELS_SHELTER := 4.0
const ALMOST := 0.005

const HIPS_AT := Vector3(0, 0.2, 0)
const CHEST_AT := Vector3(0, 0.33, 0)
const HEAD_AT := Vector3(0, 0.795, 0.01)
const ARM_AT := Vector3(0.112, 0.425, 0)
const LEG_AT := Vector3(0.1, 0.18, 0)
## Whoever sits with their feet up has them further ahead, as with bent knees, or they'd be in the belly and cloth would come through
## the soles: from which angle on, and by how much for each radian further, in metres.
const FEET_UP := -1.36
const FEET_AHEAD := 0.11
const ARM_LENGTH := 0.2
## Where the paw begins.
const WRIST := -0.12
const WRIST_TO_PAW := ARM_LENGTH + WRIST
const BELL_AT := Vector3(0, 0.475, 0.158)
const BELL_MIDDLE := Vector3(0, -0.042, 0.016)
const NECK := HEAD_AT - CHEST_AT
const LEFT_SHOULDER := ARM_AT - CHEST_AT
const RIGHT_SHOULDER := Vector3(-0.112, 0.095, 0)
## Far away from any tail.
# What neckwear is made of, from top to bottom, for prints to go around it: how high, how far around, how thick, and how much wider
# than deep, as in `neckwearField` of Pawfire
const TUBES := {
	collar = [Vector4(0.493, 0.139, 0.018, 1.04)],
	bandana = [Vector4(0.487, 0.158, 0.031, 1.07)],
	scarf = [Vector4(0.501, 0.158, 0.035, 1.07), Vector4(0.457, 0.17, 0.034, 1.08)],
	bow = [Vector4(0.487, 0.132, 0.021, 1.04)],
}
const NOWHERE := Vector4(0, 0, -9, 0)
## How much higher up snow lies on something narrow over the head, and on wool, in metres: that would come through it.
const SNOW_OVER := { headphones = 0.035, earmuffs = 0.025 }
const WOOL_HIGH := 0.06

## Room for the drawn line under whatever touches the ground.
const GAP := 0.012
## How closely someone who swims follows their strokes, as `FOLLOWS`.
const STROKES_FOLLOW := 24.0
## How far a lying cat sinks into the ground, in metres, as something soft and heavy would.
const SINK := 0.02
## The layer of characters. Fires and lamps leave it out of their `light_cull_mask`, as `game/light.gdshaderinc` has their light on
## characters already: Godot would draw them once more for each, and with their own shadows on them.
const IS_ONE := 1 << 3
## The layer of whoever has a lantern or torch. A lamp needs it left out of its `shadow_caster_mask`: so close to it, they would keep
## its light off half of everything around them, and off themselves.
const HAS_LIGHT := 1 << 2
## The longest a step of its bell may be, in seconds.
const BELL_STEP := 1.0 / 60
## How soon it stops swinging, also in water. How far it gets to the sides, ahead and back, in radians, and how much of its speed is left
## when something stops it. How hard a landing kicks it ahead, and someone who gets faster or slower, for each m/s.
const BELL_SLOWS := 5.0
const BELL_SLOWS_WET := 24.0
const BELL_ASIDE := 0.8
const BELL_AHEAD := 0.7
const BELL_BACK := 0.05
const BELL_BOUNCES := 0.35
const BELL_LANDS := 1.1
const BELL_STOPS := 0.1
## How long a blink lasts, in seconds, how long until it blinks again, and so many times until that starts over.
const BLINK := 0.12
const BLINK_EVERY := Vector2(1.5, 5.5)
const BLINK_TIMES := 8
## What it does for a moment is the same on every screen if it began within the same so many seconds.
const MOMENT := 2.0
## Not all of them breathe at the same time: some are up to this far ahead, in seconds.
const AHEAD := 600
## Whoever is in the air for longer than any jump, in seconds, falls, and gets ready to land this high up, in metres.
const FALLS_AFTER := 1.1
const FALLS_LANDS := 2.5
## Nobody gets down further in a frame than this, for each metre of how fast they fall.
const FALLS_FURTHER := 1.5
## How soon it has the speed that it falls at: what's shown of others may be a little uneven.
const DROPS_FOLLOWS := 60.0
const BLINKING: Array[StringName] = [&"open", &"wide", &"left", &"right", &"up"]
const SHORT_FALL := 0.25
## After this many seconds in the air a landing can't get any harder.
const LONG_FALL := 1.9
## As long as a jump on level ground takes, there's nothing hard about it.
const JUMPS_LAST := 0.95
## How long a tail burns, and how long that shows on a face.
const BURN_SECONDS := 3.4
const HURT_SECONDS := 5.0
## How far the bell gives way to the ground when the cat lies on it, in metres.
const TUCK := 0.01
## How long the little jump lasts with which something new is put on, in seconds.
const BOUNCES := 0.4
## From the middle of a paw to where it touches something, and how far an arm stretches.
const PAW := 0.07
## Never longer than that from its shoulder over its elbow to the middle of its paw, in metres, whatever it does: a fourth more than it
## is, which nobody notices. Much longer ones look like hoses. A paw gets so far away from its shoulder with an elbow left to be seen.
const ARM_LONGEST := 0.255
const EASY_CHORD := 0.205
const LENGTH_TRIES := 6
## In how many parts its curve is measured.
const CURVE_PARTS := 6
const SLEEVE_HOLDS := 0.4
const REACH_TRIES := 6
const LONGEST_REACH := ARM_LONGEST / ARM_LENGTH - 1.0
## How far down the paw it holds something, from its middle at 0 to where it ends at 1.
const GRIPPED := 0.7
## These need both arms, whatever is in its paw.
const FREE_ARMS: Array[StringName] = [&"cheer", &"laugh", &"dance", &"shrug", &"stretch", &"openArms"]
## How far apart those who hug are, in metres. Heads are wider than that, so they only step in for it while they lean back.
const HUGS_FROM := 0.37
## When the hearts begin to float up, in seconds, the snoring once it's asleep, and once it has eaten something just right.
const HEARTS_AFTER: Dictionary[StringName, float] = {&"hug": 0.6, &"love": 0.3, &"kiss": 0.8}
const SNORES_AFTER := 2.0
## What `_doze` says of whoever lies there anyway, and what it does while it wakes up. Someone who has slept for so many seconds
## doesn't sink any deeper.
const LIES_THERE := &"lies there"
const WAKING: Array[StringName] = [&"wake", &"wake sit"]
const LONG_ASLEEP := 60.0
## How much shorter an arm gets at most before its elbow folds instead, in metres.
const SLEEVE_GIVES := 0.011
## How far a shoulder goes along.
const SHRUG := 0.05
## A head this high is easy to reach. Lower ones need some bending down.
const EASY_REACH := 0.75
# How far ahead and how high up the shoulder of someone is who leans over for a pat, and how far their paw gets from there, in metres
const PATS_LEANING := 0.2
const PATS_FROM := 0.5
const PATS_REACH := 0.26
## The direction an arm takes on its way up to a spot, for the left one, from ahead or from behind the back, and how much of it.
const WAY_UP := Vector3(0.6, 0.0, 0.8)
const WAY_AROUND := Vector3(1.0, 0.0, 0.0)
const IS_BEHIND := 0.5
const WAY_OUT := 2.0
## How far to its own side of someone's head a cat puts its paw. 0 is right on top.
const PAT_SIDE := 0.9
## How long someone still enjoys a paw on their head once it's gone, in seconds.
const PAT_SECONDS := 0.25
## How long after it should let go of a head it can still go on because of being patted back, in seconds.
const NEARLY_DONE := 0.1
## For how long after it began it still finds out where that head is, in seconds.
const SETTLES := 0.3
## From how far apart on two paws come from different sides, in radians.
const ANOTHER_WAY := 0.3
## How it turns to what has its attention, in radians: how much of the way its chest goes along, and how far at most, also
## while it hands something over, and then its head. Its eyes do the rest, and what's behind it is too far.
const LOOK_CHEST := 0.3
const LOOK_CHEST_MOST := 0.3
const LOOK_HANDS := 0.7
const LOOK_HANDS_MOST := 0.75
const LOOK_HEAD := 1.0
const LOOK_EYES := 0.25
const LOOK_BEHIND := 2.5
const LOOK_UP := 0.4
const LOOK_DOWN := 0.35
const LOOK_LEAN := 0.07
## An arm is up from here on, and all the way there, by how much of it goes up, for `Joints.raised_stretch`.
const ARM_UP := Vector2(-0.62, 0.13)
## For what's high up, its chest leans back for this much of what its head can't do, and at most so far, in radians.
const LOOK_BACK := 0.6
const LOOK_BACK_MOST := 0.28
## How quickly it turns there and back, a second, and what's as good as back.
const TURNS_TO := 11.0
const TURNED_BACK := 1e-6
## Where a paw goes on its own head: on its cheek beside the mouth, below its chin, at its mouth, its eye, and its cheek below the ear. Higher up there's only
## something to hold for those with a hat.
const AT_CHEEK := Vector3(0.85, -0.6, 0.6)
const AT_CHIN := Vector3(0.5, -1.0, 0.75)
const AT_MOUTH := Vector3(0.2, -0.5, 1.0)
const AT_EYE := Vector3(0.62, 0.0, 1.0)
const AT_SIDE := Vector3(1.0, 0.0, 0.2)
## How far the middle of a paw stays away from what it touches, in metres.
const PAW_OUT := 0.045
## How far its shoulder moves out of the way of its head and up to it for a paw there, in metres, and how far the head comes down to the
## paw: over to its side and forward in radians around the neck, which is so far below its middle, and down in metres.
const HEAD_SHRUG := Vector2(0.05, 0.03)
const HEAD_TILTS := 0.2
const HEAD_NODS := 0.22
const NECK_LENGTH := 0.2
const HEAD_SINKS := 0.015
## From this share of the way to its head on, a paw goes around it instead of through it.
const HEAD_AROUND := 0.3
## From how high up on a paw may be in the head, seen from the chest, in metres, and how often it moves out.
const RAISED_FROM := 0.1
const PASS_TRIES := 5
## How long tails and ears of those far away stay as they are, in seconds.
const FAR_SWINGS := 1.0 / 45.0
## For how fast it moves: a spot on its head that goes along with every turn of it, how far the end of a tail and the tips of ears are from
## where they turn, in metres, and how fast hearts, Zs and a mouth that talks seem to go, in m/s.
const FACE_AT := Vector3(0.12, 0.2, 0.2)
const TAIL_REACHES := 0.25
const EARS_REACH := 0.12
const FLOATS_UP := 0.35
## How much alike two ways to hold a head are that look the same on its face, 1 for each axis: half a degree, and one and a half from far away.
const FACES_SAME := 3.0 - 0.00008
const FACES_SAME_FAR := 3.0 - 0.0007
## By how much an arm can turn before it's worked out again how it hangs, in radians: up close, and from far away.
const SAME := 0.003
const SAME_FAR := 0.045
## By how much an arm can change before its curve is worked out again, in metres: up close, and from far away.
const UNSEEN := 0.0003
const UNSEEN_FAR := 0.008
## From where to where legs and feet count as moved, as the cosine of how far they're turned: 0.3 and 0.6 radians for legs, and 0.6 and
## 0.9 for feet, which tip a little on those who just stand there. How long folds take to be closed again, in seconds, and in
## which steps lines get thicker, as nobody sees less.
const LEG_MOVED := Vector2(0.955, 0.825)
const FOOT_MOVED := Vector2(0.825, 0.62)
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
## How far the middle of an arm stays away from the head, in metres, where on it that's looked at, from its shoulder to its wrist, and
## how often it moves out for that.
const ARM_OUT := 0.04
const ARM_SPOTS: Array[float] = [0.35, 0.5, 0.65, 0.8]
const BEND_TRIES := 4
## How much longer an arm is that's folded all the way, as its curve cuts the corner at the elbow.
const ELBOW_LONGER := 0.23
## How much of the way from the straight line to the elbow's corner the middle of an arm gets: it goes around it closely, or it would
## look like a hose.
const ELBOW_SHARE := 0.75
## The least that an arm bends whose paw is put somewhere, how long it is before it bends less than its elbow would, how short it gets,
## in metres and by how much of its length, and where its elbow goes: out, down and back.
const LEAST_BEND := 0.05
const EASY_LENGTH := 0.25
const SHORTEST_REACH := -0.4
const ELBOW_HANGS := Vector3(0.7, -1.0, -0.35)
## How much a palm has to be turned for it to matter, as in `Joints`.
const PALM_TURNS_FROM := 0.004
## How much steeper the lower part of an arm goes down than the upper one, in radians. All beyond that comes from the shoulder: arms are
## short, and one that hangs down from an elbow up there looks broken.
const ELBOW_DROPS := 0.4
const SINK_TRIES := 3
## How wide and deep half a body is at its middle and further down, how far that is below the chest's middle, and how much narrower it
## gets with every metre up from there, in metres.
const BODY_MIDDLE := Vector2(0.185, 0.165)
const BODY_BELLY := Vector2(0.198, 0.176)
# How far it goes out at most, for what isn't to touch it
const BODY_WIDE := 0.22
const BODY_FALLS := 0.1
const BODY_NARROWS := 0.24
## How far the middle of a paw stays away from it, in metres: enough for its line to show if its arm only hangs there, and for all of
## the paw if it's folded, which it is from so many radians on.
const PAW_HANGS := 0.014
const PAW_BESIDE := 0.066
const HANG_TRIES := 4
## How thick a paw, an arm and its shoulder are without cloth, from their middle to their fur, in metres, and how far they sink into a swim ring. Where on
## an arm that counts, from its shoulder at 0 to its wrist at 1, and how often it's lifted out again.
const PAW_THICK := 0.08
const ARM_THICK := 0.07
const SHOULDER_THICK := 0.065
const RING_GIVES := 0.002
const RING_SPOTS: Array[float] = [0.15, 0.3, 0.45, 0.6, 0.75, 0.9]
const RING_TRIES := 3
const RING_CHORD := 0.19
const RING_CHORD_FROM := 0.05
const RING_LACKS := 0.02
const LEAST_UP := 0.3
## Where the most room is below a head, in radians from its side to the front, and how far a paw is in the head to go all the way there.
const BELOW_CHIN := 1.37
const GOES_BELOW := 0.12
# How far from the shoulder a paw goes for that at first, in metres
const FAR_ON_RING := 0.208
const ALMOST_OUT := 0.001
## A paw that the ring lifts by less than this, in metres, doesn't go all the way around the head yet, or it would be there from one moment to the next.
const LIFTED_ENOUGH := 0.012
const CHEST_OVER_RING := CHEST_AT.y - SwimRing.HEIGHT
## Where paws go that hung down in the hole of the ring, and how far up raised legs push it, in metres, from when on and until when they're
## all up, in radians.
const ONTO_RING := Vector3(0.9, 0.0, 0.45)
const RING_RISES := 0.07
## How long it takes to blow it up, and to let the air out, in seconds.
const RING_FILLS := 0.4
const RING_EMPTIES := 0.22
## The most a shoulder makes room for it, in metres.
const SHOULDER_YIELDS := 0.05
const LEGS_PUSH := Vector2(0.5, 1.4)

## What began this close to each other is the same, in seconds.
const SAME_TAKE := 0.05
const FOLDED := 0.5
## How long it takes to change from one way to walk into another, in seconds, and how quickly feet get into step.
const GAIT_CHANGES := 0.55
const GAIT_CHANGES_ON_THE_WAY := 2.5
const STILL_BEFORE := 0.75
const STEPS_CATCH_UP := 18.0
## They're there once this share of that is left.
const CAUGHT_UP := 0.004
## How closely a body follows its pose: usually, while that's smooth by itself, and while it shakes something off. And how quickly it gets from one
## of them to another, and looks around.
const FOLLOWS := 14.0
const GOES_WITH := 30.0
const SHAKES := 90.0
const PACE_CHANGES := 12.0
const LOOKS := 6.0
## How quickly the ring goes up and down with the legs that push it, as a power.
const RING_FOLLOWS := 16.0
## Whoever stops keeps so much of their usual steps until they stand.
const KEEPS_STEPS := 0.6
## On a slope, feet are where the ground is: how quickly they get used to another one, as a share of the rest per second, how steep it is to
## matter and at most, as height for each metre, and how much its soles go along with that.
const CLIMBS := 12.0
const CLIMBS_FROM := 0.03
const CLIMBS_MOST := 0.8
const SOLES_CLIMB := 0.8
## How far the hips come down on one, in metres for each metre it climbs in one, or the foot further down would hang in the air.
const CLIMBS_LOW := 0.08
## How long after a walk legs lie on the ground as well, in seconds.
const LEGS_REST_AFTER := 0.35
## How much lower a head is that's crouched and on all fours, in metres, and how quickly what's above it follows.
const CROUCH_DUCKS := 0.2
## How much those who crouch lean along with a slope, from how far down on, and how much higher their hips are on it, as `CLIMBS_LOW`.
const CROUCH_LEANS := 0.5
const LEANS_FROM := 0.004
## How much of ducking to push off someone who crouches does without.
const CROUCH_PUSHES := 0.85
## How dark it is below someone on all fours, against someone who lies there.
const FOURS_SHADOW := 0.65
const CROUCH_RISES := 0.1
const FOURS_DUCK := 0.25
const DUCKS_FOLLOWS := 10.0
## How long it takes to get paws on the ground or up from there, in seconds, and to jump off it. How long until they walk, how high they step
## for that, in metres, how quickly they feel how high the ground is, and how far above it an arm ends.
const GETS_DOWN := 0.34
const LEAVES_GROUND := 0.12
const PAWS_SET_OFF := 0.22
const PAWS_STEP := 0.03
const PAWS_FEEL := 18.0
const PAW_ON_GROUND := 0.017
## Of what it is in, the bits that are about water, see `_is_in`.
const IS_IN_WATER := 3
const TAKES_HOLD := 0.3
const LETS_GO := 0.42
## From how far an arm swings back its paw takes longer for both, up to how far and how much, as it goes all the way around from behind the back.
const COMES_AROUND := Vector2(0.4, 1.1)
const COMES_LATER := 0.8
## How far it leans into a curve for each m/s and radian a second, and how far ahead it looks into it, in radians.
const BANKS := 0.012
const BANKS_MOST := 0.2
const LOOKS_AHEAD := 0.07
const LOOKS_AHEAD_MOST := 0.35
## How far before the middle of a step the foot is that someone lands on, in radians.
const LANDS_AHEAD := 0.8
## Whoever goes up faster than this at the start has jumped, and more than the second doesn't count, in m/s. The body is behind for a moment then: how
## long that takes and how long it ducks, in seconds, and how far, in metres.
const PUSHES_FROM := 2.0
const PUSHES_MOST := 7.0
const PUSHES_FOR := 0.085
const DUCKS_FOR := 0.045
const DUCKS := 0.07
## And how far it bends for that: its hips, its back and its head, in radians.
const DUCKS_BENT := Vector3(0.24, 0.34, -0.3)
## How high its chest is above its hips, and its head above that, in metres, and how far ahead a head gets that bends for a jump.
const CHEST_HIGH := 0.2
const HEAD_HIGHER := 0.42
const BENDS_NEED := 0.28
## What's above a head only moves if that gets this much taller, as text would shake with every step.
const GROWS_UNSEEN := 0.03
## Up to where water makes no difference to a landing, and from where on it takes all of it, in metres.
const ANKLE_DEEP := 0.05
const KNEE_DEEP := 0.22
## And an arm that's folded less than this still hangs like a straight one, the more so the less it is.
const HANGS_UNTIL := 0.3
## In thick clothes elbows stay bent this far, in radians, if that's how far they are folded.
const KEEPS_BENT := 0.9
## How fast a paw gets from one place to another at most, in m/s, and how far it's behind when its elbow only follows it, in metres.
const ARM_SPEED := 4.2
const ELBOW_FOLLOWS := 0.1
## From when on somebody rests with all of their weight on the ground, with `rest` from 0 to 1.
const RESTS_FROM := 0.35
const CLOTH_TRIES := 6
const BAD_WEATHER: Array[StringName] = [&"rain", &"storm", &"blizzard"]
## Where someone with a lamp has time for something else than the weather and the fire.
const LAMP_PLACES: Array[StringName] = [&"", &"late"]
## Where they need their paws for their hat and to stay on their feet.
const ROUGH: Array[StringName] = [&"storm", &"blizzard"]
## How much of it is left while it has a stick in its mouth.
const LOOK_EATING := 0.2
## It can hardly wait.
const LEANING: Array[StringName] = [&"hungry", &"hopeful"]
## One for every way to jump.
static var JUMP_FACES := [[&"wide", &"oh"], [&"happy", &"grin"], [&"open", &"grin"], [&"stars", &"laugh"], [&"wide", &"grin"]]

## Nobody gets this far from one picture to the next, in metres, and for each second between them.
const LEAPS := 2.0
const LEAPS_FASTER := 50.0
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

static var _line: ShaderMaterial

## What a frame is about for a character.
class State:
	var speed := 0.0
	var grounded := true
	## Whether it flies, instead of only being in the air.
	var flies := false
	## Which way is up from the ground, seen from the cat, and whether it's on the ground at all, not on top of something.
	var ground := Vector3.UP
	var is_on_ground := true
	## How high it is over what's below it, in metres, or below 0 for water.
	var above := 0.0
	## Whether it sits on an edge, with its legs over it.
	var dangling := false
	var sinking := false
	## Whether it's in a tent or has another roof above it.
	var sheltered := false
	## How deep it stands or swims in the water, in metres.
	var depth := 0.0
	## How far ahead its head can get before it's in something, in metres. Only known in the air and for a moment after it.
	var ahead := INF
	## Whether it stands in a puddle.
	var splashes := false
	## Whether it rains on it, or on the roof above it: none, falls or roof.
	var rain := &"none"
	## Whether its floatie carries it.
	var floating := false
	## Whether it swims by itself, which is floating as well, and whether nobody could stand where it is.
	var swims := false
	var is_deep := false
	## How low it is of its own will, see `Pose.low`, and how much higher than its feet the ground is where its left and its right paw would be
	## on it, in metres.
	var low := 0
	var paws := Vector2.ZERO
	## From 0 to 1, how much it ducks to get under something.
	var ducked := 0.0
	## What it's like where it is, as far as that matters to those who only stand or sit there, or walk: one of `Fidgets.PLACES`.
	var place := &""
	## Whether they write something in the chat.
	var is_typing := false
	## Whether it dozes, as nothing has been done with it for long, and for how many seconds: `INF` if it did before anyone saw it.
	var dozes := false
	var dozed := 0.0
	## The server's clock in ms, which dances go by, or below 0 for none.
	var time := -1.0
	## The moment on that clock in which it is seen, in ms. Others are always seen a little late. Below 0 for none.
	var moment := -1.0
	## The way the camera looks from, in radians around y.
	var view := 0.0
	## The walk it's on, or was on until it stopped.
	var outing := Outing.new()

signal snow_off

## Whether a butterfly sits on its head.
var has_guest := false
## Whose head it pats, or whom it hugs.
var other := ""
## The spot in the world that it reaches for, while it pats someone.
var reach_for := Vector3(0, EASY_REACH, 1)
var fishing: Doing
var snacking: Doing
var snowing: Doing
var notice: Notice
## Whether they are writing something, as of the last update.
var is_typing := false
var _thinking := Thinking.new()
## Only there while it dozes or wakes up.
var _dozing: Dozing
## When that began which it would have done by itself, had it not been busy with something else, in seconds.
var _missed := -INF
## Where its left paw holds a lantern or a torch, seen from its chest.
var lamp := Vector3.ZERO
var has_lamp := false:
	set(value):
		if value == has_lamp: return
		has_lamp = value
		for one: MeshInstance3D in [_mesh, _caster]: one.layers = HAS_LIGHT if value else IS_ONE
		Lamps.Near.is_due = true
## Whether it's so far away that `FarShadows` has its shadow.
var is_far := false
var has_floatie := false:
	set(on):
		has_floatie = on
		_show_floatie()
## Whether it hops along on both feet at once.
## How many times it did what it does now, as far as everyone who sees it knows.
var count := 0
## What it does because it was told to, or an empty name.
var emote := &""
## For how long, in seconds.
var emote_seconds := 0.0
var look: Dictionary = {}
## Whether a bell hangs at its neck, and whether there's anything on its back, as both are asked for in every frame.
var _has_bell := false
var _has_back := false
var _is_neck_moved := false
var pose := Joints.new()
var wings := Wings.new()
var wet: Wet
var snow := SnowCap.new()
## How fast its bell swings, in radians a second, or 0 without one.
var bell_speed := 0.0

var _skeleton := Skeleton3D.new()
var _mesh := MeshInstance3D.new()
## What its shadow is made of, while that's not the same.
var _caster := MeshInstance3D.new()
var _skin: Skin
var _paint := ShaderMaterial.new()
var _key := ""
var _level := 0
var _is_plain := false
var _wanted_key := ""
var _caster_key := ""
var _wanted_caster := ""
var _colors: Dictionary[String, Color] = {}
var _face: Face

var _hips := Transform3D.IDENTITY
var _chest := Transform3D.IDENTITY
var _head := Transform3D.IDENTITY
## The way it's turned, without its size.
var _head_way := Basis.IDENTITY
var _head_way_shown := Basis.IDENTITY
## The parts of the hips and the head that aren't in those.
var _hips_turn := Quaternion.IDENTITY
var _hips_size := Vector3.ONE
var _head_size := Vector3.ONE
var _springy := Springy.new()
var _chest_turn := Quaternion.IDENTITY
var _head_turn := Quaternion.IDENTITY
var _left_turn := Quaternion.IDENTITY
var _right_turn := Quaternion.IDENTITY
var _left_at := LEFT_SHOULDER
var _right_at := RIGHT_SHOULDER
var _left_longer := 0.0
var _right_longer := 0.0
## How far the middle of each is off the straight line from the shoulder to the paw, seen from that arm.
var _left_bend := Vector3.ZERO
var _right_bend := Vector3.ZERO
var _left_longer_shown := 0.0
var _right_longer_shown := 0.0
var _left_bend_shown := Vector3.ZERO
var _right_bend_shown := Vector3.ZERO
var _swings := 0.0
var _left_hangs := Hanging.new()
var _right_hangs := Hanging.new()
## How the first joint of each is turned for that.
var _left_first := Quaternion.IDENTITY
var _right_first := Quaternion.IDENTITY
var _left_leg := Transform3D.IDENTITY
var _right_leg := Transform3D.IDENTITY
## Seen from the leg it's on.
var _left_foot := Transform3D.IDENTITY
var _right_foot := Transform3D.IDENTITY
var _left_foot_shown := Transform3D.IDENTITY
var _right_foot_shown := Transform3D.IDENTITY

var _tail := Tail.new(CharacterShapes.info.tail)
var _ears := Ears.new()
## Only for what hangs down, and which clothes it's for, or `ends` for those of what's around the neck.
var _cloth: Cloth
var _hangs := ""
## What the mesh knows about how its back is turned.
var _back_turned := Vector4.ZERO
## Only with a cape: where a shoulder, an elbow and a paw are as far as that knows, for both arms.
var _arms_shown := PackedVector3Array()
## And where the middle of a short tail is.
var _tail_shown := Vector4.ZERO
## How far its legs have moved from how they were made, from 0 to 1, and what the lines know of that.
var _legs_moved := 0.0
var _legs_moved_shown := 0.0
var _takes := Takes.new()
var _choreography: Choreography
var _hug: Choreography
## Whether one of those two wears something like glasses, which the other one's face has to stay away from.
var _hugs_glasses := false
## How far it steps towards whoever it hugs, in metres.
var _hug_steps := 0.0
var _expressions := Expressions.new()
var _beat: Expressions.Beat = Expressions.CALM
var _blinks: Rounds
## From when to when its eyes stay open.
var _open_from := 0.0
var _open_until := 0.0
var _feet := Gait.new()
## The same for feet that dance and hop on the spot, which are off the ground from so far up on and back on it below the other, in metres.
var _stamping := Gait.new()
const STAMPS_FROM := 0.03
const STAMPS_BELOW := 0.018
## Whether anyone is close enough to hear them, or it isn't worked out.
var is_heard := true
## How it keeps above deep water without a swim ring.
var swimming := Swimming.new()
var _swims := false
var _change: Change
var _action := &"idle"
var _way_name := &""
var _way_style := 0
var _way_side := 0
var _target := Joints.new()
var _other_target := Joints.new()
## The pose it followed in the last frame, and how much of what's between the two it does in a second, also with where it looks.
var _aimed: Joints
var _aimed_by := 0.0
var _looked_by := 0.0
## How closely it follows right now, see `FOLLOWS`, and how far behind that is, in seconds.
var _pace := FOLLOWS
var _lags := 0.0
## Its legs a step ago, how long ago that was in seconds, or 0 if there was none, and how fast that is.
var _legs_before := Joints.new()
var _legs_speed := Joints.new()
var _stepped := 0.0
## In what it is and what it has with it, as bits: if that changes, so does its pose.
var _is_in := 0
## How much the ground climbs to its left and ahead of it, as height for each metre.
var _climb := Vector2.ZERO
## How much its legs count for how it lies on the ground, from 0 to 1.
var _legs_rest := 1.0
## Whether it was told to do something since the last frame, which may be the same again.
var _began := false
var _face_eyes := &"open"
var _face_mouth := &"smile"
## What it's up to, since when in seconds, and a number for this time.
var _mood := &"idle"
var _mood_time := 0.0
var _mood_seed := 0
## What it was about when it began, if that was something around it.
var _mood_about := ""

## Who it is, which decides what it does when, and what goes on in the same way on every screen, in seconds.
var _seed := randi() % AHEAD
var _time := float(_seed)
## Whether it closes its eyes now and then, which it doesn't for pictures.
var blinks := true
var _stride := 0.0
## How it walks now, how it did before, and how much of that is left, from 1 to 0.
var _gait := Callable()
var _gait_before := Callable()
var _gait_changes := 0.0
var _gait_seconds := GAIT_CHANGES
var _gait_outing: Outing
var _gait_pose := Joints.new()
## How far its legs still are from where its steps have them.
var _steps_off := Joints.new()
var _steps_late := 0.0
var _steps_anew := true
## How long ago it stopped, in seconds, and how fast it was, from 0 to 1.
var _stopped := INF
var _stopped_from := 0.0
## How far beside its nose what it looks at is, as far as its head goes, in radians to its left.
var _glance := 0.0
## How far its chest and its head are turned to what has its attention: around, around, down and ahead.
var _turned_to := Vector4.ZERO
var _left_spot := Vector3.ZERO
var _right_spot := Vector3.ZERO
## From 0 to 1, how much its paws are there.
var _left_holds := 0.0
var _right_holds := 0.0
var _left_grips := 0.0
var _right_grips := 0.0
## Where it was a moment ago, for the tail to trail behind, and how its head was turned, for the ears.
var _yaw_before := 0.0
var _height_before := 0.0
var _tilt_before := 0.0
var _nod_before := 0.0
var _turning := 0.0
## The same without what a pose adds and nearly without a delay, where it faced before, and how much whoever sits or lies pushes themselves
## around, from 0 to 1.
var _turns := 0.0
var _faced := 0.0
var _scoots := 0.0
## How much of it is on all fours, from 0 to 1, how far those paws are on a walk, and how high the ground is below them. And how much lower
## than usual its head is, in metres.
var _fours := 0.0
var _paws_walk := 0.0
var _paws_stride := 0.0
var _paws_speed := 0.0
var _paws_up := Vector2.ZERO
var _ducks := 0.0
## How much of it leans along with a slope because it's low, from 0 to 1.
var _leans := 0.0
const TURNS_AT_ONCE := 40.0
const SCOOTS_BEGIN := 24.0
var _rising := 0.0
## The same, but calmer.
var _rises := 0.0
## Seconds since it last burned itself, there was a paw on its head, and one on its way, and where that comes from.
var _hurt := INF
var _patted := INF
var _offered := INF
var _patted_from := 0.0
var _between := INF
## How far it bows for that, from 0 to 1.
var _bowed := 0.0
## And how much of that to one side, which is nothing between two.
var _bows_far := 1.0
## Which paw it pats with, once that's known, whether the other one bows for it, where it is around them, and the way to them.
var _pat_side := 0
var _pats_well := false
## Whether that one pats it as well.
var _pats_each_other := false
## How much longer than usual it does that, in seconds, as both let go together.
var _pats_longer := 0.0
var _pat_way := 0.0
## Where the other one was then, seen from here.
var _pat_began := Vector3.ZERO
## How far it steps towards them.
var _pat_steps := 0.0
var _pat_steps_to := 0.0
var _pat_closer := 0.0
var _pat_room := 0.0
## The spot on that head that its paw rests on, as a direction from its middle.
var _pat_on := Vector3.UP
## How far its shoulder goes ahead for it, from 0 to 1.
var _pat_further := 0.0
var _pat_over := 0.0
var _pat_hats := ""
## What its paw really reaches for, which never jumps.
var _reached_for := Vector3.ZERO
var _talking := 0.0
## Seconds it has been in deep water, in the air, and since it landed from a real jump.
var _under := 0.0
var _airborne := 0.0
## The same without the time it flew.
var _falling := 0.0
var _landed := INF
## How fast it comes down, in m/s, and how it catches that.
var _drops := 0.0
var _landing := Landing.new()
var _plunge := Plunge.new()
## How much of what it does the water holds back, from 0 to 1, and whether it was in there and how high up a frame ago.
var in_water := 0.0
var _was_in := false
var _was_high := 0.0
var _head_room := INF
## How far it fell then, from 0 to 1.
var _fell := 0.0
## Where it was in the picture before.
var _was_at := Vector3.INF
## When it jumped, as a number for that jump.
var _jumped := 0
## What the ways to jump are called that it has right now, how fast it pushed off, in m/s, or 0 if it didn't, and which foot is ahead: 1 for the left one.
var _jumps := &"jump"
var _pushes := 0.0
var _leads := 1
## Its speed of a moment ago, in m/s.
var _usual_speed := 0.0
## Seconds since the look last changed, for a little bounce.
var _bounce := 10.0
## The name of its hat, as it sits on this animal.
var _hat := "none"
## How far what it wears on its face goes out of its head, by direction, or nothing.
var _mask := PackedFloat32Array()
## How far its clothes keep the bell from its chest, in metres.
var _padding := 0.0
## How much further its arms are from its body for that.
var _room := 0.0
var _sleeve := 0.0
## How far up its swim ring is, in metres.
var _ring_up := 0.0
## How much of the way to where legs push it the ring gets in this frame, from 0 to 1.
var _ring_goes := 1.0
## Which way around the elbows get over it, in radians.
var _swings_around := Vector2.ZERO
## Whether it was updated before.
var _has_moved := false
var _bell_x := 0.0
var _bell_z := 0.0
var _bell_speed_x := 0.0
var _bell_speed_z := 0.0
var _floatie: MeshInstance3D
var _tries_floatie := false
## How far it's blown up: 0 for no floatie, 1 once it's whole.
var _ring := 0.0
## How much of the wind gets to it, from 0 to 1.
var in_wind := 1.0
var _shadow := ContactShadow.new()
var _hearts: Floating
var _snores: Floating


func _init(first_look: Dictionary, level := 0) -> void:
	_level = level
	wet = Wet.new(func() -> float: return Rounds.chance_of([_seed, _now()]))
	var blinks := PackedFloat64Array()
	blinks.resize(BLINK_TIMES)
	blinks.fill(BLINK)
	_blinks = Rounds.new(blinks, BLINK_EVERY)
	_paint.shader = preload("res://game/characters/character.gdshader")
	_paint.set_shader_parameter(&"bell_middle", BELL_MIDDLE)
	_paint.set_shader_parameter(&"soles", CharacterShapes.info.soles)
	_face = Face.new(_paint)
	_paint.next_pass = line() if has_lines else null
	_mesh.material_override = _paint
	add_child(_skeleton)
	for one: MeshInstance3D in [_mesh, _caster]:
		one.layers = IS_ONE
		# Around it in any pose. Without it that would be worked out anew for every one.
		one.custom_aabb = AABB(Vector3(-1.4, -0.9, -1.4), Vector3(2.8, 2.9, 2.8))
		_skeleton.add_child(one)
	_caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(_shadow)
	set_look(first_look)
	_bounce = 10.0
	_stand_there()


## The drawn line around everything about characters, to be drawn after something's paint.
static func line() -> ShaderMaterial:
	if not _line:
		_line = ShaderMaterial.new()
		_line.shader = preload("res://game/characters/outline.gdshader")
	return _line


## For pictures in the `Studio`, which has a light of its own.
func set_studio(as_what: int) -> void: _paint.set_shader_parameter(&"studio", as_what)


## Takes a look as the server sends it.
func set_look(to: Dictionary) -> void:
	var is_new: bool = look.get("species") != to.species
	if is_new: _become(to.species)
	# Looks from before there was a part don't have it
	look = Looks.LATER.merged(to, true)
	var covered := CharacterShapes.covers(look.hat)
	_ears.under_hat = covered
	_colors = Paints.of_coat(look)
	_hat = CharacterShapes.hat_on(look)
	_mask = CharacterShapes.out_of_face(look)
	_padding = maxf(CharacterShapes.info.thickness[look.clothes], _neck_out())
	_room = CharacterShapes.info.besideArm[look.clothes].body
	_has_bell = look.neck == "collar"
	_has_back = look.back != "none"
	_is_neck_moved = _neck_out() != 0.0
	if not _has_bell: bell_speed = 0.0
	_left_hangs.far = INF
	_right_hangs.far = INF
	_sleeve = CharacterShapes.info.besideArm[look.clothes].sleeve
	_make_room()
	_wear_cloth()
	_set_paint()
	_face.become(look, _colors)
	_want_shapes()
	_show_shape(_key == "")
	if _floatie: _color_floatie()
	# Not over and over while someone mixes a color
	if _bounce > BOUNCES: _bell_speed_z += 4.0
	_bounce = 0.0
	_update_face(State.new(), 0.0)
	if is_new: _stand_there()


## Has its bones be where its pose has them, for pictures that are taken before it moves.
func _stand_there() -> void:
	_apply()
	_find_places()
	_show_bones()


func _become(species: String) -> void:
	var known := CharacterShapes.species(species)
	_tail.short = known.tail.short
	_tail.end_long = _vector(known.tail.end.spot).length()
	_ears.become(known.ears)
	var parts: int = known.ears.size()
	_skeleton.clear_bones()
	var add := func(bone_name: String, parent: int, at: Vector3) -> int:
		var bone := _skeleton.add_bone(bone_name)
		_skeleton.set_bone_rest(bone, Transform3D(Basis.IDENTITY, at))
		_skeleton.set_bone_pose_position(bone, at)
		if parent >= 0: _skeleton.set_bone_parent.call_deferred(bone, parent) if parent > bone else _skeleton.set_bone_parent(bone, parent)
		return bone
	add.call("hips", -1, HIPS_AT)
	# On its own, not on the chest, so it keeps its shape whatever the body does
	add.call("head", -1, HEAD_AT)
	add.call("left arm", -1, LEFT_SHOULDER)
	add.call("right arm", -1, RIGHT_SHOULDER)
	add.call("left leg", HIPS, LEG_AT - HIPS_AT)
	add.call("right leg", HIPS, Vector3(-LEG_AT.x, LEG_AT.y, LEG_AT.z) - HIPS_AT)
	add.call("chest", HIPS, CHEST_AT - HIPS_AT)
	for bone: int in [LEFT_ARM, RIGHT_ARM]: _skeleton.set_bone_parent(bone, CHEST)
	var spine: Array = CharacterShapes.info.tail
	for i in Tail.PARTS:
		add.call("tail %d" % i, TAIL + i - 1 if i else HIPS, _vector(spine[i]) - (_vector(spine[i - 1]) if i else HIPS_AT))
	add.call("bell", CHEST, BELL_AT - CHEST_AT)
	add.call("left upper", LEFT_ARM, Vector3.ZERO)
	add.call("left paw", LEFT_ARM, Vector3.ZERO)
	add.call("right upper", RIGHT_ARM, Vector3.ZERO)
	add.call("right paw", RIGHT_ARM, Vector3.ZERO)
	add.call("left lower", LEFT_ARM, Vector3.ZERO)
	add.call("right lower", RIGHT_ARM, Vector3.ZERO)
	add.call("left foot", LEFT_LEG, Vector3.ZERO)
	add.call("right foot", RIGHT_LEG, Vector3.ZERO)
	for side: float in [1.0, -1.0]:
		var before := Vector3.ZERO
		for i in parts:
			var at := _vector(known.ears[i].at)
			at.x *= side
			var bone := _skeleton.get_bone_count()
			add.call("ear %d" % bone, bone - 1 if i else HEAD, at - before)
			before = at
	# What the joints of the shapes are, with where they were when those were made. Some are the same ones, but the shape on
	# them was made around 0, 0, 0.
	_skin = Skin.new()
	var bind := func(bone: int, at: Vector3) -> void: _skin.add_bind(bone, Transform3D(Basis.IDENTITY, -at))
	bind.call(HIPS, HIPS_AT)
	bind.call(HEAD, HEAD_AT)
	bind.call(LEFT_ARM, ARM_AT)
	bind.call(RIGHT_ARM, Vector3(-ARM_AT.x, ARM_AT.y, ARM_AT.z))
	bind.call(LEFT_LEG, LEG_AT)
	bind.call(RIGHT_LEG, Vector3(-LEG_AT.x, LEG_AT.y, LEG_AT.z))
	bind.call(CHEST, CHEST_AT)
	for i in Tail.PARTS: bind.call(TAIL + i, _vector(spine[i]))
	bind.call(HEAD, Vector3.ZERO)
	bind.call(CHEST, CHEST_AT)
	bind.call(BELL, Vector3.ZERO)
	for arm: Array in [[LEFT_ARM, STRETCH], [RIGHT_ARM, STRETCH + 2]]:
		bind.call(arm[0], Vector3.ZERO)
		bind.call(arm[1], Vector3.ZERO)
		bind.call(arm[1] + 1, Vector3.ZERO)
	bind.call(LOWER_ARM, Vector3.ZERO)
	bind.call(LOWER_ARM + 1, Vector3.ZERO)
	bind.call(LEFT_FOOT, LEG_AT)
	bind.call(RIGHT_FOOT, Vector3(-LEG_AT.x, LEG_AT.y, LEG_AT.z))
	for side in 2:
		for i in parts:
			var at := _vector(known.ears[i].at)
			bind.call(EARS + side * parts + i, Vector3(at.x if side == 0 else -at.x, at.y, at.z))
	for one: MeshInstance3D in [_mesh, _caster]:
		one.skin = _skin
		one.skeleton = one.get_path_to(_skeleton) if is_inside_tree() else NodePath("..")
	_left_longer_shown = 0.0
	_right_longer_shown = 0.0
	_left_bend_shown = Vector3.ZERO
	_right_bend_shown = Vector3.ZERO
	_left_first = Quaternion.IDENTITY
	_right_first = Quaternion.IDENTITY
	_left_foot_shown = Transform3D.IDENTITY
	_right_foot_shown = Transform3D.IDENTITY


## Only what hangs down has to be moved.
func _wear_cloth() -> void:
	var known: Dictionary = CharacterShapes.info.hangs
	var hangs: String = look.clothes if look.clothes in known else ("loose" if look.back in known or look.neck in Cloth.ENDS else "")
	if hangs == _hangs: return
	_hangs = hangs
	_cloth = Cloth.new(known.get(hangs, {})) if hangs else null
	if _cloth: _cloth.put_on([_mesh, _caster])
	else: Cloth.take_off([_mesh, _caster])


## Has clothes let its tail out, and a hat its ears.
func _make_room() -> void:
	_skeleton.set_bone_pose_position(TAIL, _skeleton.get_bone_rest(TAIL).origin + Vector3.FORWARD * float(CharacterShapes.info.tailOut[look.clothes]))
	var room := CharacterShapes.ear_room(look)
	var parts: int = CharacterShapes.species(look.species).ears.size()
	for ear: int in [EARS, EARS + parts]:
		_skeleton.set_bone_pose_position(ear, _skeleton.get_bone_rest(ear).origin + Vector3.DOWN * float(room.down))
		_skeleton.set_bone_pose_scale(ear, Vector3.ONE * float(room.size))


## How much further out than on fur the band around its neck goes, for clothes and the collar of a cape to be below it, in metres.
func _neck_out() -> float:
	if look.neck == "none": return 0.0
	var known: Dictionary = CharacterShapes.info.neckOut
	var out: float = known[look.clothes][look.neck]
	if look.back != "cape" or (out < 0.0): return out
	return known.cape[look.neck] if look.clothes == "none" or known.cape[look.neck] < 0.0 else maxf(out, known.cape[look.neck])


static func _vector(from: Array) -> Vector3: return Vector3(from[0], from[1], from[2])


func _set_paint() -> void:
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
		[&"coat", _colors.coat], [&"fair", _colors.belly], [&"paws", _colors.paws], [&"beans", soft],
		[&"inner_ear", Paints.inside_ear(soft, _colors.coat if look.species == "fox" else _colors.ears)],
		[&"bands", _colors.bands], [&"marks", _colors.marks], [&"spots", _colors.spots],
		[&"left_ear", _colors.spots if one_ear else _colors.ears], [&"right_ear", _colors.ears],
		[&"cloth_color", Paints.cloth(look.neckColor)], [&"cloth_mark", Paints.cloth(look.neckMark)],
		[&"hat_dye", Paints.cloth(look.hatColor)], [&"hat_mark", Paints.cloth(look.hatMark)],
		[&"glasses_dye", Paints.cloth(look.glassesColor)],
		[&"face_dye", Paints.cloth(look.get("faceColor", Looks.LATER.faceColor))],
		[&"clothes_dye", Paints.cloth(look.clothesColor)], [&"clothes_mark", Paints.cloth(look.clothesMark)],
		[&"back_dye", Paints.cloth(look.backColor)], [&"back_mark", Paints.cloth(look.backMark)],
	]: _paint.set_shader_parameter(part[0], Paints.linear(part[1]))
	_paint.set_shader_parameter(&"kind", kinds.find(kind))
	_paint.set_shader_parameter(&"spotted", patched)
	_paint.set_shader_parameter(&"hat_line", Vector2(edge[0], edge[1]))
	_paint.set_shader_parameter(&"tail_end", Vector4(tip.middle[0], tip.middle[1], tip.middle[2], tip.size) if tip else NOWHERE)
	var tubes: Array = TUBES.get(look.neck, TUBES.bandana)
	_paint.set_shader_parameter(&"neck_top", tubes[0])
	_paint.set_shader_parameter(&"neck_bottom", tubes[-1])
	_paint.set_shader_parameter(&"cloth_print", Paints.PRINTS.find(look.neckPattern))
	_paint.set_shader_parameter(&"hat_print", Paints.PRINTS.find(look.hatPattern))
	_paint.set_shader_parameter(&"clothes_print", Paints.PRINTS.find(look.clothesPattern))
	_paint.set_shader_parameter(&"back_print", Paints.PRINTS.find(look.backPattern))
	var out: Array = CharacterShapes.info.backOut[look.clothes]
	var caped: bool = look.back == "cape"
	var around := _neck_out()
	# The clasp and the collar of a cape are below what's around the neck. Below a bow, whose band isn't seen, it's only the clasp.
	var chest: float = out[0]
	if caped and look.neck != "none": chest = 0.0 if around >= 0.0 else -chest
	for one: MeshInstance3D in [_mesh, _caster]: one.set_instance_shader_parameter(&"back_out", Vector3(chest, out[2 if caped else 1], around))
	_arms_shown.clear()
	_tail_shown = Vector4.ZERO
	for one: MeshInstance3D in [_mesh, _caster]: one.set_instance_shader_parameter(&"short_tail", _tail_shown)
	if caped: _arms_shown.resize(6)
	else: for one: MeshInstance3D in [_mesh, _caster]: for side: String in ["left", "right"]: one.set_instance_shader_parameter(StringName(side + "_shoulder"), Vector4.ZERO)


# Shapes by how far away it is

## By what share of it a distance has to be another one to look for a better shape, and what that was the last time, and how it was seen.
const SAME_DISTANCE := 0.01
var _seen_from := -1.0
var _seen_how := Vector4.ZERO


## Leaves out what can't be seen from this far away, in metres.
func set_distance(distance: float, crowded: bool) -> void:
	var view := Vector4(pixel, fineness, float(crowded), float(has_lines))
	# Hardly anyone is so much closer from one frame to the next that it matters
	if absf(distance - _seen_from) < SAME_DISTANCE * distance and view == _seen_how and _key == _wanted_key and _caster_key == _wanted_caster: return
	_seen_from = distance
	_seen_how = view
	var away := distance / (CROWDED if crowded else 1.0)
	_is_plain = away * smaller() > LINES_END * (LINGERS if _is_plain else 1.0)
	# Bigger pixels hide more of a shape, also those that are only drawn that big
	away *= maxf(1.0, pixel / minf(1.0, fineness) / usual_pixel)
	var level := _level_at(away)
	if level < _level: level = mini(_level, _level_at(away / LINGERS))
	var far := distance > (FAR_CROWDED if crowded else FAR) * (LINGERS if is_far else 1.0)
	if level != _level or far != is_far:
		_level = level
		is_far = far
		_want_shapes()
		_cast()
	_paint.next_pass = line() if has_lines and not _is_plain else null
	if _key != _wanted_key or _caster_key != _wanted_caster: _show_shape(false, away)


## How many times smaller everyone looks on this screen than on a usual one, or 1 if they're larger, in its own pixels.
static func smaller() -> float: return maxf(1.0, pixel / usual_pixel)


## Whether it looks like it should by now, or still like before, as its shape is made when there's time.
func has_its_shape() -> bool:
	_show_shape(false)
	return _key == _wanted_key


static func _level_at(away: float) -> int:
	for level in range(LEVELS_FROM.size() - 1, 0, -1): if away >= LEVELS_FROM[level]: return level
	return 0


func _want_shapes() -> void:
	var file := LEVELS_FILE[_level]
	_wanted_key = CharacterShapes.key_of(look, file)
	_wanted_caster = "" if is_far else CharacterShapes.key_of(look, SHADOWS_FILE)


## Until there's time to make the right one, it keeps the shape it has.
func _show_shape(now: bool, away := 0.0) -> void:
	_key = _change_shape(_mesh, _key, _wanted_key, now, away)
	_caster_key = _change_shape(_caster, _caster_key, _wanted_caster, now, away)
	_cast()


## Its own shape is good enough until there's one for its shadow.
func _cast() -> void:
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if is_far or _caster_key else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Returns the key of the shape it has from now on.
static func _change_shape(node: MeshInstance3D, key: String, wanted: String, now: bool, away: float) -> String:
	if key == wanted: return key
	var mesh: ArrayMesh = null
	if wanted:
		mesh = CharacterShapes.take(wanted, now, away)
		if not mesh: return key
	if key: CharacterShapes.release(key)
	node.mesh = mesh
	return wanted


# What it's told

## Who it is, for it to do the same on every screen.
func set_who(id: String) -> void:
	_seed = Rounds.seed_of([id])
	_time = float(_seed % AHEAD)
	_open_until = 0.0


## A number for who it is.
func who() -> int: return _seed


## Goes on in the same way on every screen, in seconds.
func moment() -> float: return _time


## The moment it is, for what begins now to be the same on every screen.
func _now() -> int: return floori(_time / MOMENT)


static func is_lying(what: StringName) -> bool: return what == &"sleep" or what in Change.LYING
static func is_touch(what: StringName) -> bool: return what == &"pat" or what == &"hug"
static func is_lasting(what: StringName) -> bool: return what != &"" and what not in EMOTE_SECONDS
## What its face goes by: whichever side it lies on, it's the same, unless it sleeps.
static func _mood_of(what: StringName) -> StringName: return &"lie" if what in Change.LYING else what
## Whether a cat stands while it does this.
static func _is_up(what: StringName) -> bool: return what != &"sit" and not is_lying(what)


## `dance` is what a dance and a hug go by, `whom` who's with it, and `times` how many times it did that, for it to look the
## same on every screen.
func play(what: StringName, dance: Choreography = null, whom := "", times := -1) -> void:
	emote = what
	_began = true
	other = whom
	_choreography = dance if what == &"dance" else null
	_hug = dance if what == &"hug" else null
	_hurt = INF
	emote_seconds = 0.0
	_pats_longer = 0.0
	_pat_side = 0
	count = times if times >= 0 else _now()
	# Those who dance together still each have a face of their own
	_feel(_mood_of(what), Rounds.seed_of([_seed, dance.seed_ if dance else count]))


## The dance it's dancing, or null.
func dance() -> Choreography: return _choreography if emote == &"dance" else null


## The server knows best when a dance began.
func correct(right: Choreography) -> void:
	var now := dance()
	if now and now.seed_ == right.seed_ and now.since != right.since: _choreography = right


## Ends an emote that would otherwise go on, as sitting does, or that keeps it in its place.
func stop_looping() -> void: if is_lasting(emote) or is_touch(emote): emote = &""


## Someone sat down in the campfire.
func burn() -> void:
	if _hurt > 0.3: _feel(&"hurt", Rounds.seed_of([_seed, "hurt", _now()]))
	_hurt = 0.0
	wet.dry()


## A snowball hits it, coming from `from`.
func pelt(from: Vector3) -> void: snow.hit(way_to(from), Rounds.chance_of([_seed, _now()]))


## Reaches for the head of `whom`, in every frame of a pat. How that's done is made up once, when it begins: with
## at most so many metres to step closer for it. `whom` may pat it as well.
func reach_for_head(whom: Animal, is_mutual := false, room := Pats.STEPS) -> void:
	var angle := whom.way_to(position)
	var is_new := not _pat_side
	if is_new:
		_pats_well = whom.can_bow()
		_pat_side = Pats.side_of(angle, has_lamp) if _pats_well else (-1 if way_to(whom.head_top()) > 0.0 and not has_lamp else 1)
		# With the same paw for both, as those are on either side of them
		if is_mutual and whom._pat_side and not has_lamp: _pat_side = whom._pat_side
		_pat_room = room
		_pat_began = whom.position - position
	# Whoever lies down in the middle of it is done with that, and so is whoever sits down instead of patting back
	elif _pats_well and (not whom.can_bow() or (_pats_each_other and whom.emote == &"sit")):
		stop_looping()
		return
	var hats := "%s %s %s %s %s" % [whom._hat, _hat, whom.look.face, whom.look.glasses, look.glasses]
	# Those who just arrived are seen getting there for a moment longer, and a new hat takes up other room
	if _pats_well and (emote_seconds < SETTLES or (is_mutual and not _pats_each_other) or hats != _pat_hats):
		_pat_hats = hats
		# Nor does anyone go on through a snorkel that's put on
		if not is_new and not is_mutual and Pats.is_in_the_way(whom.look.face, angle, whom.emote == &"sit", whom._hat, _hat, whom.position.y - position.y):
			stop_looping()
			return
		_pats_each_other = is_mutual or (_pats_each_other and not is_new)
		var far := Vector2(whom.position.x - position.x, whom.position.z - position.z).length()
		var higher := whom.position.y - position.y
		var least := Pats.beside_rings(self, whom)
		# Both come half of the way
		if _pats_each_other: _pat_steps_to = (far - maxf(Pats.apart_from_each_other(whom._hat, _hat, higher, least), Pats.beside_glasses(self, whom, higher))) / 2.0
		else: _pat_steps_to = far - maxf(least, Pats.apart(angle, whom.emote == &"sit", whom._hat, _hat, higher))
		_pat_over = Pats.over_rings(least) if _pats_each_other else 0.0
		if _pats_each_other: _pat_on = Pats.spot_on_each_other(_pat_side < 0, whom._hat, _hat, higher, least)
		else: _pat_on = Pats.spot_on(angle, whom.emote == &"sit", whom._hat, _hat, higher)
		_pat_steps_to = clampf(_pat_steps_to, -Pats.STEPS, minf(_pat_room, Pats.STEPS))
		if is_new:
			_pat_steps = _pat_steps_to
			_pat_further = Pats.further(angle, whom.emote == &"sit", whom._hat, _hat, higher)
	_pat_way = way_to(whom.position)
	_pat_closer = minf(Pats.bows_by(angle, whom.emote == &"sit"), maxf(0.0, _pat_room - _pat_steps_to)) if whom.is_between_two() else 0.0
	if is_mutual and whom.emote_seconds < Poses.LETS_GO: _pats_longer = maxf(_pats_longer, emote_seconds - Poses.LETS_GO)
	# Of two who pat each other, the second one still has to turn around for it, and that paw doesn't go around with its head
	var on := _pat_on.rotated(Vector3.UP, angle) if _pats_each_other else _pat_on
	if whom.is_between_two(): on = Pats.upright(on, angle, whom.emote == &"sit", 1.0 - whom._bows_far)
	if _pats_well: reach_for = whom.head_place() * CharacterShapes.on_head(on, whom._hat)
	else: reach_for = whom.pat_spot(position)
	# Whoever walks off isn't followed by a paw
	if (whom.position - position).distance_to(_pat_began) > Pats.GONE: stop_looping()


## Hugs `whom`, in every frame of that.
func hold(whom: Animal) -> void:
	_hugs_glasses = CharacterShapes.is_out_ahead(look) or CharacterShapes.is_out_ahead(whom.look)
	var far := Vector2(whom.position.x - position.x, whom.position.z - position.z).length()
	# Both come half of the way
	_hug_steps = clampf((far - HUGS_FROM) / 2.0, 0.0, Pats.STEPS)


## Whether they still can pat each other, or that one is about to be done.
func can_pat_back(whom: Animal) -> bool: return emote == &"pat" and whom.emote == &"pat" and not _lets_go() and not whom._lets_go()
func _lets_go() -> bool: return emote_seconds - _pats_longer > Poses.LETS_GO + NEARLY_DONE


## Whether it's yet to find out how to do that.
func is_about_to_pat() -> bool: return not _pat_side


## Whether it gets out of the way of someone's head for a pat, on its feet or its seat.
func can_bow() -> bool: return not is_lying(emote)


## Someone at `from` reaches for its head, and `touches` it.
func pat(from: Vector3, touches: bool) -> void:
	var way := way_to(from)
	if _offered < PAT_SECONDS and absf(angle_difference(way, _patted_from)) > ANOTHER_WAY: _between = 0.0
	_offered = 0.0
	if touches: _patted = 0.0
	_patted_from = way


## Whether two pat it from different sides. Then it leans to neither of them, as everyone would see something else.
func is_between_two() -> bool: return _between < PAT_SECONDS


## Moves the mouth, for as long as it takes to say something.
func talk(seconds: float) -> void: _talking = maxf(_talking, seconds)


## Shows the floatie it would get, without it carrying anyone.
func try_floatie(on: bool) -> void:
	_tries_floatie = on
	_show_floatie()


func _wears_ring() -> bool: return has_floatie or _tries_floatie


func _show_floatie() -> void:
	var shown := _wears_ring()
	if not shown and not _floatie: return
	if not _floatie:
		_floatie = MeshInstance3D.new()
		_floatie.mesh = SwimRing.shape()
		add_child(_floatie)
		_color_floatie()
		_floatie.visible = false
	# Whoever comes with one has it on already
	if not is_inside_tree():
		_ring = float(shown)
		_tail.under = _ring
	if shown or _ring == 0.0: _floatie.visible = shown
	_bounce = 0.0


## Blows it up around the belly, or lets the air out until it's gone.
func _blow_up(seconds: float) -> void:
	_ring = move_toward(_ring, float(_wears_ring()), seconds / (RING_FILLS if _wears_ring() else RING_EMPTIES))
	if _ring == 0.0: _floatie.visible = false


## How large it is meanwhile: from inside of the belly to a bit too large, and back.
func _ring_size() -> float:
	const SMALLEST := 0.6
	const PAST := 1.9
	var left := _ring - 1.0
	return lerpf(SMALLEST, 1.0, 1.0 + (PAST + 1.0) * left * left * left + PAST * left * left)


func _color_floatie() -> void: _floatie.material_override = SwimRing.paint(Paints.cloth(look.floatie))


# What it's up to

func is_talking() -> bool: return _talking > 0.0
## Whether its tail is on fire.
func is_burning() -> bool: return _hurt < BURN_SECONDS
## Seconds since it last burned itself.
func since_burned() -> float: return _hurt
func is_patted() -> bool: return _patted < PAT_SECONDS
## Seconds it has been in deep water, or 0 if it isn't.
func sinking() -> float: return _under
## Whether it swims by itself.
func swims() -> bool: return _swims
## How many steps it has taken.
func steps() -> int: return _feet.count
## Which foot took the last one: 1 for the left, -1 for the right, 0 for both at once.
func step_side() -> int: return _feet.side
## The same for whoever dances or hops on the spot.
func stamps() -> int: return _stamping.count
func stamp_side() -> int: return _stamping.side
## Where the sole of a foot is in the world: 1 for the left one, -1 for the right one, and 0 for halfway between them.
func foot_at(side: int) -> Vector3:
	if not side: return (foot_at(1) + foot_at(-1)) / 2.0
	var foot := _left_leg * _left_foot if side > 0 else _right_leg * _right_foot
	return global_transform * (_hips * (foot * LegJoints.SOLE))
## Whether its paw is where it reaches for.
func is_patting() -> bool: return emote == &"pat" and maxf(pose.left_reach, pose.right_reach) > 0.6
## How often a paw pulled through the water by now, while its floatie carries it, or beat the water without one.
func strokes() -> int: return Poses.beats_until(_under) if _under else (swimming.strokes() if _swims else Poses.strokes_until(_time))
## How it pats someone, 0 for strokes, and how often its paw came down by now. Below 0 if it doesn't.
func pat_style() -> int: return _takes.style if is_patting() else -1
func pats() -> int: return Poses.pats_until(_takes.style, emote_seconds)


## Whether it has the time to shake itself. What's more than its feet, it can do while it sits.
func _shakes() -> bool: return emote == &"" or (emote == &"sit" and wet.soaked != &"feet")
## How hard it shakes the water out of its fur, up to 1.
func shaking() -> float: return wet.shaking() if _shakes() else 0.0
## Whether there's nothing to hear of it but its feet.
func is_quiet() -> bool: return not (bell_speed or _under or _swims or is_burning() or emote == &"pat" or (_shakes() and wet.is_dripping()))
## What's still dripping of it: feet, belly, all or an empty name.
func soaked() -> StringName: return wet.soaked if wet.is_dripping() else &""
## Whether it bows down for a pat, which every other emote waits for.
func _bows() -> bool: return _offered < PAT_SECONDS and not is_touch(emote) and not _pats_each_other


## The way to a spot in the world, in radians to its left.
func way_to(spot: Vector3) -> float:
	return angle_difference(rotation.y, atan2(spot.x - position.x, spot.z - position.z))


# Where its parts are

## For what it holds: its chest in the world.
func chest_place() -> Transform3D: return global_transform * _chest
func head_place() -> Transform3D: return global_transform * _head
func hips_place() -> Transform3D: return global_transform * _hips


## How high above its soles the middle of its head is while it stands, in metres.
static func head_height() -> float: return GAP + HEAD_AT.y - float(CharacterShapes.info.soles)


## A bone's place in the world, such as that of the tip of its tail.
func bone_place(bone: int) -> Transform3D: return global_transform * _skeleton.get_bone_global_pose(bone)


## The spot where its tail ends, in the world.
func tail_tip() -> Vector3:
	var end: Dictionary = CharacterShapes.species(look.species).tail.end
	return bone_place(TAIL + int(end.bone)) * _vector(end.spot)


## Where something in its left or right paw is, in the world.
func paw_spot(is_left := true) -> Vector3:
	var longer := _left_longer if is_left else _right_longer
	var arm := Transform3D(Basis(_left_turn if is_left else _right_turn), _left_at if is_left else _right_at)
	return chest_place() * arm * Vector3(0.0, -ARM_LENGTH * (1.0 + longer) - PAW * GRIPPED, 0.0)


## The highest spot on its head, whichever way it's turned: between the ears while standing, a cheek on its side. Looking
## around doesn't change which spot that is, so what sits there moves along.
func head_top() -> Vector3:
	var calm := (global_basis * _chest.basis).orthonormalized() * Basis.from_euler(Vector3(pose.nod, 0.0, pose.tilt), EULER_ORDER_XYZ)
	return head_place() * CharacterShapes.on_head(calm.transposed() * Vector3.UP, _hat)


## A spot on top of its head, a little to the side that `from` is on.
func head_spot(from: Vector3) -> Vector3:
	var place := head_place()
	var way := from - place.origin
	way.y = 0.0
	way = (way.normalized() * PAT_SIDE + Vector3.UP).normalized()
	return place * CharacterShapes.on_head(place.basis.orthonormalized().transposed() * way, _hat)


## Where someone who pats it from that spot in front of it has their paw: on top of its head if that's low enough, and otherwise as far up on
## its side as an arm gets, which is never longer than an arm.
func pat_spot(from: Vector3) -> Vector3:
	var place := head_place().orthonormalized()
	var top := place.affine_inverse() * head_spot(from)
	var shoulder := place.affine_inverse() * (from + (place.origin - from).slide(Vector3.UP).normalized() * PATS_LEANING + Vector3.UP * PATS_FROM)
	return place * CharacterShapes.on_head(_on_head_in_reach(Transform3D.IDENTITY, shoulder, top.normalized(), PATS_REACH).normalized(), _hat)


## Where its head ends in a direction from its middle, in the world.
func surface_of_head(way: Vector3) -> Vector3: return head_place() * CharacterShapes.on_head(way, "none")


## How far a spot in the world is from it, or below 0 inside: from its head with what it wears there, or from its body.
func distance_to_spot(spot: Vector3) -> float:
	var from := head_place().affine_inverse() * spot
	var far := from.length()
	if far < 0.001: return -1.0
	return minf(far - CharacterShapes.on_head(from / far, _hat).length(), chest_place().origin.distance_to(spot) - BODY_WIDE)


# Every frame

## How fast the part of it that moved most just did so, in m/s, apart from where it stands: hardly at all for whoever only breathes.
## Infinite for whatever has to go on in every frame.
var moves := INF
var _face_before := Vector3.ZERO
var _left_paw_before := Vector3.ZERO
var _right_paw_before := Vector3.ZERO
var _left_foot_before := Vector3.ZERO
var _right_foot_before := Vector3.ZERO

func update(state: State, seconds: float) -> void:
	_time = _time + seconds if state.moment < 0.0 else state.moment / 1000.0 + (_seed % AHEAD)
	emote_seconds += seconds
	var together := _together() if state.time >= 0.0 else null
	if together: emote_seconds = maxf(0.0, (state.time - together.since) / 1000.0)
	_bounce += seconds
	if _floatie and _floatie.visible: _blow_up(seconds)
	if snow.is_there and snow.update(seconds): snow_off.emit()
	_hurt += seconds
	_patted += seconds
	_offered += seconds
	_between += seconds
	_landed += seconds
	_stopped += seconds
	# It starts over on the ground, not in the air
	_under = _under + seconds if state.sinking else 0.0
	var lands := state.grounded and _airborne > SHORT_FALL
	wet.go_on(state.depth, state.grounded, not state.grounded or state.speed > 0.1, state.splashes, lands, state.rain, state.grounded and (emote == &"" or emote == &"sit"), seconds)
	_usual_speed += (state.speed - _usual_speed) * (1.0 - exp(-6.0 * seconds))
	if lands:
		_landed = 0.0
		_fell = smoothstep(JUMPS_LAST, LONG_FALL, _falling)
		_landing.begin(_drops, Rounds.seed_of([_seed, _jumped, "lands"]), state.speed > 0.1, _has_free_paws())
	_get_wet(state, lands, seconds)
	_swims = state.swims
	swimming.stroke = state.outing.number
	swimming.update(state.swims, state.speed, seconds)
	if state.flies: wings.update(state.speed, _rising, _turning, seconds)
	elif wings.flew: wings.rest()
	_falling = 0.0 if state.grounded or state.flies else _falling + seconds
	# Whoever stops flying hasn't jumped, but falls from there
	if state.grounded: _airborne = 0.0
	elif state.flies:
		_airborne = FALLS_AFTER
		_drops = 0.0
	else:
		# One jump looks the same until the landing
		if not _airborne: _take_off(state, seconds)
		_airborne += seconds
		_drops += (maxf(0.0, -_rising) - _drops) * (1.0 - exp(-DROPS_FOLLOWS * seconds))
	if emote and emote in EMOTE_SECONDS and emote_seconds - _pats_longer > EMOTE_SECONDS[emote]: emote = &""
	if _pats_each_other and _offered > PAT_SECONDS and not is_touch(emote): _pats_each_other = false
	is_typing = state.is_typing
	if state.is_typing or _thinking.whole: _thinking.update(seconds, _thinks(state), _seed, _time)

	_head_room = state.ahead
	_feel_about(state, seconds)
	_glance = 0.0
	# Changes are smooth by themselves
	var pace := SHAKES if (not wet.is_dry and shaking() > 0.0) or (snow.is_there and snow.shaking() > 0.0) else (GOES_WITH if _change or _landing.is_on() or _gait.is_valid() or emote == &"dance" or _scoots else FOLLOWS)
	# Strokes have the water in them already
	if state.swims: pace = maxf(pace, STROKES_FOLLOW)
	elif pace < SHAKES: pace *= lerpf(1.0, Wading.FOLLOWS, in_water)
	_pace += (pace - _pace) * (1.0 - exp(-PACE_CHANGES * seconds))
	var share := 1.0 - exp(-_pace * seconds)
	_lags = (1.0 - share) * seconds / share if share else 0.0
	var target := _pose(state, seconds)
	var steps := _gait.is_valid() and not state.floating
	var stands := state.grounded and not state.floating
	# Whoever comes out of the water sets a foot down at once. One that treads on the spot while it shakes itself is no step.
	var stays := not state.floating and (not stands or (state.speed <= 0.1 and shaking() > 0.0))
	_feet.update(stays or (stands and target.left_down), stays or (stands and target.right_down))
	# Whole turns are over at once, and not turned back
	if absf(target.twist - pose.twist) > PI: pose.twist += roundf((target.twist - pose.twist) / TAU) * TAU
	# Looking around is calmer than everything else
	var look_share := share if _change else 1.0 - exp(-LOOKS * seconds)
	if steps: _legs_before.copy_legs(pose)
	var was := pose.squash
	var asks := Springy.of_pose(target.squash) if state.grounded else target.squash
	# Nobody is squished by those who are nice to them
	if is_touch(emote) or is_patted(): asks *= Springy.TOUCHED
	pose.blend(target, share, look_share)
	pose.squash = _springy.go(was, asks + _weight(state), seconds) if _has_moved else target.squash
	_aimed = target
	_aimed_by = share / maxf(1.0 - share, 0.01) / seconds if seconds else 0.0
	_looked_by = look_share / maxf(1.0 - look_share, 0.01) / seconds if seconds else 0.0
	# Feet would slide if they were late
	if steps:
		if _steps_anew:
			_steps_off.legs_between(target, pose)
			_steps_late = 1.0
		if _steps_late > CAUGHT_UP:
			pose.legs_beside(target, _steps_off)
			var left := exp(-STEPS_CATCH_UP * seconds)
			_steps_off.legs_fade(left)
			_steps_late *= left
		else: pose.copy_legs(target)
		_stepped = seconds
	else: _stepped = 0.0
	_steps_anew = not steps
	_ring_goes = 1.0 - exp(-RING_FOLLOWS * seconds) if _has_moved else 1.0
	var climb := Vector2.ZERO
	# The lower someone is the more of them leans along with the slope, or they'd be in it, and feet have to do the rest
	_leans = maxf(CROUCH_LEANS * clampf(_ducks / CROUCH_DUCKS, 0.0, 1.0), smoothstep(0.0, 1.0, _fours)) if _ducks > LEANS_FROM or _fours else 0.0
	if state.grounded and not state.floating:
		var ground := _slope_for(state.ground, _leans).inverse() * state.ground if _leans else state.ground
		climb = (Vector2(-ground.x, -ground.z) / ground.y).limit_length(CLIMBS_MOST)
	if climb != _climb: _climb = climb if climb.is_equal_approx(_climb) or not _has_moved else _climb.lerp(climb, 1.0 - exp(-CLIMBS * seconds))
	_apply()
	_legs_rest = move_toward(_legs_rest, float(not _gait.is_valid()), seconds / LEGS_REST_AFTER)
	if pose.rest >= 0.01: _settle(state.ground)
	elif _leans and state.grounded: _lean_along(state.ground, _leans)
	_find_places()
	# Not the one that has something in it
	if pose.left_head >= 0.01: _touch_head(true, pose.left_head * (1.0 - _left_holds))
	if pose.right_head >= 0.01: _touch_head(false, pose.right_head * (1.0 - _right_holds))
	if _fours: _put_paws_down(state)
	_keep_pace(true, _left_hangs, seconds)
	_keep_pace(false, _right_hangs, seconds)
	_pass_head(true)
	_pass_head(false)
	if maxf(pose.left_reach, pose.right_reach) >= 0.01: _reach(seconds)
	else: _reached_for = reach_for
	if has_lamp or snowing or snacking or fishing or _left_grips or _right_grips: _hold(seconds)
	if _floatie and _floatie.visible:
		_lift_over_ring(true, smoothstep(0.0, 1.0, _ring))
		_lift_over_ring(false, smoothstep(0.0, 1.0, _ring))
	_has_moved = true
	_keep_length(true)
	_keep_length(false)
	_stamp(state)
	var rests := maxf(pose.rest, _fours * FOURS_SHADOW) if state.is_on_ground else 0.0
	if rests > 0.01 or ContactShadow.under_everyone or _shadow.visible: _shadow.show_for(rests, pose.lean, state.ground if state.is_on_ground else Vector3.UP, state.above)
	# Of those far away, tails and ears don't move with every single frame
	_swings += seconds
	if not is_far or _swings >= FAR_SWINGS:
		_swing_tail(state, _swings)
		_swings = 0.0
	if _has_bell: _swing_bell(state, seconds)
	if _cloth: _swing_cloth(state, seconds)
	if _has_back or _is_neck_moved: _turn_back()
	_update_face(state, seconds)
	if not _is_plain: _open_folds(state.grounded and not state.floating, seconds)
	_show_bones()
	if emote or snacking or state.dozes or is_patted() or _hearts or _snores or snow.is_there or snow.root: _float_up(state, seconds)
	_feel_moves(state, seconds)


## Finds out how fast it moves, from where its paws, its feet and its head were the last time, and how fast what hangs from it swings.
func _feel_moves(state: State, seconds: float) -> void:
	# Whoever walks is never calm
	if state.speed > 0.1:
		moves = INF
		return
	var face := _head * FACE_AT
	var left_paw := _chest * _left_hangs.paw
	var right_paw := _chest * _right_hangs.paw
	var left_foot := _hips * (_left_leg * LegJoints.SOLE)
	var right_foot := _hips * (_right_leg * LegJoints.SOLE)
	var most := maxf(maxf(face.distance_squared_to(_face_before), maxf(left_paw.distance_squared_to(_left_paw_before), right_paw.distance_squared_to(_right_paw_before))),
		maxf(left_foot.distance_squared_to(_left_foot_before), right_foot.distance_squared_to(_right_foot_before)))
	_face_before = face
	_left_paw_before = left_paw
	_right_paw_before = right_paw
	_left_foot_before = left_foot
	_right_foot_before = right_foot
	if not seconds or not state.grounded or state.sinking or _change or _landing.is_on() or is_touch(emote) or is_patted() or snow.is_there or shaking() > 0.0 or is_burning():
		moves = INF
		return
	moves = maxf(sqrt(most) / seconds, maxf(_tail.swings() * TAIL_REACHES, _ears.swings() * EARS_REACH))
	if _cloth: moves = maxf(moves, _cloth.swings())
	if _talking > 0.0 or (_hearts and _hearts.is_on()) or (_snores and _snores.is_on()): moves = maxf(moves, FLOATS_UP)


## Hears its feet come down from how high they are, whatever it does with them. Those who sit and lie only move them.
func _stamp(state: State) -> void:
	if not is_heard or not emote or emote == &"sit" or is_lying(emote) or not state.grounded or state.speed > 0.1 or state.floating: _stamping.stand()
	else: _stamping.update(_touches(_left_leg * _left_foot, _stamping.left_down), _touches(_right_leg * _right_foot, _stamping.right_down))


## How high the soles are above what it stands on, by which feet are down.
static var _soles_at: float = GAP + LEG_AT.y - float(CharacterShapes.info.soles) - LegJoints.LENGTH
func _touches(foot: Transform3D, was_down: bool) -> bool:
	var high := minf((_hips * (foot * LegJoints.HEEL)).y, (_hips * (foot * LegJoints.TOES)).y) - _soles_at
	return high < (STAMPS_FROM if was_down else STAMPS_BELOW)


## Whether its feet are heard, or will be soon: when it dances or hops. They have to come down in time, however slowly it moves.
func uses_feet() -> bool: return is_heard and (emote == &"dance" or _stamping.is_going)


## The dance or the hug, while it's at it.
func _together() -> Choreography: return _choreography if emote == &"dance" else (_hug if emote == &"hug" else null)


## Decides on a mood, and on the face for it.
func _feel_about(state: State, seconds: float) -> void:
	var still := state.grounded and state.speed <= 0.1
	var calm := emote == &"" or emote == &"sit" or is_lying(emote)
	var usual := _mood_of(emote) if emote else (&"walk" if state.speed > 0.1 else &"idle")
	if has_guest and still and calm: usual = &"guest"
	var mood := notice.feeling if calm and notice and state.grounded else usual
	if _hurt < HURT_SECONDS: mood = &"hurt"
	elif is_patted() and usual != &"hug": mood = &"patted"
	var together := _together() if mood == emote else null
	if mood != _mood:
		if notice and mood == notice.feeling: _feel(mood, Rounds.seed_of([_seed, notice.about]))
		else: _feel(mood, Rounds.seed_of([_seed, together.seed_] if together else [_seed, mood, _now()]))
	else: _mood_time += seconds
	# What they do together began at the same moment for everyone, also for those who came later
	if together: _mood_time = emote_seconds
	# And what they look at has been going on for as long as it has
	elif notice and mood == notice.feeling:
		if notice.about != _mood_about: _feel(mood, Rounds.seed_of([_seed, notice.about]))
		_mood_about = notice.about
		_mood_time = notice.time
	if Expressions.is_ongoing(mood): _beat = _expressions.at(mood, _seed, _time)
	else: _beat = _expressions.at(mood, _mood_seed, _mood_time)


## Starts on a mood, also when it's the one it is in already.
func _feel(mood: StringName, seed_: int) -> void:
	_mood = mood
	_mood_time = 0.0
	_mood_seed = seed_


# How whoever types can think about what to say, unless there's something else to do: with both paws, with the one that's free, or with none
func _thinks(state: State) -> StringName:
	var is_calm := state.is_typing and state.grounded and state.speed <= 0.1 and not state.sinking and not is_burning() and not is_patted()
	if not is_calm or shaking() > 0.0 or snow.shaking() > 0.0: return &""
	if emote and emote != &"sit": return emote if emote in Thinking.WAYS else &""
	var has_left := has_lamp
	var has_right := false
	for one: Doing in [snowing, snacking, fishing]:
		if not one: continue
		if one.eats: return &""
		has_left = has_left or one.has_left
		has_right = has_right or one.has_right
	var is_seated := emote == &"sit"
	if state.floating: return &"swim still" if has_guest or has_left or has_right else &"swim"
	if has_guest or (has_left and has_right) or state.place in ROUGH: return &"sit still" if is_seated else &"idle still"
	if has_left: return &"sit right" if is_seated else &"idle right"
	if has_right: return &"sit left" if is_seated else &"idle left"
	return &"sit" if is_seated else &"idle"


# What it dozes or wakes up with, if there's nothing else to do: a set of `Dozing`, or `LIES_THERE` for whoever only closes its eyes
func _doze(state: State, action: StringName, is_free: bool, seconds: float) -> StringName:
	if not _dozing: _dozing = Dozing.new()
	if state.dozes: _dozing.sleep(state.dozed)
	elif _dozing.is_dozing(): _dozing.wake(_now())
	else: _dozing.awake += seconds
	var lies := is_lying(action)
	var is_calm := is_free and (action == &"idle" or action == &"sit" or (lies and state.dozes)) and not is_patted() and not is_burning() and not state.is_typing and not state.floating
	if not _dozing.is_dozing():
		var goes_on := is_calm and not notice and _dozing.is_waking(_takes.style if _way_name in WAKING else 0)
		if not goes_on:
			_dozing = null
			return &""
		return &"wake" if action == &"idle" else &"wake sit"
	if not is_calm: return &""
	if lies: return LIES_THERE
	if state.place == &"spring": return &"doze spring" if action == &"idle" else &"doze springSit"
	return &"doze" if action == &"idle" else &"doze sit"


# What it waits with, if that's all it does
func _waits(state: State) -> StringName:
	for one: Doing in [fishing, snacking, snowing]: if one: return one.waits()
	return &"lamp" if has_lamp and state.place in LAMP_PLACES else &""


# From here on it's in the air, whether it jumped or there's nothing below it anymore. The foot that's ahead stays that.
func _take_off(state: State, seconds: float) -> void:
	_jumped = _now()
	_jumps = Airs.leap(look.species, _usual_speed, RUNNING)
	_leads = 1 if pose.left_leg <= pose.right_leg else -1
	var rises := (position.y + pose.hop - _height_before) / seconds if seconds else 0.0
	_pushes = clampf(rises, 0.0, PUSHES_MOST) if rises > PUSHES_FROM and rises < LEAPS_FASTER and not state.sinking else 0.0
	if _pushes: _rises = rises
	_drops = 0.0
	_landing.stop()


# The way it does what it does, the faces that come with it, and what that is, as that's the same for a long time
var _take: Callable
var _take_faces: Array = []
var _take_of := &""
var _take_style := -1

func _pose(state: State, seconds: float) -> Joints:
	var speed := state.speed
	# What it was up to in the last frame is still needed if that changes now
	var to := _other_target.reset()
	_other_target = _target
	_target = to
	to.squash = sin(_time * 2.2) * 0.012

	Arms.is_back_free = not _has_back and not _wears_ring()
	var walking := state.grounded and speed > 0.1
	var low := _how_low(state)
	var gait := Sneaks.action_of(low, true) if low else (&"run" if speed > RUNNING else &"walk")
	# Dancing and waving wait for a pat, and go on after it
	var still := state.grounded and not walking
	var does := &"" if _bows() and still and _is_up(emote) else emote
	var action := does
	if not action: action = gait if walking else ((Sneaks.action_of(low, false) if low else &"idle") if state.grounded else _in_the_air(state))
	_get_on_paws(state, action, seconds)
	if action != &"jump": _pushes = 0.0
	# What it does there, by where that is. Whoever has something in its paws only does what goes with that.
	var busy := fishing != null or snacking != null or snowing != null
	var set_name := action if action != &"jump" else _jumps
	var sleeps := _doze(state, action, still and not busy, seconds) if state.dozes or _dozing else &""
	var waits := _waits(state) if (busy or has_lamp) and not sleeps and (action == &"idle" or action == &"sit") else &""
	if sleeps and sleeps != LIES_THERE: set_name = sleeps
	elif waits: set_name = Waiting.STANDING[waits] if action == &"idle" else Waiting.SITTING[waits]
	elif not busy and state.place:
		if action == &"idle": set_name = Fidgets.standing(state.place)
		elif action == &"sit": set_name = Fidgets.sitting(state.place)
		elif walking and not does and not low and state.place in BAD_WEATHER: set_name = StringName(gait + " " + state.place)
	if set_name == &"walk" or set_name == &"run": set_name = Gaits.of(set_name, look.species)
	var style := 0
	var side := 1
	if action == &"dance" and _choreography:
		_choreography.at(emote_seconds)
		style = _choreography.style
		side = _choreography.side
	elif action == &"hug" and _hug: style = _hug.seed_ % (Poses.POSES[&"hug"] as Array).size()
	else:
		if not does and (walking or action == &"fly" or action == &"soar"): _takes.go(set_name, state.outing)
		else: _takes.update(set_name, _seed, _time, _dozing.woke_at if sleeps else (count if does else _jumped))
		style = _takes.style
		side = _takes.side if action != &"jump" or _jumps == &"jump" else _leads
	# Pats with the paw on that side, and does what takes only one with the one that's free
	if action == &"pat":
		side = _pat_side if _pat_side else 1
	elif has_lamp and (action in Emotes.SETS or action == &"idle" or action == &"sit" or walking): side = 1
	# With the paw that's free, as everything but a lamp is in the right one
	elif waits: side = -1
	var is_calm := action == &"idle" or action == &"sit" or action == &"crouch" or action == &"fours"
	# Whoever swims has all paws in the water
	if is_calm and not sleeps:
		# Nor does it join in halfway through something afterwards, which paws would have to rush to: it waits for the next
		var began := _time - _takes.since
		var has_paw_out := _action == &"pat" and maxf(pose.left_reach, pose.right_reach) > Change.IS_OUT
		if notice or (in_water > 0.5 and state.place != &"spring") or (busy and not waits) or state.is_typing or (state.floating and not does) or has_paw_out:
			style = 0
			_missed = began
		elif absf(began - _missed) < SAME_TAKE: style = 0
	if set_name != _take_of or style != _take_style:
		_take = Poses.ways_of(set_name)[style]
		_take_faces = Fidgets.faces_of(_take)
		_take_of = set_name
		_take_style = style
	var take := _take
	if _take_faces and is_calm and _mood == action:
		var its := Fidgets.face_at(_take_faces, _takes.since)
		if its: _beat = its
	if state.is_typing and _thinking.is_on() and is_calm: _beat = _thinking.face()
	if sleeps: _beat = _dozing.face(style, sleeps == LIES_THERE, take in Dozing.SNORING, _seed, _time)
	if state.swims and swimming.is_tired(): _beat = swimming.face()
	to.look_turn = _beat.turn
	to.look_tilt = _beat.tilt
	to.look_nod = _beat.nod
	if is_lying(does): to.tail_roll = sin(_time * 1.7) * 0.16
	# Emotes move the tail themselves, and those who dance together do so in sync
	elif not walking and (not does or does == &"sit") and not (sleeps and _dozing.is_dozing()): _takes.wag(&"guest" if has_guest else (&"sit" if emote == &"sit" else &"idle"), to, _seed, _time, _time)
	if _hurt < HURT_SECONDS: to.tail_puff = 1.0 - _hurt / HURT_SECONDS
	# Whatever it does, that fire has to go out
	if is_burning(): to.tail_shake = 0.26
	elif _hurt < HURT_SECONDS: to.tail_shake = 0.08
	if walking:
		_stride += seconds * Stride.pace(speed) * lerpf(1.0, Wading.STEPS, in_water)
		# Steps don't get tiny in the few frames until it stands
		var effort := minf(1.0, maxf(speed, _usual_speed * KEEPS_STEPS) / RUN_SPEED)
		_takes.wag(&"walk" if low else gait, to, _seed, _time, _stride, effort)
		_walk(take, to, state.outing, effort, seconds)
	else:
		# Every stop makes the next walk start with either foot
		_stride = 0.0 if side > 0 else PI
		# And whoever comes down does so onto the foot that's ahead
		if action == &"jump": _stride -= LANDS_AHEAD
		if _gait.is_valid():
			_gait = Callable()
			_gait_changes = 0.0
			_stopped = 0.0
			_stopped_from = minf(1.0, _usual_speed / RUN_SPEED)
		if set_name == sleeps: take.call(to, _time, minf(_dozing.dozed, LONG_ASLEEP) if _dozing.is_dozing() else _dozing.awake)
		elif action == &"jump": take.call(to, _airborne, clampf(_rises / Airs.RISES, -1.0, 1.0))
		elif not does: take.call(to, _takes.since if is_calm else _time, 0.0)
	if does and set_name != sleeps: Poses.perform(take, to, _takes.since if does == &"sit" else (_choreography.time if does == &"dance" and _choreography else emote_seconds), is_far)
	if sleeps == LIES_THERE: Dozing.breathe(to, _time, Dozing.lies(_dozing.dozed))
	if sleeps: _dozing.dream(to, sleeps == LIES_THERE, _seed, _time)
	if does == &"sit" and state.dangling: Poses.dangle(to, _time)
	var scoots := Scoots.push(_turns) if state.grounded and not state.floating and (does == &"sit" or is_lying(does)) else 0.0
	_scoots += (scoots - _scoots) * (1.0 - exp(-SCOOTS_BEGIN * seconds))
	if _scoots < 0.001: _scoots = 0.0
	elif scoots:
		if does == &"sit": Scoots.sit(to, _turns * side, _scoots)
		else: Scoots.lie(to, _turns * side, rotation.y * side, _scoots)
	if does == &"pat":
		if _pats_longer: to.right_reach = Poses.reach_at(emote_seconds - _pats_longer)
		_pat_steps = move_toward(_pat_steps, _pat_steps_to + _pat_closer, Pats.STEPS_AT * seconds)
		if _pats_well: Pats.give(to, _pat_way * side, to.right_reach, _pat_steps, _pat_further, _pat_over)
		# Down to those who sit or lie
		var down := clampf(EASY_REACH - (reach_for.y - position.y), 0.0, 0.5) if not _pats_well else 0.0
		to.sway += down * 0.9 * to.right_reach
		to.chest_sway += down * 1.1 * to.right_reach
		to.tilt += down * 0.6 * to.right_reach
	if not does and still and absf(_turning) > 0.4: Poses.shuffle(to, _time, _turning, minf(absf(_turning) / 2.0 - 0.2, 1.0))
	if walking:
		# Into the curve, with its head first
		var into := clampf(_turning * speed * BANKS, -BANKS_MOST, BANKS_MOST)
		to.sway -= into
		to.chest_sway -= into * 0.5
		to.tilt += into * 0.9
		to.look_turn += clampf(_turning * LOOKS_AHEAD, -LOOKS_AHEAD_MOST, LOOKS_AHEAD_MOST)
	elif still and not does and _stopped < Poses.SETTLES and not state.floating: Poses.settle(to, _stopped, _stopped_from)
	# Into it to get going, and back to stop
	if not does and state.grounded: to.lean += clampf((speed - _usual_speed) * 0.05, -0.24, 0.12)
	var is_wet := smoothstep(ANKLE_DEEP, KNEE_DEEP, state.depth)
	if is_burning(): Poses.flail(to, _time, state.grounded and not walking)
	if _wears_ring(): Poses.arms_over_ring(to, state.floating and not does, _time, speed, walking and not state.floating)
	if state.floating and does == &"pat" and _pats_well: Poses.kick(to, _time, 0.0)
	elif state.swims: swimming.paddle(to)
	elif state.floating and does != &"sit": Poses.swim(to, _time, speed)
	if in_water and not does and state.grounded and not state.floating and not is_burning():
		if walking: Wading.walk(to, in_water, _time, _stride, minf(1.0, speed / RUN_SPEED), _has_free_paws())
		else: Wading.stand(to, in_water, _time, _has_free_paws() and not _thinking.is_on())
	if is_wet and not does and state.grounded and _landed < Poses.PLUNGES: Poses.plunge(to, _landed, _fell, is_wet, state.floating)
	if state.sinking: Poses.struggle(to, _under)
	if not wet.is_dry and wet.is_dripping() and _shakes(): wet.shake_off(to, not still or does == &"sit")
	var free := still and not does and not state.floating
	if fishing: fishing.play(to, free)
	if snacking: snacking.play(to, free)
	if snowing: snowing.play(to, free)
	if snow.is_there: snow.flinch(to, still and not is_lying(does))
	if side < 0 and not walking: to.mirror()
	if has_lamp and does in FREE_ARMS: Poses.arm_out(to)
	elif has_lamp and (action == &"idle" or action == &"sit"): Poses.rest_left_arm(to)
	# Everything else is in the right one
	if waits and waits != &"lamp": Poses.rest_right_arm(to)
	if _beat.scratch and not is_lying(does): Poses.scratch(to, _time)
	# Cheek to cheek, with their faces to whoever is looking
	if _thinking.whole: _thinking.play(to)
	if does == &"hug":
		to.surge += _hug_steps
		if _hugs_glasses: Poses.beside_glasses(to)
		else: to.look_turn = clampf(sin(state.view - rotation.y) * 2.0, -1.0, 1.0) * 0.6
	# Without a start, whatever else changes in that moment
	var before := Vector4(to.chest_twist, to.look_turn, to.look_nod, to.chest_lean)
	var attends := notice and state.grounded and (not does or does == &"sit")
	if attends: _attend(to, still)
	if attends or _turned_to:
		_turned_to += (Vector4(to.chest_twist, to.look_turn, to.look_nod, to.chest_lean) - before - _turned_to) * (1.0 - exp(-TURNS_TO * seconds))
		if not attends and _turned_to.length_squared() < TURNED_BACK: _turned_to = Vector4.ZERO
		to.chest_twist = before.x + _turned_to.x
		to.look_turn = before.y + _turned_to.y
		to.look_nod = before.z + _turned_to.z
		to.chest_lean = before.w + _turned_to.w
	if attends: _react(to, still, state.time)
	var enjoys := _bows() and still
	# Whoever pats them back keeps its head at that paw until its own one comes up
	var bows := minf(_bowed, Pats.BOWS_BACK * (1.0 - maxf(to.left_reach, to.right_reach))) if _pats_each_other and still and _offered < PAT_SECONDS else float(enjoys)
	_bowed = move_toward(_bowed, bows, seconds / Pats.BOWS_FOR)
	_bows_far = move_toward(_bows_far, float(not is_between_two()), seconds / Pats.BOWS_FOR)
	if _bowed and can_bow():
		Pats.bow(to, _patted_from, _time, emote == &"sit", smoothstep(0.0, 1.0, _bowed), smoothstep(0.0, 1.0, _bows_far))
		if _wears_ring(): Poses.arms_over_ring(to, false, _time, 0.0)
	elif _bowed: Poses.enjoy(to, _time, _patted_from, smoothstep(0.0, 1.0, _bowed))
	if state.flies and not does: wings.steer(to, _time)
	if _began:
		_began = false
		_way_name = &""
	var now_in := int(state.floating) + int(state.sinking) * 2 + int(_wears_ring()) * 4 + int(has_lamp) * 8 + int(busy) * 16 + int(attends) * 32 + int(walking and does != &"") * 64 + int(state.swims) * 128
	if set_name != _way_name or style != _way_style or side != _way_side:
		# From one way to walk into another it just goes on, see `_walk`
		if not walking or _action not in Change.WALKS or does: _change = Change.new(pose, _action, action, _speed(), _lags)
		if _change and state.floating: _change.steps_home = false
		_action = action
		_way_name = set_name
		_way_style = style
		_way_side = side
	elif now_in != _is_in:
		_change = Change.new(pose, action, action, _speed(), _lags, true)
		_change.is_about_water = (now_in ^ _is_in) & IS_IN_WATER != 0
	_is_in = now_in
	if not _change:
		# However often it rolled over
		to.roll += floorf((pose.roll - to.roll) / TAU + 0.5) * TAU
		_catch_itself(to, does, walking, 1.0 - is_wet, state.ground, seconds)
		if _head_room < INF and not does: _keep_head_back(to, _head_room)
		return to
	var next := _change.update(to, seconds)
	# Feet that walk stay where they step, whatever the rest of it does
	if walking and _change.adapts and not state.floating and not _change.is_about_water: next.copy_legs(to)
	# Their beat goes on in any case, and each step is heard
	if walking:
		next.left_down = to.left_down
		next.right_down = to.right_down
	if _change.progress >= 1.0: _change = null
	_catch_itself(next, does, walking, 1.0 - is_wet, state.ground, seconds)
	if _head_room < INF and not does: _keep_head_back(next, _head_room)
	return next


# Whatever it gets into meanwhile, landing comes first
func _catch_itself(to: Joints, does: StringName, walking: bool, dry: float, ground: Vector3, seconds: float) -> void:
	if not _landing.is_on(): return
	if does or dry <= 0.0: _landing.stop()
	else: _landing.play(to, seconds, walking, dry, ground)


# Falls into the water, or is only in there
func _get_wet(state: State, lands: bool, seconds: float) -> void:
	in_water += (Wading.how_much(state.depth) - in_water) * (1.0 - exp(-Wading.COMES * seconds))
	if in_water < 0.001: in_water = 0.0
	var is_in := state.depth > ANKLE_DEEP
	# Whoever got further down than anyone falls in that time was put there
	var fell := clampf(_was_high - position.y, 0.0, _drops * seconds * FALLS_FURTHER)
	if is_in and not _was_in and (lands or not state.grounded) and not state.flies and not state.sinking:
		_plunge.begin(minf(state.depth, fell), _drops, _wears_ring() or state.is_deep)
	elif not is_in or is_lying(emote): _plunge.stop()
	else: _plunge.update(fell if (lands or not state.grounded) and not state.sinking else 0.0, seconds)
	_was_in = is_in
	_was_high = position.y


## Whether it's in the air or only just landed, as bending over can put its head into something then.
func is_jumping() -> bool: return _airborne > 0.0 or _landing.is_on()


## How fast it turns around, against how fast it does that out of the water.
func turns_at() -> float: return lerpf(1.0, Wading.TURNS, in_water)


# Whoever jumps right in front of something doesn't put their head into it
func _keep_head_back(to: Joints, room: float) -> void:
	var gets := sin(to.lean) * CHEST_HIGH + sin(to.lean + to.chest_lean) * HEAD_HIGHER
	if gets <= room: return
	var share := maxf(0.0, room) / gets
	to.lean *= share
	to.chest_lean *= share
	to.nod *= share


func _has_free_paws() -> bool: return not (has_lamp or snacking or fishing or snowing or _wears_ring())


## How fast each joint goes right now, in radians or metres a second.
func _speed() -> Joints:
	if not _aimed: return null
	var speed := Joints.new().speed_of(pose, _aimed, _aimed_by, _looked_by)
	if _stepped: speed.copy_legs(_legs_speed.legs_going(_legs_before, pose, _stepped))
	return speed


## A moment of a walk or run. When someone changes how they do that, it's both ways for a while, more and more the new one: all of them
## have the same steps. Changes the pose.
func _walk(take: Callable, to: Joints, outing: Outing, effort: float, seconds: float) -> void:
	if take != _gait:
		if _gait.is_valid():
			# Whatever is in between two of them right now is lost, so feet get there from where they are
			if _gait_changes: _steps_anew = true
			# Someone who sneaked and runs off is a walker for a few frames, and still closer to how they were before
			if _gait_changes < STILL_BEFORE:
				_gait_before = _gait
				_gait_changes = 1.0
			# Nobody has to notice what only changes for a change
			_gait_seconds = GAIT_CHANGES_ON_THE_WAY if outing != _gait_outing and outing.goes_on else GAIT_CHANGES
		_gait = take
	_gait_outing = outing
	if _gait_changes: _gait_pose.copy(to)
	take.call(to, _stride, effort)
	if not _gait_changes: return
	_gait_before.call(_gait_pose, _stride, effort)
	var share := smoothstep(0.0, 1.0, _gait_changes)
	to.blend(_gait_pose, share, share)
	_gait_changes = maxf(0.0, _gait_changes - seconds / _gait_seconds)


## What it does in the air.
func _in_the_air(state: State) -> StringName:
	if state.flies: return wings.action
	# Feet first in the end
	return &"fall" if _airborne > FALLS_AFTER and state.above > FALLS_LANDS else &"jump"


## Turns to what has its attention, as far as what it does allows, and is happy with whom it's about.
func _attend(to: Joints, still: bool) -> void:
	var hands := snacking != null and snacking.hands
	var eats := snacking != null and snacking.eats
	var way := way_to(notice.at)
	var eyes := head_place().origin
	var down := atan2(eyes.y - notice.at.y, Vector2(notice.at.x - eyes.x, notice.at.z - eyes.z).length())
	if absf(way) < LOOK_BEHIND:
		# Whoever has something in its paws only turns its head
		var free := still and ((not snacking and not fishing) or hands)
		var most := LOOK_HANDS_MOST if hands else LOOK_CHEST_MOST
		var body := clampf(way * (LOOK_HANDS if hands else LOOK_CHEST), -most, most) if free else 0.0
		var left := way - body - to.twist - to.chest_twist
		var turned := clampf(left, -LOOK_HEAD, LOOK_HEAD)
		var much := LOOK_EATING if eats else 1.0
		to.chest_twist += body
		to.look_turn += (turned - to.look_turn) * much
		to.look_nod += (clampf(down, -LOOK_UP, LOOK_DOWN) - to.look_nod) * much
		if still and not eats: to.chest_lean -= clampf((-down - LOOK_UP) * LOOK_BACK, 0.0, LOOK_BACK_MOST)
		_glance = left - turned
	if still and notice.feeling in LEANING: to.chest_lean += LOOK_LEAN


## What it does about it.
func _react(to: Joints, still: bool, state_time: float) -> void:
	var paws_free := not snacking and not fishing and not has_lamp
	var eats := snacking != null and snacking.eats
	var eyes := head_place().origin
	var way := Vector2(way_to(notice.at), atan2(notice.at.y - eyes.y, Vector2(notice.at.x - eyes.x, notice.at.z - eyes.z).length()))
	var beat := Choreography.beat_at(state_time / 1000.0) if state_time >= 0.0 else -1.0
	if notice.manner and still: Reactions.play(notice.manner, to, notice.time, notice.lasts, way, to.rest == 0.0, paws_free, beat)
	if notice.joy and still and not eats: Poses.rejoice(to, notice.time, notice.joy, to.rest == 0.0, paws_free)


static func _turned(x: float, y: float, z: float) -> Quaternion:
	return Quaternion(Basis.from_euler(Vector3(x, y, z), EULER_ORDER_XYZ))


## How much its own weight squashes it right now, whatever it does. Water has nothing hard about it.
func _weight(state: State) -> float:
	if pose.rest >= 1.0 or state.sinking or is_lying(emote): return 0.0
	if state.floating: return _plunge.squash()
	var much := (Springy.push(_airborne) if _pushes else 0.0) + _plunge.squash()
	if state.grounded:
		much += Springy.landing(_landed, _fell) * (1.0 - smoothstep(ANKLE_DEEP, KNEE_DEEP, state.depth))
		much += Springy.effort(state.speed - _usual_speed, _turning)
	return much * (1.0 - pose.rest)


## How much taller it is than usual, in metres, for what's above its head.
func grows() -> float: return maxf(0.0, _hips_size.y - 1.0 - GROWS_UNSEEN) * HEAD_AT.y


func _apply() -> void:
	# While it pushes off, all of it is still down there, and ducked
	var push := Poses.push(_airborne, DUCKS_FOR) * (1.0 - pose.rest) if _pushes else 0.0
	# Whoever crouches is there already
	push *= 1.0 - clampf(_ducks / CROUCH_DUCKS, 0.0, 1.0) * CROUCH_PUSHES
	var bends := push * minf(1.0, _head_room / BENDS_NEED)
	_hips_turn = _turned(pose.lean + bends * DUCKS_BENT.x, pose.twist + pose.roll, pose.sway)
	var behind := _pushes * _airborne * exp(-_airborne / PUSHES_FOR) if _pushes else 0.0
	var squash := Springy.gives(pose.squash + sin(_bounce * 22.0) * 0.05 * exp(-_bounce * 7.0))
	_hips_size = Springy.size_of(squash)
	_head_size = Springy.size_of(squash * Springy.HEAD)
	# Squashed from its soles up, which stay where they are
	var climbs := not is_far and _climb.length_squared() > CLIMBS_FROM * CLIMBS_FROM
	var ducks := push * DUCKS + _plunge.low() + (_climb.length() * lerpf(CLIMBS_LOW, -CROUCH_RISES, _leans) if climbs else 0.0)
	_hips.origin = Vector3(pose.shift, GAP + pose.hop + _plunge.above() - behind + (pose.rise - ducks) * _planting() + (HIPS_AT.y - float(CharacterShapes.info.soles)) * (1.0 + squash), pose.surge)
	_chest_turn = _turned(pose.chest_lean + bends * DUCKS_BENT.y, pose.chest_twist, pose.chest_sway)
	_head.origin = NECK + Vector3(pose.head_shift, 0.0, pose.head_ahead)
	_head_turn = _turned(pose.nod + pose.look_nod + bends * DUCKS_BENT.z, pose.head_turn + pose.look_turn, pose.tilt + pose.look_tilt)
	if maxf(pose.left_head, pose.right_head) >= 0.01: _lean_into_paw()
	_left_turn = _turned(pose.left_arm_swing, 0.0, pose.left_arm)
	_right_turn = _turned(pose.right_arm_swing, 0.0, -pose.right_arm)
	_left_at = LEFT_SHOULDER
	_right_at = RIGHT_SHOULDER
	_left_longer = pose.stretch
	_right_longer = pose.stretch
	_left_bend = Vector3.ZERO
	_right_bend = Vector3.ZERO
	if pose.raised_stretch:
		_left_longer += pose.raised_stretch * smoothstep(ARM_UP.x, ARM_UP.y, -cos(pose.left_arm) * cos(pose.left_arm_swing))
		_right_longer += pose.raised_stretch * smoothstep(ARM_UP.x, ARM_UP.y, -cos(pose.right_arm) * cos(pose.right_arm_swing))
	_hang(true, _left_hangs, pose.left_elbow, pose.left_elbow_way)
	_hang(false, _right_hangs, pose.right_elbow, pose.right_elbow_way)
	var stands := _planting()
	var up := Vector3.UP.lerp(_hips_turn.inverse() * Vector3.UP, stands)
	# Its hips go up and down by that whatever its size is, and legs, which have that size, make up for just as much
	var rise := (pose.rise - ducks - (pose.hop * squash if _gait.is_valid() else 0.0)) / (1.0 + squash)
	var left_lift := pose.left_lift - rise * stands
	var right_lift := pose.right_lift - rise * stands
	var left_swing := _cloth.holds_back(pose.left_leg, pose.left_leg_out, 1.0 - stands) if _cloth else pose.left_leg
	var right_swing := _cloth.holds_back(pose.right_leg, pose.right_leg_out, 1.0 - stands) if _cloth else pose.right_leg
	_left_leg = _leg(1.0, left_swing, pose.left_leg_out, pose.left_leg_turn, left_lift)
	_right_leg = _leg(-1.0, right_swing, pose.right_leg_out, pose.right_leg_turn, right_lift)
	_left_foot = LegJoints.foot(1.0, up * _left_leg.basis * left_lift, pose.left_toes, pose.left_knee, pose.left_leg_out, stands)
	_right_foot = LegJoints.foot(-1.0, up * _right_leg.basis * right_lift, pose.right_toes, pose.right_knee, pose.right_leg_out, stands)
	if climbs and stands > 0.01:
		_climb_with(true, up, left_lift, stands)
		_climb_with(false, up, right_lift, stands)
	if _floatie and _floatie.visible: _ring_up += (RING_RISES * smoothstep(LEGS_PUSH.x, LEGS_PUSH.y, -minf(pose.left_leg, pose.right_leg)) - _ring_up) * _ring_goes


## Puts a foot on a slope as it is on level ground: as far above it, and as flat on it.
func _climb_with(is_left: bool, up: Vector3, lift: float, stands: float) -> void:
	var side := 1.0 if is_left else -1.0
	var toes := pose.left_toes if is_left else pose.right_toes
	var knee := pose.left_knee if is_left else pose.right_knee
	var out := pose.left_leg_out if is_left else pose.right_leg_out
	var hips := Transform3D(Basis(_hips_turn) * Basis.from_scale(_hips_size), _hips.origin)
	var leg := hips * (_left_leg if is_left else _right_leg)
	var foot := _left_foot if is_left else _right_foot
	var above := minf((leg * (foot * LegJoints.TOES)).y, (leg * (foot * LegJoints.HEEL)).y)
	toes += atan(_climb.y) * SOLES_CLIMB * stands
	foot = LegJoints.foot(side, up * _left_leg.basis * lift if is_left else up * _right_leg.basis * lift, toes, knee, out, stands)
	var on_toes := leg * (foot * LegJoints.TOES)
	var on_heel := leg * (foot * LegJoints.HEEL)
	lift += (above - minf(on_toes.y - _climb.dot(Vector2(on_toes.x, on_toes.z)), on_heel.y - _climb.dot(Vector2(on_heel.x, on_heel.z)))) * stands
	leg = _leg(side, pose.left_leg if is_left else pose.right_leg, out, pose.left_leg_turn if is_left else pose.right_leg_turn, lift)
	foot = LegJoints.foot(side, up * leg.basis * lift, toes, knee, out, stands)
	if is_left:
		_left_leg = leg
		_left_foot = foot
	else:
		_right_leg = leg
		_right_foot = foot


## Folds an arm at its elbow or lets it hang straight, beside the body. What that takes stays the same while hardly anything about it
## changes, as with everyone who only stands or sits there.
func _hang(is_left: bool, was: Hanging, far: float, way: float) -> void:
	var turn := _left_turn if is_left else _right_turn
	var longer := _left_longer if is_left else _right_longer
	var same := SAME_FAR if is_far else SAME
	var alike := 1.0 - same * same / 8.0
	if turn.dot(was.turn) >= alike and _chest_turn.dot(was.chest) >= alike and absf(far - was.far) + absf(way - was.way) + absf(longer - was.longer) <= same and (far == 0.0) == (was.far == 0.0):
		if is_left:
			_left_turn = turn * was.straight
			_left_longer = was.gets
			_left_bend = was.bend
		else:
			_right_turn = turn * was.straight
			_right_longer = was.gets
			_right_bend = was.bend
		return
	# An arm that only begins to fold still hangs beside the body as a straight one does
	if absf(far) < HANGS_UNTIL:
		var hung := turn.slerp(_hung(turn, _left_at if is_left else _right_at, longer), 1.0 - absf(far) / HANGS_UNTIL)
		if is_left: _left_turn = hung
		else: _right_turn = hung
	if far: _fold(is_left, far, way)
	was.turn = turn
	was.chest = _chest_turn
	was.far = far
	was.way = way
	was.longer = longer
	was.straight = turn.inverse() * (_left_turn if is_left else _right_turn)
	was.gets = _left_longer if is_left else _right_longer
	was.bend = _left_bend if is_left else _right_bend


## No paw gets further than an arm can swing, as it would be in front of the body in one moment and behind it in the next. What's too far
## for that is done bit by bit, around its own side.
func _keep_pace(is_left: bool, was: Hanging, seconds: float) -> void:
	var shoulder := _left_at if is_left else _right_at
	var turn := _left_turn if is_left else _right_turn
	var down := turn * Vector3.DOWN
	var paw := shoulder + down * ARM_LENGTH * (1.0 + (_left_longer if is_left else _right_longer))
	var before := was.paw
	was.paw = paw
	var most := ARM_SPEED * seconds
	var left := paw.distance_to(before)
	if is_far or left <= most or not before.is_finite(): return
	var side := 1.0 if is_left else -1.0
	var from := _around_middle(before, side)
	var way := _around_middle(paw, side) - from
	var share := minf(1.0, most / Vector3(way.x * (from.y + way.y / 2.0), way.y, way.z).length())
	var now := from + way * share
	was.paw = Vector3(sin(now.x) * now.y * side, now.z, cos(now.x) * now.y)
	var arm := (was.paw - shoulder).limit_length(ARM_LONGEST)
	var turned := Quaternion(down, arm.normalized()) * turn
	var own := turn * (_left_bend if is_left else _right_bend)
	var bend := turned.inverse() * own.lerp(_hanging(is_left, arm), minf(1.0, (left - most) / ELBOW_FOLLOWS))
	if is_left:
		_left_turn = turned
		_left_longer = arm.length() / ARM_LENGTH - 1.0
		_left_bend = bend
	else:
		_right_turn = turned
		_right_longer = arm.length() / ARM_LENGTH - 1.0
		_right_bend = bend


## Where something is around the middle of the body: how far to its own side from straight ahead in radians, which goes on behind the back,
## how far away, and how high.
static func _around_middle(spot: Vector3, side: float) -> Vector3:
	var around := atan2(spot.x * side, spot.z)
	return Vector3(around + TAU if around < -PI / 2.0 else around, Vector2(spot.x, spot.z).length(), spot.y)


## What an arm was told, and what that made of it. `paw` is where it ended in the last frame, seen from the chest.
class Hanging:
	var paw := Vector3.INF
	var turn := Quaternion.IDENTITY
	var chest := Quaternion.IDENTITY
	var far := INF
	var way := 0.0
	var longer := 0.0
	var straight := Quaternion.IDENTITY
	var gets := 0.0
	var bend := Vector3.ZERO


## Folds an arm at its elbow, `far` in radians: its upper part stays where it is, and what's below it goes `way`, as in `Joints`. Only if
## that would hang down from there, the upper part goes along, and a paw never gets into the body.
func _fold(is_left: bool, far: float, way: float) -> void:
	var length := minf(ARM_LONGEST, ARM_LENGTH * (1.0 + (_left_longer if is_left else _right_longer)) * (1.0 + ELBOW_LONGER * (1.0 - cos(far))))
	var to := Vector3(sin(way) if is_left else -sin(way), 0.0, cos(way))
	var turn := _left_turn if is_left else _right_turn
	var lower := Vector3.DOWN * cos(far) + to * sin(far)
	var upper := Vector3.DOWN
	# Which way is down for this arm, as only heights matter here
	var down := turn.inverse() * Vector3.DOWN
	var least := asin(clampf(down.dot(lower), -1.0, 1.0)) - ELBOW_DROPS
	var sinks := 0.0
	# A fold to the front takes more than that much to go down by it
	for time in SINK_TRIES:
		var lacks := least - asin(clampf(down.dot(upper), -1.0, 1.0))
		if lacks <= 0.0: break
		sinks = minf(sinks + lacks, absf(far))
		upper = Vector3.DOWN * cos(sinks) + to * sin(sinks) * signf(far)
	var elbow := upper * (length - WRIST_TO_PAW) / 2.0
	var paw := elbow + lower * (length + WRIST_TO_PAW) / 2.0
	var shoulder := _left_at if is_left else _right_at
	paw = turn.inverse() * (_beside_cloth(shoulder, shoulder + turn * paw, lerpf(PAW_HANGS, PAW_BESIDE, minf(absf(far) / FOLDED, 1.0)), length * cos(minf(absf(far), KEEPS_BENT) / 2.0)) - shoulder)
	# Everything else goes by the straight line from the shoulder to the paw, and by how far the arm is off it
	var straight := Quaternion(Vector3.DOWN, paw.normalized())
	var bend := (straight.inverse() * elbow - Vector3.DOWN * (paw.length() - WRIST_TO_PAW) / 2.0) * ELBOW_SHARE
	var longer := paw.length() / ARM_LENGTH - 1.0
	if is_left:
		_left_turn *= straight
		_left_longer = longer
		_left_bend = bend
	else:
		_right_turn *= straight
		_right_longer = longer
		_right_bend = bend


## Turns a straight arm away from the body, if its paw would hang in there.
func _hung(turn: Quaternion, shoulder: Vector3, longer: float) -> Quaternion:
	var length := ARM_LENGTH * (1.0 + longer)
	# It keeps its length, so it isn't quite there after the first turn
	for time in HANG_TRIES:
		var to_paw := turn * Vector3.DOWN * length
		var paw := shoulder + to_paw
		var outside := _beside_body(paw, PAW_HANGS)
		if outside == paw: break
		turn = Quaternion(to_paw.normalized(), (outside - shoulder).normalized()) * turn
	return turn


## Where the middle of a paw is that would be in the body, seen from the chest: out from there, to the side or ahead, and so far away.
func _beside_body(paw: Vector3, away: float) -> Vector3:
	var room := Vector2.ONE * (away + _room)
	# Most raised paws are nowhere near it
	var widest := BODY_MIDDLE.x + away + _room
	if paw.y > 0.0 and paw.x * paw.x + paw.z * paw.z >= widest * widest: return paw
	var half := BODY_MIDDLE - Vector2.ONE * paw.y * BODY_NARROWS if paw.y > 0.0 else BODY_MIDDLE.lerp(BODY_BELLY, minf(-paw.y / BODY_FALLS, 1.0))
	var outside := _out_of(half + room, paw)
	if outside.y > 0.0: return outside
	# The hips turn and tilt by themselves
	var on_hips := _chest_turn * outside + CHEST_AT - HIPS_AT
	return outside.lerp(_chest_turn.inverse() * (_out_of(BODY_BELLY + room, on_hips) - CHEST_AT + HIPS_AT), minf(1.0, -outside.y / BODY_FALLS))


## The same in clothes, which push it further out than the arm gets with a bent elbow: then it moves along the cloth, closer to its shoulder.
func _beside_cloth(shoulder: Vector3, paw: Vector3, away: float, longest: float) -> Vector3:
	var spot := _beside_body(paw, away)
	if not _room: return spot
	for time in CLOTH_TRIES:
		var arm := spot - shoulder
		if arm.length() <= longest: break
		spot = _beside_body(shoulder + arm.limit_length(longest), away)
	return spot


static func _out_of(size: Vector2, paw: Vector3) -> Vector3:
	var far := (Vector2(paw.x, paw.z) / size).length()
	return paw if far >= 1.0 or far == 0.0 else Vector3(paw.x / far, paw.y, paw.z / far)


## How far the middle of an arm is off the straight line if its paw is put somewhere, seen from the chest: its elbow hangs down beside
## the body, the more so the closer the paw is.
func _hanging(is_left: bool, paw: Vector3, to := ELBOW_HANGS) -> Vector3:
	var out := to if is_left else Vector3(-to.x, to.y, to.z)
	var off := out - out.project(paw)
	return off.normalized() * sqrt(LEAST_BEND * LEAST_BEND + maxf(0.0, EASY_LENGTH * EASY_LENGTH - paw.length_squared())) * ELBOW_SHARE / 2.0


## How much it stands on its feet, from 0 to 1.
func _planting() -> float: return 1.0 - maxf(pose.rest, pose.loose)


## While it stands, the feet stay where they are and the hips move over them.
func _leg(side: float, swing: float, out := 0.0, turn := 0.0, lift := 0.0) -> Transform3D:
	var planting := _planting()
	var turned := LegJoints.turned(side, swing, pose.leg_spread, out, turn)
	# Not in a swim ring, which has no room for that
	var ahead := (1.0 - _ring) * pose.rest * maxf(0.0, FEET_UP - swing) * FEET_AHEAD
	var at := Vector3(LEG_AT.x * side, LEG_AT.y - HIPS_AT.y + lift * LegJoints.THIGH_LIFTS, ahead)
	if planting < 0.01: return Transform3D(Basis(turned), at)
	var back := _hips_turn.inverse()
	# Where the leg would be if the hips were straight up
	var place := at * _hips_size
	place.x -= pose.shift
	at = at.lerp((back * place) / _hips_size, planting)
	return Transform3D(Basis(turned.slerp(back * turned, planting)), at)


## Lays the cat down on whatever part of it is lowest, so nothing hangs in the air. Breathing and looking around don't count,
## or the whole cat would rock along: only the head makes up for where it looks.
func _settle(ground: Vector3) -> void:
	var body := Transform3D(Basis(_hips_turn), _hips.origin)
	var trunk := body * Transform3D(Basis(_chest_turn), CHEST_AT - HIPS_AT)
	var calm := Transform3D(Basis.from_euler(Vector3(pose.nod, 0.0, pose.tilt), EULER_ORDER_XYZ), _head.origin)
	var head_low := CharacterShapes.lowest("head", trunk * calm)
	var low := minf(minf(head_low + pose.head_sink, CharacterShapes.lowest("hips", body)), CharacterShapes.lowest("chest", trunk))
	low = minf(low, CharacterShapes.lowest("leftArm", trunk * Transform3D(Basis(_left_turn), _left_at)))
	low = minf(low, CharacterShapes.lowest("rightArm", trunk * Transform3D(Basis(_right_turn), _right_at)))
	var legs := low
	# Those that walk already are up and down all the time, which nobody who's getting up goes along with
	if _legs_rest:
		legs = minf(legs, CharacterShapes.lowest("leftLeg", body * _left_leg * _left_foot))
		legs = lerpf(low, minf(legs, CharacterShapes.lowest("rightLeg", body * _right_leg * _right_foot)), smoothstep(0.0, 1.0, _legs_rest))
	# Over an edge there's nothing below them
	low = lerpf(legs, low, pose.dangle)
	var lift := GAP - SINK * pose.rest - low
	# Nor does it hop when that begins or ends
	_hips.origin.y += lift * (smoothstep(0.0, RESTS_FROM, pose.rest) if lift > 0.0 else pose.rest)
	if _scoots: _hips.origin.y += Scoots.LIFTS * _scoots * float(not is_lying(emote))

	var raised := head_low - CharacterShapes.lowest("head", trunk * Transform3D(Basis(_head_turn), _head.origin))
	_head.origin += (_hips_turn * _chest_turn).inverse() * Vector3.UP * raised * pose.rest

	# And along the slope
	_lean_along(ground, pose.rest)


func _lean_along(ground: Vector3, share: float) -> void:
	if ground == Vector3.UP: return
	var slope := _slope_for(ground, share)
	_hips.origin = slope * _hips.origin
	_hips_turn = slope * _hips_turn


static func _slope_for(ground: Vector3, share: float) -> Quaternion: return Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, ground), share)


## How low it is, as far as what it does and what's in its paws allows.
func _how_low(state: State) -> int:
	if not state.low or not state.grounded or emote or state.floating or state.sinking or _bows(): return 0
	return Sneaks.CROUCHES if _wears_ring() or not _has_free_paws() else state.low


## Down onto its paws, or up from there, and off with them once it walks.
func _get_on_paws(state: State, action: StringName, seconds: float) -> void:
	var is_down := action == &"fours" or action == &"crawl"
	var lowers := 0.0
	if action == &"crouch" or action == &"sneak": lowers = CROUCH_DUCKS
	elif is_down: lowers = FOURS_DUCK
	_ducks += (lowers - _ducks) * (1.0 - exp(-DUCKS_FOLLOWS * seconds))
	if not is_down and not _fours: return
	_fours = move_toward(_fours, float(is_down), seconds / (GETS_DOWN if state.grounded else LEAVES_GROUND))
	_paws_walk = move_toward(_paws_walk, float(action == &"crawl"), seconds / PAWS_SET_OFF)
	# Whoever stops takes them back from where they are
	if action == &"crawl":
		_paws_stride = _stride + seconds * Stride.pace(state.speed)
		_paws_speed = state.speed
	_paws_up += (state.paws - _paws_up) * (1.0 - exp(-PAWS_FEEL * seconds))


## Its paws are on the ground, wherever that is, after everything else about its arms.
func _put_paws_down(state: State) -> void:
	var share := smoothstep(0.0, 1.0, _fours)
	var walks := smoothstep(0.0, 1.0, _paws_walk)
	var steps := sin(_paws_walk * PI) * PAWS_STEP
	var slope := Quaternion(Vector3.UP, state.ground)
	var back := _chest.affine_inverse()
	var elbow := back.basis * Sneaks.ELBOW_TO
	for is_left: bool in [true, false]:
		var spot := Vector3(Sneaks.PAW_AT.x, 0.0, Sneaks.PAW_AT.y).lerp(Sneaks.paw(is_left, _paws_stride, _paws_speed), walks)
		# On the ground it's almost straight, and it folds as the paw is lifted to get ahead
		var folds := lerpf(Sneaks.ELBOW_FOLDS, 1.0, minf(1.0, spot.y / Sneaks.PAW_LIFTS))
		spot.y += steps + PAW_ON_GROUND
		if not is_left: spot.x = -spot.x
		_put_paw(is_left, share, back * (slope * spot + Vector3.UP * (_paws_up.x if is_left else _paws_up.y)), elbow, folds)


## How much lower its head is than that of someone who stands, in metres, because it wants to be.
func ducks() -> float: return _ducks


## Where hips, chest and head are, seen from where it stands.
func _find_places() -> void:
	_hips.basis = Basis(_hips_turn) * Basis.from_scale(_hips_size)
	_chest = _hips * Transform3D(Basis(_chest_turn), CHEST_AT - HIPS_AT)
	_head_at = _head.origin
	_head_way = Basis(_hips_turn * _chest_turn * _head_turn)
	_head = Transform3D(_head_way * Basis.from_scale(_head_size), _chest * _head_at)

## Where its head is, seen from its chest: whatever gives there, the head does so less.
func _head_on_chest() -> Transform3D:
	if _hips_size == Vector3.ONE: return Transform3D(Basis(_head_turn), _head_at)
	return Transform3D(Basis(_chest_turn.inverse()) * Basis.from_scale(Vector3.ONE / _hips_size) * Basis(_chest_turn * _head_turn) * Basis.from_scale(_head_size), _head_at)


## Where a chest is in a pose, seen from where someone stands on their feet.
static func chest_of(joints: Joints) -> Transform3D:
	var body := Basis(_turned(joints.lean, joints.twist + joints.roll, joints.sway))
	var squash := Springy.gives(joints.squash)
	var size := Basis.from_scale(Springy.size_of(squash))
	var at := Vector3(joints.shift, GAP + joints.hop + joints.rise + (HIPS_AT.y - float(CharacterShapes.info.soles)) * (1.0 + squash), joints.surge)
	return Transform3D(body * size, at) * Transform3D(Basis(_turned(joints.chest_lean, joints.chest_twist, joints.chest_sway)), CHEST_AT - HIPS_AT)


## The same for the middle of a head.
static func head_of(joints: Joints) -> Transform3D:
	var neck := NECK + Vector3(joints.head_shift, 0.0, joints.head_ahead)
	return (chest_of(joints) * Transform3D(Basis(_turned(joints.nod, joints.head_turn, joints.tilt)), neck)).orthonormalized()


## The same for its head, but seen from its chest.
var _head_at := NECK


## Where it had its paw when it let go of a head, seen from where it stands.
var _lets_go_at := Vector3.ZERO

func _reach(seconds: float) -> void:
	if emote == &"pat":
		_reached_for = _reached_for.move_toward(reach_for, Pats.PAW_SPEED * seconds)
		_lets_go_at = global_transform.affine_inverse() * _reached_for
	# Whoever leaves takes its paw along, and doesn't keep it where that head was
	else: _reached_for = global_transform * _lets_go_at
	if pose.left_reach >= 0.01: _put_paw(true, pose.left_reach, _reached())
	if pose.right_reach >= 0.01: _put_paw(false, pose.right_reach, _reached())


## The spot it reaches for, seen from its chest.
func _reached() -> Vector3:
	var spot := _reached_for + Vector3(cos(rotation.y) * pose.reach_side, pose.reach_up, -sin(rotation.y) * pose.reach_side)
	return chest_place().affine_inverse() * spot


## Brings a paw to its own head, or on the way there, and never into it, whichever way that's turned.
func _touch_head(is_left: bool, amount: float) -> void:
	var side := 1.0 if is_left else -1.0
	# Seen from the chest, as the arms are
	var head := _head_on_chest()
	var shoulder := (_left_at if is_left else _right_at) + Vector3(side * HEAD_SHRUG.x, HEAD_SHRUG.y, 0.0) * amount
	var usual := (_left_turn if is_left else _right_turn) * Vector3.DOWN * ARM_LENGTH * (1.0 + (_left_longer if is_left else _right_longer))
	var wanted := _on_head_in_reach(head, shoulder, _spot_on_head(side)) - shoulder
	# Turned and stretched on the way there, as arms are
	var arm := Quaternion(usual.normalized(), wanted.normalized()) if usual.normalized().dot(wanted.normalized()) > -0.99 else Quaternion.IDENTITY
	var paw := Quaternion.IDENTITY.slerp(arm, amount) * usual.normalized() * lerpf(usual.length(), wanted.length(), amount)
	var spot := head.affine_inverse() * (shoulder + paw)
	var outside := _beside_head(spot)
	if outside.length_squared() > spot.length_squared(): paw = paw.lerp(head * outside - shoulder, minf(1.0, amount / HEAD_AROUND))
	# On its way there it passes the chest
	paw = _beside_cloth(shoulder, shoulder + paw, PAW_BESIDE * amount, maxf(paw.length(), EASY_LENGTH * cos(KEEPS_BENT / 2.0))) - shoulder
	var before := _left_turn if is_left else _right_turn
	var turned := (Quaternion(usual.normalized(), paw.normalized()) * before).slerp(Quaternion(Vector3.DOWN, paw.normalized()), amount)
	var longer := paw.length() / ARM_LENGTH - 1.0
	var own := before * (_left_bend if is_left else _right_bend)
	var bend := turned.inverse() * _around_head(head, shoulder, shoulder + paw, own.lerp(_hanging(is_left, paw), amount))
	if is_left:
		_left_bend = bend
		_left_at = shoulder
		_left_turn = turned
		_left_longer = longer
	else:
		_right_bend = bend
		_right_at = shoulder
		_right_turn = turned
		_right_longer = longer


## Takes a raised arm out of its own head, whichever way that's turned and however wide it is: it goes further down to the side.
func _pass_head(is_left: bool) -> void:
	var shoulder := _left_at if is_left else _right_at
	var before := _left_turn if is_left else _right_turn
	var usual := before * Vector3.DOWN * minf(ARM_LONGEST, ARM_LENGTH * (1.0 + (_left_longer if is_left else _right_longer)))
	if shoulder.y + usual.y < RAISED_FROM: return
	var head := _head_on_chest()
	var back := head.affine_inverse()
	var paw := usual
	for time in PASS_TRIES:
		var spot := back * (shoulder + paw)
		var outside := _beside_head(spot)
		if outside.length_squared() <= spot.length_squared(): break
		paw = (head * outside - shoulder).normalized() * usual.length()
	var turned := Quaternion(usual.normalized(), paw.normalized()) * before if paw != usual else before
	var bend := _left_bend if is_left else _right_bend
	# From far away nobody sees the middle of an arm touch some fur
	if not is_far: bend = turned.inverse() * _around_head(head, shoulder, shoulder + paw, turned * bend)
	if is_left:
		_left_turn = turned
		_left_bend = bend
	else:
		_right_turn = turned
		_right_bend = bend


## Where on its head a paw goes on that side, as a direction from its middle.
func _spot_on_head(side: float) -> Vector3:
	var height := pose.paw_height * 2.0
	var way := AT_MOUTH.lerp(AT_EYE, height)
	if height < 0.0: way = AT_MOUTH.lerp(AT_CHIN, -height)
	if height < -1.0: way = AT_CHIN.lerp(AT_CHEEK, -1.0 - height)
	if height > 1.0: way = AT_EYE.lerp(AT_SIDE, height - 1.0)
	if height > 2.0: way = AT_SIDE.lerp(CharacterShapes.hat_edge(_hat), height - 2.0)
	way.x *= side
	return way.normalized()


## Where the paw really gets, seen from the chest. Heads are big and arms are short: what's too far up is touched further down, as close as it gets.
func _on_head_in_reach(head: Transform3D, shoulder: Vector3, way: Vector3, reach := EASY_CHORD) -> Vector3:
	var wanted := head * _beside_head(way)
	if shoulder.distance_to(wanted) <= reach: return wanted
	var closest := (head.affine_inverse() * shoulder).normalized()
	var near := 1.0
	var far := 0.0
	for time in REACH_TRIES:
		var middle := (near + far) / 2.0
		if shoulder.distance_to(head * _beside_head(way.lerp(closest, middle))) > reach: far = middle
		else: near = middle
	return head * _beside_head(way.lerp(closest, near))


## Its head comes to the paw that touches it, as arms are short: over to its side for a cheek or an ear, and down for the face.
func _lean_into_paw() -> void:
	var height := pose.paw_height * 2.0
	var ahead := smoothstep(-1.0, 0.0, height) * (1.0 - smoothstep(1.2, 2.0, height))
	var aside := pose.right_head - pose.left_head
	var most := maxf(pose.left_head, pose.right_head)
	var tilt := aside * lerpf(HEAD_TILTS, HEAD_TILTS * 0.4, ahead)
	var nod := most * ahead * HEAD_NODS
	_head_turn = _turned(pose.nod + pose.look_nod + nod, pose.head_turn + pose.look_turn, pose.tilt + pose.look_tilt + tilt)
	# Around its neck and not its middle
	_head.origin += Vector3(-sin(tilt), -most * HEAD_SINKS / NECK_LENGTH, sin(nod)) * NECK_LENGTH


## How far the middle of an arm has to go off the straight line from a shoulder to a paw, for all of it to stay outside of the head, if it is `bend` by itself.
func _around_head(head: Transform3D, shoulder: Vector3, paw: Vector3, bend: Vector3) -> Vector3:
	var to_head := head.affine_inverse()
	var from := to_head * shoulder
	var reach := paw - shoulder
	var own := bend
	var skull: PackedFloat32Array = CharacterShapes.info.crowns["none"]
	var widest := CharacterShapes.widest_head() + ARM_OUT
	for time in BEND_TRIES:
		var most := 0.0
		var aside := Vector3.ZERO
		var elbow := _elbow(reach, own)
		var wrist := reach + (elbow - reach).normalized() * WRIST_TO_PAW
		for part: Vector3 in _arm_spots:
			var on := from + to_head.basis * (elbow * part.x + wrist * part.y)
			var away := on.length()
			if away >= widest: continue
			var way := on / away
			var inside := Ways.between(skull, way) + ARM_OUT - away
			if inside <= most: continue
			most = inside * part.z
			aside = way * most
		if not most: break
		own += head.basis * aside
	return own


## How much of the elbow and of the wrist each of `ARM_SPOTS` is, as in `_along_arm`, and how much the middle has to move to move it by 1:
## the more, the closer it is to one of the ends.
static var _arm_spots: Array[Vector3] = _weights_of_spots()

static func _weights_of_spots() -> Array[Vector3]:
	var weights: Array[Vector3] = []
	for along: float in ARM_SPOTS: weights.append(Vector3(3.0 * along * (1.0 - along), along * along * along, 1.0 / (4.0 * along * (1.0 - along))))
	return weights


## Where the middle of a paw is that touches the head, hat, mask and all, in a direction from the middle of the head.
func _beside_head(way: Vector3) -> Vector3:
	var out := way.normalized()
	var on := CharacterShapes.on_head(out, _hat)
	if _mask: on = out * maxf(on.length(), CharacterShapes.on_head(out, "none").length() + Ways.between(_mask, out))
	return on + out * PAW_OUT


## Its paws on what it holds.
func _hold(seconds: float) -> void:
	if not has_lamp and not snowing and not snacking and not fishing and not _left_grips and not _right_grips:
		_left_holds = 0.0
		_right_holds = 0.0
		return
	var has_left := false
	var has_right := false
	var left := Vector3.ZERO
	var right := Vector3.ZERO
	if has_lamp and emote not in FREE_ARMS:
		has_left = true
		left = lamp
	for one: Doing in [snowing, snacking, fishing]:
		if not one: continue
		if one.has_left:
			has_left = true
			left = one.left
		if one.has_right:
			has_right = true
			right = one.right
	var follow := 1.0 - exp(-24.0 * seconds)
	# An empty paw has time to come back, which may be all the way from behind its back
	_left_grips = move_toward(_left_grips, float(has_left), seconds / ((TAKES_HOLD if has_left else LETS_GO) * _goes_around(pose.left_arm_swing)))
	_right_grips = move_toward(_right_grips, float(has_right), seconds / ((TAKES_HOLD if has_right else LETS_GO) * _goes_around(pose.right_arm_swing)))
	_left_holds = smoothstep(0.0, 1.0, _left_grips)
	_right_holds = smoothstep(0.0, 1.0, _right_grips)
	if has_left: _left_spot = _left_spot.lerp(left, 1.0 if _left_holds < 0.05 else follow)
	if has_right: _right_spot = _right_spot.lerp(right, 1.0 if _right_holds < 0.05 else follow)
	if _left_holds > 0.01: _put_paw(true, _left_holds, _left_spot)
	if _right_holds > 0.01: _put_paw(false, _right_holds, _right_spot)


static func _goes_around(swing: float) -> float: return 1.0 + smoothstep(COMES_AROUND.x, COMES_AROUND.y, swing) * COMES_LATER


## Brings a paw to a spot, seen from the chest, or as close as it gets. `folds` is how much of the usual its elbow folds for that.
func _put_paw(is_left: bool, amount: float, to: Vector3, elbow_to := ELBOW_HANGS, folds := 1.0) -> void:
	var spot := to - (_left_at if is_left else _right_at)
	# The arm's joint goes along a little, and is put back by the next pose
	var shrug := spot.normalized() * SHRUG * amount
	spot -= shrug
	var longer := lerpf(_left_longer if is_left else _right_longer, clampf((spot.length() - PAW) / ARM_LENGTH - 1.0, SHORTEST_REACH, LONGEST_REACH), amount)
	var before := _left_turn if is_left else _right_turn
	# Out to its own side and ahead on the way there, never straight past the shoulder, where an arm would whirl around
	var from := before * Vector3.DOWN
	var over := WAY_UP.lerp(WAY_AROUND, smoothstep(0.0, IS_BEHIND, -from.z)).normalized()
	if not is_left: over.x = -over.x
	var goes := (from.lerp(spot.normalized(), amount) + over * amount * (1.0 - amount) * WAY_OUT).normalized()
	var turned := Quaternion(over, goes) * Quaternion(from, over) * before
	var own := before * (_left_bend if is_left else _right_bend)
	# A straight one still folds rather than get much shorter, or a sleeve would as well
	if folds < 1.0 and longer < 0.0: folds = maxf(folds, sqrt(maxf(0.0, 1.0 + SLEEVE_GIVES / (ARM_LENGTH * longer))))
	var bend := turned.inverse() * own.lerp(_hanging(is_left, spot.normalized() * ARM_LENGTH * (1.0 + longer), elbow_to) * folds, amount)
	if is_left:
		_left_at += shrug
		_left_bend = bend
		_left_turn = turned
		_left_longer = longer
	else:
		_right_at += shrug
		_right_bend = bend
		_right_turn = turned
		_right_longer = longer


## Takes an arm out of the swim ring it wears, whatever that does: the paw lies on it or hangs beside it, and the arm goes over it.
## `share` is how much of that while the ring is blown up.
func _lift_over_ring(is_left: bool, share: float) -> void:
	var out := ONTO_RING if is_left else Vector3(-ONTO_RING.x, 0.0, ONTO_RING.z)
	# Seen from the middle of the ring, which sits on the hips
	var shoulder := _chest_turn * (_left_at if is_left else _right_at) + Vector3.UP * (CHEST_OVER_RING - _ring_up)
	var tube := Vector3(shoulder.x, 0.0, shoulder.z).normalized() * SwimRing.RADIUS
	var yields := (shoulder - tube).normalized() * clampf(SwimRing.THICKNESS + SHOULDER_THICK + _sleeve - shoulder.distance_to(tube), 0.0, SHOULDER_YIELDS)
	shoulder += yields
	var before := _chest_turn * (_left_turn if is_left else _right_turn)
	var usual := before * Vector3.DOWN * ARM_LENGTH * (1.0 + (_left_longer if is_left else _right_longer)) - yields
	var paw := usual
	var turned := before
	var bend := Vector3.ZERO
	for time in 2:
		paw = _onto_ring(shoulder, usual, out)
		if paw != usual: paw = paw.lerp(_beside_head_on_ring(shoulder, paw, signf(out.x)), minf(1.0, paw.distance_to(usual) / LIFTED_ENOUGH))
		turned = Quaternion(before * Vector3.DOWN, paw.normalized()) * before
		bend = _bent_over_ring(shoulder, paw, turned * (_left_bend if is_left else _right_bend))
		# If the arm is too short to go over it like that, the paw comes closer
		var lacks := _length_of(paw.length(), turned.inverse() * bend) - ARM_LONGEST
		if lacks <= 0.0: break
		usual = usual.normalized() * lerpf(usual.length(), minf(usual.length(), RING_CHORD), minf(1.0, lacks / RING_LACKS))
	var longer := paw.length() / ARM_LENGTH - 1.0
	yields = _chest_turn.inverse() * yields * share
	turned = _chest_turn.inverse() * turned
	bend = (_chest_turn * turned).inverse() * bend
	if is_left:
		_left_at += yields
		_left_turn = _left_turn.slerp(turned, share)
		_left_longer = lerpf(_left_longer, longer, share)
		_left_bend = _swung(true, _left_bend, bend, share)
	else:
		_right_at += yields
		_right_turn = _right_turn.slerp(turned, share)
		_right_longer = lerpf(_right_longer, longer, share)
		_right_bend = _swung(false, _right_bend, bend, share)


## An elbow between two places. It goes around the arm from one to the other: halfway between two opposite ones it would be straight, and
## then flip to the other side. It stays on the way around that it took first. An arm that swings by itself does neither.
func _swung(is_left: bool, from: Vector3, to: Vector3, share: float) -> Vector3:
	if share >= 1.0: return to
	if not (_left_grips if is_left else _right_grips): return from.lerp(to, share)
	var side := 0 if is_left else 1
	var one := Vector2(from.x, from.z)
	var other := Vector2(to.x, to.z)
	var around := one.angle_to(other)
	if absf(around) > PI / 2 and around * _swings_around[side] < 0.0: around -= signf(around) * TAU
	_swings_around[side] = around
	var aside := Vector2.from_angle(one.angle() + around * share) * lerpf(one.length(), other.length(), share)
	return Vector3(aside.x, lerpf(from.y, to.y, share), aside.y)


## Where a paw gets instead, seen from its shoulder. The arm keeps its length: what's below the ring goes out to the side.
func _onto_ring(shoulder: Vector3, usual: Vector3, out: Vector3) -> Vector3:
	var thick := PAW_THICK + _sleeve - RING_GIVES
	# Not so far that there's nothing left of the arm to go over it
	var length := usual.length()
	var paw := usual
	for time in RING_TRIES:
		var lifted := SwimRing.lies_at(Vector2(shoulder.x + paw.x, shoulder.z + paw.z).length(), thick) - shoulder.y - usual.y
		if lifted <= 0.0: return paw
		if time == 0: length = lerpf(length, minf(length, RING_CHORD), minf(1.0, lifted / RING_CHORD_FROM))
		var flat := Vector3(usual.x, 0.0, usual.z)
		flat += out * maxf(0.0, lifted - flat.length())
		paw = flat.normalized() * sqrt(maxf(0.0, length * length - (usual.y + lifted) * (usual.y + lifted))) + Vector3.UP * (usual.y + lifted)
	paw.y = maxf(paw.y, SwimRing.lies_at(Vector2(shoulder.x + paw.x, shoulder.z + paw.z).length(), thick) - shoulder.y)
	return paw


## The same, further to the front if it was lifted into the head: there's more room below a chin than below a cheek.
func _beside_head_on_ring(shoulder: Vector3, paw: Vector3, side: float) -> Vector3:
	var head := Transform3D(Basis.from_scale(Vector3.ONE / _hips_size) * Basis(_chest_turn * _head_turn) * Basis.from_scale(_head_size), _chest_turn * _head_at + Vector3.UP * (CHEST_OVER_RING - _ring_up))
	var back := head.affine_inverse()
	for time in RING_TRIES:
		var spot := back * (shoulder + paw)
		var outside := _beside_head(spot)
		var inside := outside.length() - spot.length()
		if inside < ALMOST_OUT: break
		# Further out as long as the arm goes there, and then around the outside: 0 is to its side, and a fourth of a turn ahead
		var far := Vector2(paw.x, paw.z).length()
		var further := clampf(inside, 0.0, maxf(0.0, FAR_ON_RING - far))
		far += further
		var way := lerpf(atan2(paw.z, paw.x * side), BELOW_CHIN, minf(1.0, (inside - further) / GOES_BELOW))
		paw = Vector3(cos(way) * side * far, paw.y, sin(way) * far)
	paw.y = maxf(paw.y, SwimRing.lies_at(Vector2(shoulder.x + paw.x, shoulder.z + paw.z).length(), PAW_THICK + _sleeve - RING_GIVES) - shoulder.y)
	return paw


## How far the middle of an arm has to go off the straight line for all of it to go over the ring, if it is `bend` by itself.
func _bent_over_ring(shoulder: Vector3, paw: Vector3, bend: Vector3) -> Vector3:
	var thick := ARM_THICK + _sleeve - RING_GIVES
	for time in RING_TRIES:
		var most := Vector3.ZERO
		var elbow := _elbow(paw, bend)
		var wrist := paw + (elbow - paw).normalized() * WRIST_TO_PAW
		for along: float in RING_SPOTS:
			var on := shoulder + _along_arm(elbow, wrist, along)
			# Away from the closest spot in the middle of the ring's tube, but never down
			var off := on - Vector3(on.x, 0.0, on.z).normalized() * SwimRing.RADIUS
			var inside := SwimRing.THICKNESS + thick - off.length()
			if inside <= 0.0 and off.y > 0.0: continue
			off.y = maxf(off.y, off.length() * LEAST_UP)
			var out := off.normalized() * maxf(0.0, inside) / (4.0 * along * (1.0 - along))
			if out.length_squared() > most.length_squared(): most = out
		if not most: break
		bend += most
	return bend


## How much higher something has to be held to have the paw over the swim ring it wears, for a spot seen from its chest.
func over_ring(spot: Vector3) -> float:
	if not _floatie or not _floatie.visible: return 0.0
	var on := _chest_turn * spot + Vector3.UP * (CHEST_OVER_RING - _ring_up)
	return maxf(0.0, SwimRing.lies_at(Vector2(on.x, on.z).length(), PAW_THICK + _sleeve) - on.y) * smoothstep(0.0, 1.0, _ring)


## The last word about every arm: it's never longer than an arm. If it is, its elbow comes closer to the straight line, and if that's not
## enough, its paw to the shoulder.
func _keep_length(is_left: bool) -> void:
	var far := ARM_LENGTH * (1.0 + (_left_longer if is_left else _right_longer))
	if far >= ARM_LONGEST:
		if is_left:
			_left_longer = LONGEST_REACH
			_left_bend = Vector3.ZERO
		else:
			_right_longer = LONGEST_REACH
			_right_bend = Vector3.ZERO
		return
	var bend := _left_bend if is_left else _right_bend
	# What it takes in numbers only, as this is asked for every arm of everyone: how far the elbow is off the straight line, and on it
	var off := (bend.x * bend.x + bend.z * bend.z) / (ELBOW_SHARE * ELBOW_SHARE)
	var on := -bend.y / ELBOW_SHARE
	var above := (far - WRIST_TO_PAW) / 2.0
	var below := far - above
	if sqrt(off + (above + on) * (above + on)) + sqrt(off + (below - on) * (below - on)) <= ARM_LONGEST: return
	var bends := 0.0
	var too_much := 1.0
	for time in LENGTH_TRIES:
		var middle := (bends + too_much) / 2.0
		var aside := off * middle * middle
		var along := on * middle
		if sqrt(aside + (above + along) * (above + along)) + sqrt(aside + (below - along) * (below - along)) > ARM_LONGEST: too_much = middle
		else: bends = middle
	if is_left: _left_bend = bend * bends
	else: _right_bend = bend * bends


## How long an arm is over its elbow, whose paw is that far away from its shoulder.
static func _length_of(far: float, bend: Vector3) -> float:
	var paw := Vector3.DOWN * far
	var elbow := _elbow(paw, bend)
	return elbow.length() + elbow.distance_to(paw)


## What one paw holds goes to the other.
func pass_paw(to_left: bool) -> void:
	if to_left: _left_spot = _right_spot
	else: _right_spot = _left_spot


## A spot, seen from the chest, or where one of its paws gets on the way there, if it's too far away.
func within_reach(is_left: bool, spot: Vector3) -> Vector3:
	var at := LEFT_SHOULDER if is_left else RIGHT_SHOULDER
	return (spot - at).limit_length(ARM_LENGTH * (1.0 + LONGEST_REACH) + PAW + SHRUG) + at


## There's no wind under water, and hardly any under a roof.
func _feel_shelter(state: State, seconds: float) -> void:
	var now := 0.0 if state.sinking else (LEFT_UNDER_ROOF if state.sheltered else 1.0)
	if now == in_wind: return
	in_wind += (now - in_wind) * (1.0 - exp(-FEELS_SHELTER * seconds))
	if absf(now - in_wind) < ALMOST: in_wind = now
	_mesh.set_instance_shader_parameter(&"in_wind", in_wind)


## Whether it's suddenly somewhere else, as after a way through a gate: that isn't a movement, so nothing swings from it.
func _has_leapt(seconds: float) -> bool:
	var far := position.distance_to(_was_at)
	_was_at = position
	return far > LEAPS + LEAPS_FASTER * seconds


## The tail and the ears trail behind when the cat turns, jumps or falls.
func _swing_tail(state: State, seconds: float) -> void:
	var yaw := rotation.y + pose.twist
	var height := position.y + pose.hop
	if _has_leapt(seconds):
		_yaw_before = yaw
		_height_before = height
		_turning = 0.0
		_turns = 0.0
		_faced = rotation.y
		if _cloth: _cloth.come_to_rest()
	var turning := angle_difference(_yaw_before, yaw) / seconds if seconds else 0.0
	_rising = (height - _height_before) / seconds if seconds else 0.0
	_yaw_before = yaw
	_height_before = height
	_turning += (turning - _turning) * (1.0 - exp(-12.0 * seconds))
	# Shaking off water is no turn
	var turns := angle_difference(_faced, rotation.y) / seconds if seconds else 0.0
	_faced = rotation.y
	_turns += (turns - _turns) * (1.0 - exp(-TURNS_AT_ONCE * seconds))
	_rises += (_rising - _rises) * (1.0 - exp(-12.0 * seconds))
	# As it feels it: from ahead, behind or a side
	if in_wind != 1.0 or state.sheltered or state.sinking: _feel_shelter(state, seconds)
	var breeze := Wind.at(position).rotated(rotation.y) * in_wind if Wind.strength and in_wind else Vector2.ZERO
	_tail.breeze = breeze
	_tail.clock = _time
	_tail.held_back = in_water
	_tail.has_ring = _wears_ring()
	_tail.ring_up = _ring_up / RING_RISES
	_tail.update(pose, turning, _rising, seconds)

	var tilt := pose.tilt + pose.look_tilt + pose.sway + pose.chest_sway
	var nod := pose.nod + pose.look_nod + pose.lean + pose.chest_lean
	var shakes := 0.0 if wet.is_dry else shaking()
	_ears.rising = _rising
	_ears.turning = turning
	_ears.tilting = (tilt - _tilt_before) / seconds if seconds else 0.0
	_ears.nodding = (nod - _nod_before) / seconds if seconds else 0.0
	_ears.soaked = float(state.sinking or (not wet.is_dry and wet.is_dripping() and wet.soaked != &"feet" and not shakes))
	_ears.ducked = state.ducked
	_ears.wind = minf(1.0, state.speed / RUN_SPEED) ** 2 if state.speed else 0.0
	_ears.breeze = breeze
	_ears.shaking = 0.0 if wet.soaked == &"feet" else shakes
	_ears.tickled = has_guest
	_ears.update(_face_eyes, _face_mouth, pose.rest, _seed, _time, seconds)
	_tilt_before = tilt
	_nod_before = nod


## The bell trails behind the body like a little pendulum. What's heard of it goes by how fast it really swings.
func _swing_bell(state: State, seconds: float) -> void:
	var to_z := (pose.sway + pose.chest_sway) * -2.5 + (pose.twist + pose.chest_twist) * -0.8 + sin(_stride) * minf(1.0, state.speed) * 0.25
	var to_x := pose.hop * -4.0 + (pose.lean + pose.chest_lean) * -0.5 * (1.0 - pose.bell_tuck) + (state.speed - _usual_speed) * BELL_STOPS
	if _landed == 0.0: _bell_speed_x -= _drops * BELL_LANDS * (1.0 - in_water)
	var before := Vector2(_bell_x, _bell_z)
	var slows := lerpf(BELL_SLOWS, BELL_SLOWS_WET, in_water)
	# Those who can't be seen move seldom, and with steps that long it would swing more and more, and ring, all by itself
	var steps := ceili(seconds / BELL_STEP)
	var step := seconds / maxi(1, steps)
	for i in steps:
		_bell_speed_z += ((to_z - _bell_z) * 160.0 - _bell_speed_z * slows) * step
		_bell_speed_x += ((to_x - _bell_x) * 160.0 - _bell_speed_x * slows) * step
		_bell_z += _bell_speed_z * step
		_bell_x += _bell_speed_x * step
		# Backwards there is a chest in the way. Whatever stops it, it comes back from there.
		if absf(_bell_z) > BELL_ASIDE:
			_bell_z = signf(_bell_z) * BELL_ASIDE
			_bell_speed_z *= -BELL_BOUNCES
		if _bell_x > BELL_BACK or _bell_x < -BELL_AHEAD:
			_bell_x = clampf(_bell_x, -BELL_AHEAD, BELL_BACK)
			_bell_speed_x *= -BELL_BOUNCES
	bell_speed = before.distance_to(Vector2(_bell_x, _bell_z)) / seconds if seconds else 0.0


## What's on the back is moved out by what's below it: which way that is depends on how the chest is turned. A cape falls onto someone
## who lies there, and is held close to the body by a swim ring.
func _turn_back() -> void:
	var turn := _hips_turn * _chest_turn
	if turn.w < 0.0: turn = -turn
	var lies := pose.rest * (1.0 - smoothstep(CAPE_FALLS.x, CAPE_FALLS.y, (turn * Vector3.UP).y))
	lies = lerpf(lies, 1.0, _ring)
	var now := Vector4(turn.x, turn.y, turn.z, lies)
	if (now - _back_turned).length_squared() < BACK_UNSEEN * BACK_UNSEEN: return
	_back_turned = now
	for one: MeshInstance3D in [_mesh, _caster]: one.set_instance_shader_parameter(&"back_turned", now)


## The hem of a skirt, a coat or a cape trails behind too, and so do the ends of a scarf.
func _swing_cloth(state: State, seconds: float) -> void:
	_cloth.low = clampf(_ducks / CROUCH_DUCKS, 0.0, 1.0) * (1.0 - _fours)
	_cloth.update(pose, state.speed, _turning, _rising, _stride, state.sinking, seconds, _hips)
	if _cloth.is_new: _cloth.show_on([_mesh, _caster])


## Tells a cape where the arms are that it hangs behind.
func _show_arms_to_cape() -> void:
	var is_new := false
	for i in _arms_shown.size():
		var is_left := i < 3
		var at := Vector3.ZERO
		if i % 3 == 0: at = _skeleton.get_bone_global_pose(LEFT_ARM if is_left else RIGHT_ARM).origin
		elif i % 3 == 1: at = _skeleton.get_bone_global_pose(LOWER_ARM if is_left else LOWER_ARM + 1) * Vector3(0.0, WRIST * ELBOW_ON_LOWER, 0.0)
		else: at = _skeleton.get_bone_global_pose(STRETCH + 1 if is_left else STRETCH + 3) * Vector3(0.0, -ARM_LENGTH, 0.0)
		if at.distance_squared_to(_arms_shown[i]) < UNSEEN * UNSEEN: continue
		_arms_shown[i] = at
		is_new = true
	if not is_new: return
	var thick: float = BEHIND_ARM + CharacterShapes.info.besideArm[look.clothes].sleeve
	for one: MeshInstance3D in [_mesh, _caster]:
		one.set_instance_shader_parameter(&"left_shoulder", Vector4(_arms_shown[0].x, _arms_shown[0].y, _arms_shown[0].z, thick))
		one.set_instance_shader_parameter(&"left_elbow", _arms_shown[1])
		one.set_instance_shader_parameter(&"left_paw", _arms_shown[2])
		one.set_instance_shader_parameter(&"right_shoulder", Vector4(_arms_shown[3].x, _arms_shown[3].y, _arms_shown[3].z, thick))
		one.set_instance_shader_parameter(&"right_elbow", _arms_shown[4])
		one.set_instance_shader_parameter(&"right_paw", _arms_shown[5])


## And where a short tail is.
func _show_tail_to_cape() -> void:
	var tail := SHORT_TAILS[look.species]
	var at := _skeleton.get_bone_global_pose(TAIL) * Vector3(tail.x, tail.y, tail.z)
	var now := Vector4(at.x, at.y, at.z, tail.w)
	if now.distance_squared_to(_tail_shown) < UNSEEN * UNSEEN: return
	_tail_shown = now
	for one: MeshInstance3D in [_mesh, _caster]: one.set_instance_shader_parameter(&"short_tail", now)


## Lines are thinner in folds, and those between the legs are open once those move. They stay as they are for legs that hardly do, and
## only go back once somebody stands again, not between two steps. In the air and in water nobody stands on them, and no dance keeps them still.
func _open_folds(on_ground: bool, seconds: float) -> void:
	var dances := emote == &"dance"
	var stays := dances or _gait.is_valid()
	if stays and _legs_moved == 1.0: return
	var is_open := float(dances or not on_ground)
	for leg: Basis in [_left_leg.basis, _right_leg.basis]: is_open = maxf(is_open, smoothstep(LEG_MOVED.x, LEG_MOVED.y, _alike(leg)))
	for foot: Basis in [_left_foot.basis, _right_foot.basis]: is_open = maxf(is_open, smoothstep(FOOT_MOVED.x, FOOT_MOVED.y, _alike(foot)))
	_legs_moved = maxf(is_open, _legs_moved - (0.0 if stays else seconds / FOLDS_CLOSE))
	var shown := snappedf(_legs_moved, LINE_STEP)
	if shown == _legs_moved_shown: return
	_legs_moved_shown = shown
	_mesh.set_instance_shader_parameter(&"legs_moved", shown)


# The cosine of how far something is turned
static func _alike(way: Basis) -> float: return (way.x.x + way.y.y + way.z.z - 1.0) / 2.0


## Hands all of that to the skeleton.
func _show_bones() -> void:
	var bones := _skeleton
	bones.set_bone_pose(HIPS, _hips)
	bones.set_bone_pose_rotation(CHEST, _chest_turn)
	bones.set_bone_pose(HEAD, _head)
	bones.set_bone_pose(LEFT_LEG, _left_leg)
	bones.set_bone_pose(RIGHT_LEG, _right_leg)
	# Most feet do the same as their legs
	if _left_foot != _left_foot_shown:
		bones.set_bone_pose(LEFT_FOOT, _left_foot)
		_left_foot_shown = _left_foot
	if _right_foot != _right_foot_shown:
		bones.set_bone_pose(RIGHT_FOOT, _right_foot)
		_right_foot_shown = _right_foot
	_show_arm(true, _left_longer, _left_bend)
	_show_arm(false, _right_longer, _right_bend)
	for i in Tail.PARTS: bones.set_bone_pose_rotation(TAIL + i, _tail.turns[i])
	bones.set_bone_pose_scale(TAIL, _tail.size)
	if _has_bell:
		bones.set_bone_pose_rotation(BELL, _turned(_bell_x, 0.0, _bell_z))
		bones.set_bone_pose_position(BELL, BELL_AT - CHEST_AT + Vector3(0.0, 0.0, _padding - pose.bell_tuck * TUCK))
	for i in _ears.turns.size(): bones.set_bone_pose_rotation(EARS + i, _ears.turns[i])
	if _arms_shown:
		_show_arms_to_cape()
		if look.species in SHORT_TAILS: _show_tail_to_cape()
	# All of its paint is told again to the graphics card for that, which only shades its face
	if _head_way.x.dot(_head_way_shown.x) + _head_way.y.dot(_head_way_shown.y) + _head_way.z.dot(_head_way_shown.z) < (FACES_SAME_FAR if is_far else FACES_SAME):
		_head_way_shown = _head_way
		_paint.set_shader_parameter(&"head_turn", _head_way)
	if _floatie and _floatie.visible: _floatie.transform = _hips * Transform3D(Basis.from_scale(Vector3.ONE * _ring_size()), Vector3(0.0, SwimRing.HEIGHT - HIPS_AT.y + _ring_up, 0.0))


## Shows an arm that's longer, by that many times its own length, and bent: its middle is so far off the straight line then. All that's
## above the paw is a curve through four joints, and the paw goes on in the direction it has there. That curve stays as it is until the
## arm has changed by more than anyone could see, which is a little more for those far away.
func _show_arm(is_left: bool, longer: float, bend: Vector3) -> void:
	var arm := LEFT_ARM if is_left else RIGHT_ARM
	var turn := _left_turn if is_left else _right_turn
	var palm := pose.left_palm if is_left else -pose.right_palm
	if absf(palm) > PALM_TURNS_FROM:
		turn *= Quaternion(Vector3.DOWN, palm * PI)
		bend = Quaternion(Vector3.UP, palm * PI) * bend
	_skeleton.set_bone_pose_position(arm, _left_at if is_left else _right_at)
	var unseen := UNSEEN_FAR if is_far else UNSEEN
	if absf((_left_longer_shown if is_left else _right_longer_shown) - longer) * ARM_LENGTH <= unseen and (_left_bend_shown if is_left else _right_bend_shown).distance_squared_to(bend) <= unseen * unseen:
		_skeleton.set_bone_pose_rotation(arm, turn * (_left_first if is_left else _right_first))
		return
	var paw := Vector3.DOWN * ARM_LENGTH * (1.0 + longer)
	var elbow := _elbow(paw, bend)
	# A straight one's first joint points at its paw already
	var first := Quaternion(Vector3.DOWN, elbow.normalized()) if bend else Quaternion.IDENTITY
	_skeleton.set_bone_pose_rotation(arm, turn * first)
	if is_left:
		_left_longer_shown = longer
		_left_bend_shown = bend
		_left_first = first
	else:
		_right_longer_shown = longer
		_right_bend_shown = bend
		_right_first = first
	var wrist := paw + (elbow - paw).normalized() * WRIST_TO_PAW
	var upper := STRETCH if is_left else STRETCH + 2
	# Whatever it's longer goes below its joints, where no short sleeve is. They're even a bit higher up for it, as what's between two of
	# them follows both.
	var elbows := elbow.length_squared()
	var both := elbow.dot(wrist)
	var wrists := wrist.length_squared()
	var down := 0.0
	for part: Vector3 in _curve:
		down += sqrt(elbows * part.x + both * part.y + wrists * part.z)
		_down[_downs] = down
		_downs += 1
	_downs = 0
	var more := maxf(0.0, down + WRIST)
	var usual := minf(down, -WRIST)
	var spot := _curve_at(usual / 3.0 - more * SLEEVE_HOLDS / 2.0)
	_show_joint(upper, first, _along_arm(elbow, wrist, spot), _way_along(elbow, wrist, spot), 1.0 / 3.0)
	spot = _curve_at(usual * 2.0 / 3.0 - more * SLEEVE_HOLDS)
	_show_joint(LOWER_ARM if is_left else LOWER_ARM + 1, first, _along_arm(elbow, wrist, spot), _way_along(elbow, wrist, spot), 2.0 / 3.0)
	_show_joint(upper + 1, first, wrist, wrist - elbow, 1.0)


# One of the joints of an arm, seen from its shoulder, which itself is turned by `first`: where it is, which way the arm goes there, and
# how much of the way to the wrist that is
func _show_joint(joint: int, first: Quaternion, at: Vector3, way: Vector3, along: float) -> void:
	var turn := Quaternion(Vector3.DOWN, way.normalized())
	var back := first.inverse()
	_skeleton.set_bone_pose_rotation(joint, back * turn)
	_skeleton.set_bone_pose_position(joint, back * (at - turn * Vector3(0.0, WRIST * along, 0.0)))


## The corner that an arm goes around in a curve, seen from its shoulder.
static func _elbow(paw: Vector3, bend: Vector3) -> Vector3:
	return paw.normalized() * (paw.length() - WRIST_TO_PAW) / 2.0 + bend / ELBOW_SHARE


## Where an arm is, `along` of the way from the shoulder at 0 to the wrist at 1, seen from its shoulder.
static func _along_arm(elbow: Vector3, wrist: Vector3, along: float) -> Vector3:
	return elbow * 3.0 * along * (1.0 - along) + wrist * along * along * along


## How far down the curve each of its parts ends, for the arm that's worked on. One for everyone, as making them takes time.
static var _down := _zeros()
static var _downs := 0
## What each part of the curve takes from the elbow, from both and from the wrist, for the square of its length.
static var _curve: Array[Vector3] = _parts_of_curve()


static func _zeros() -> PackedFloat32Array:
	var zeros := PackedFloat32Array()
	zeros.resize(CURVE_PARTS)
	return zeros


static func _parts_of_curve() -> Array[Vector3]:
	var parts: Array[Vector3] = []
	for i in CURVE_PARTS:
		var from := float(i) / CURVE_PARTS
		var to := (i + 1.0) / CURVE_PARTS
		var elbow := 3.0 * (to * (1.0 - to) - from * (1.0 - from))
		var wrist := to * to * to - from * from * from
		parts.append(Vector3(elbow * elbow, 2.0 * elbow * wrist, wrist * wrist))
	return parts


## How much of the curve there is until so far down it, from 0 to 1.
static func _curve_at(far: float) -> float:
	var before := 0.0
	for i in CURVE_PARTS:
		var here := _down[i]
		if here >= far: return (i + (far - before) / (here - before)) / CURVE_PARTS
		before = here
	return 1.0


## Which way it goes there.
static func _way_along(elbow: Vector3, wrist: Vector3, along: float) -> Vector3:
	return elbow * 3.0 * (1.0 - 2.0 * along) + wrist * 3.0 * along * along


func _update_face(state: State, seconds: float) -> void:
	_talking -= seconds
	var eyes := _beat.eyes
	var mouth := _beat.mouth
	if emote == &"" and not state.grounded and not state.flies and _hurt > HURT_SECONDS:
		var jumps: Array = JUMP_FACES[_takes.style] if _takes.style < JUMP_FACES.size() else JUMP_FACES[0]
		eyes = jumps[0]
		mouth = jumps[1]
	if state.flies and emote == &"" and wings.action == &"soar": mouth = &"grin"
	var lands := _landing.face()
	if lands:
		eyes = lands[0]
		mouth = lands[1]
	# Holding its breath in the end
	if state.sinking:
		var is_up := _under < Poses.SINKING_DOWN + 0.2
		eyes = &"scared" if is_up else &"squeezed"
		mouth = &"wail" if is_up else &"ouch"
	# What it does with its paws says more than the water in its fur
	if snacking or fishing or snowing or snow.is_there or not wet.is_dry:
		var other_face: Array[StringName] = []
		if snacking: other_face = snacking.face()
		if not other_face and fishing: other_face = fishing.face()
		if not other_face: other_face = snow.face()
		if not other_face and snowing: other_face = snowing.face()
		if not other_face and _shakes(): other_face = wet.face()
		if other_face:
			eyes = other_face[0]
			mouth = other_face[1]
	# It takes some effort, and then it's fun
	if _change and _change.onto:
		eyes = &"squeezed" if _change.progress < 0.6 else &"happy"
		mouth = &"smile" if _change.progress < 0.6 else &"grin"
	if eyes == &"open" and absf(_glance) > LOOK_EYES: eyes = &"left" if _glance > 0.0 else &"right"
	_face_eyes = eyes
	_face_mouth = mouth
	if blinks and (_time < _open_from or _time >= _open_until) and eyes in BLINKING:
		var blink := _blinks.at(_seed, _time)
		if blink.since < BLINK: eyes = &"closed"
		_open_from = blink.starts + BLINK
		_open_until = blink.ends
	# Mouths open and close about four times a second
	if _talking > 0.0: mouth = &"talk" if sin(_time * 26.0) > 0.0 else &"smile"
	_face.wear(eyes, mouth)


## Hearts when it feels loved, Zs while it sleeps, and the snow on its head.
func _float_up(state: State, seconds: float) -> void:
	var is_delicious := snacking != null and snacking.is_delicious
	var loved: bool = is_patted() or is_delicious or (emote in HEARTS_AFTER and emote_seconds > HEARTS_AFTER[emote])
	var asleep := (emote == &"sleep" and emote_seconds > SNORES_AFTER) or (_dozing != null and _dozing.dozed > Dozing.SNORES)
	if loved and not _hearts:
		_hearts = Floating.new(true)
		add_child(_hearts)
	if asleep and not _snores:
		_snores = Floating.new(false)
		add_child(_snores)
	if _hearts: _hearts.update(loved, self, state.view, seconds)
	if _snores: _snores.update(asleep, self, state.view, seconds)
	if not snow.is_there and not (snow.root and snow.root.visible): return
	if not snow.root: add_child(snow.make())
	snow.place(_head, CharacterShapes.on_head(Vector3.UP, _hat) + Vector3.UP * float(SNOW_OVER.get(look.hat, WOOL_HIGH if look.species == "sheep" and look.hat == "none" else 0.0)))


# Skeletons come with something for bodies that fall over, for which they'd copy all of their bones back and forth each time they move
func _ready() -> void: for one in _skeleton.get_children(true): if one is PhysicalBoneSimulator3D: one.queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE: for key: String in [_key, _caster_key]: if key: CharacterShapes.release(key)
