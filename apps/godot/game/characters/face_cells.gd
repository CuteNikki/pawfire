class_name FaceCells
extends RefCounted
## Which cell of the picture with everyone's faces is what: `tools/bakery/faces.gd` draws them in this order.

const COLUMNS := 10
const ROWS := 8
## Eyes are in cells half as wide, above all others, and mouths, lashes and brows in ones half as wide and high, below them.
const SMALL := 2
const LARGE_FROM := 3
const SMALL_FROM := 5
## In pixels, and how many degrees of a head are in one of each kind.
const CELL := Vector2i(204, 156)
const EYE_SPAN := Vector2(26, 39.76)
const MOUTH_SPAN := Vector2(30, 22.94)
const CHEEK_SPAN := Vector2(60, 45.88)
## What's in the middle of them.
const EYE_AT := Vector2(30, -8)
const MOUTH_AT := Vector2(0, -24)
const NOSE_AT := Vector2(0, -14)
const CHEEK_AT := Vector2(49, -23)
const LIP_AT := Vector2(27, -23)

const EYES: Array[String] = [
	"round", "almond", "dreamy", "button", "slit", "sparkly", "stars", "sleepyRound", "sleepySlit", "sleepyButton", "closed", "cozy", "happy", "squeezed",
	"shiny", "tilted", "droopy", "tired", "fierce", "cartoon", "tiny", "heart", "star", "swirl",
	"sleepyCartoon", "sleepyTiny", "sleepyHeart", "sleepyStar", "sleepySwirl",
]
const LASHES: Array[String] = ["short", "long", "winged", "curled", "full", "lower", "doll"]
## Each of them for an eye that is open, one under a lid and a closed one.
const LASH_STATES: Array[String] = ["open", "lid", "closed"]
## Those that are only raised on one side look like `lines`.
const BROWS: Array[String] = ["dots", "lines", "thick", "bushy", "arched", "worried", "cross", "notched", "wavy"]
## Those that look the same whatever mouth someone has, and those that don't, for each of them. Only some have teeth to see in a
## yawn.
const PLAIN_MOUTHS: Array[String] = ["ouch", "wail", "oh", "yawn", "pout"]
const OWN_MOUTHS: Array[String] = ["smile", "grin", "laugh", "talk", "blep"]
const MOUTHS: Array[String] = ["cat", "smile", "fang", "smirk", "tiny", "tongue", "teeth", "fangs", "grin", "underbite", "blep", "wobbly", "pout"]
const TOOTHY: Array[String] = ["fang", "teeth", "fangs", "grin", "underbite"]
const CHEEKS: Array[String] = ["blush", "rosy", "freckles", "hearts", "lines"]
const WHISKERS: Array[String] = ["short", "long", "curly", "droopy", "dots", "wide", "wavy", "bent", "single", "bushy", "moustache", "walrus"]
## Those below the nose, whose cells are closer to it.
const BELOW_NOSE: Array[String] = ["moustache", "walrus"]
const NONE := -1

const FIRST_NOSE := LARGE_FROM * COLUMNS
## Its line down to the lips is drawn by the paint, or it would grow along with the nose.
const NOSE := FIRST_NOSE + 1
const FIRST_CHEEK := FIRST_NOSE + 2
const FIRST_WHISKERS := FIRST_CHEEK + 5
## Counted in small cells, from the first one of the picture.
const FIRST_MOUTH := SMALL_FROM * SMALL * COLUMNS * SMALL
const FIRST_OWN_MOUTH := FIRST_MOUTH + 5
const FIRST_YAWN := FIRST_OWN_MOUTH + 65
const FIRST_LASHES := FIRST_YAWN + 5
const FIRST_BROW := FIRST_LASHES + 21

## The layers of the picture with what's on the fur of heads. Those that end in 2 leave the forehead free for a pattern.
const FURS: Array[String] = [
	"none", "cat", "dog", "fox", "bunny", "bear", "redPanda", "raccoon", "monkey", "mouse", "otter", "deer", "sheep", "dog2", "raccoon2", "deer2",
	"tabby", "flame", "patches", "patchesOwn", "mask", "points",
]
## How many pixels of it are one degree, and how far from an edge it knows about it, in degrees.
const FUR_FINE := 1
const FUR_FAR := 16.0


## Counted in the narrow cells of eyes.
static func eye(kind: String, is_left: bool) -> int: return EYES.find(kind) * 2 + (0 if is_left else 1)


static func mouth(shape: String, kind: String, species: String) -> int:
	if kind == "fang" and species in ["bunny", "mouse"]: kind = "teeth"
	if shape == "yawn" and kind in TOOTHY: return FIRST_YAWN + TOOTHY.find(kind)
	if shape in PLAIN_MOUTHS: return FIRST_MOUTH + PLAIN_MOUTHS.find(shape)
	return FIRST_OWN_MOUTH + MOUTHS.find(kind) * OWN_MOUTHS.size() + OWN_MOUTHS.find(shape)


static func lash(kind: String, state: String) -> int: return FIRST_LASHES + LASHES.find(kind) * LASH_STATES.size() + LASH_STATES.find(state)
## What's in the middle of its cell, from the corner or the middle of the eye.
static func lash_at(kind: String, state: String) -> Vector2: return Vector2.ZERO if state == "closed" else { "full": Vector2(0, 7), "lower": Vector2(0, -8) }.get(kind, Vector2.ZERO)
static func brow(kind: String) -> int: return FIRST_BROW + BROWS.find(kind)
static func cheek(kind: String) -> int: return NONE if kind == "none" else FIRST_CHEEK + CHEEKS.find(kind)
static func whiskers_at(kind: String) -> Vector2: return LIP_AT if kind in BELOW_NOSE else CHEEK_AT
static func whiskers(kind: String) -> int: return NONE if kind == "none" else FIRST_WHISKERS + WHISKERS.find(kind)


## The markings on a face, and the pattern over or under them.
static func fur_of(look: Dictionary) -> Vector2i:
	var pattern: String = look.pattern
	var own: bool = look.species in Paints.OWN_FACES
	var face: String = look.species
	# Stripes and a flame need the room on the forehead, and the dots of a deer are hidden by patches
	if pattern in ["tabby", "flame"] or (pattern == "patches" and face == "deer"): if face + "2" in FURS: face += "2"
	if pattern == "points" and not own: face = "none"
	var over := pattern
	if pattern == "patches" and own: over = "patchesOwn"
	if (pattern == "points" and own) or (pattern == "mask" and face == "raccoon"): over = "none"
	return Vector2i(maxi(0, FURS.find(face)), maxi(0, FURS.find(over)))
