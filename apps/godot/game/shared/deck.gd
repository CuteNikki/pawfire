class_name Deck
extends Point
## Planks to walk on: a dock out into the sea, or a bridge across the river.

## How thick planks are, and how far the beams reach below the top of them, in metres.
const PLANK := 0.1
const BEAMS := 0.26
## `aside` is how far next to the planks its posts stand, the first one at `from` and then one `every` so many metres.
const DOCK := { half = 1.5, top = 1.0 }
const POSTS := { from = 2.0, every = 4.4, aside = 0.08, radius = 0.15 }
## How long docks can be, in metres, each with a pair of posts more than the one before: they end just past the last one.
const DOCK_LENGTHS: Array[float] = [
	2.0 + 1 * 4.4 + 0.4, 2.0 + 2 * 4.4 + 0.4, 2.0 + 3 * 4.4 + 0.4, 2.0 + 4 * 4.4 + 0.4,
]
## With how high its rails are above the planks, and half how thick.
const BRIDGE := { length = 9.8, half = 1.15, top = 1.27, arch = 0.72, rail = 0.78, thick = 0.07 }

## 'dock' or 'bridge'
var kind: StringName
## Which way it goes from its beginning at `x` and `z`.
var rotation: float
var length: float
## Half its width.
var half: float
## Height of its planks at both ends.
var top: float
## How much higher they are in the middle.
var arch: float
## The sine and cosine of its rotation.
var ahead: float
var aside: float


static func make(its_kind: StringName, at: Point, turn: float, long: float) -> Deck:
	var deck := Deck.new(at.x, at.z)
	var info := BRIDGE if its_kind == &'bridge' else DOCK
	deck.kind = its_kind
	deck.rotation = turn
	deck.length = long
	deck.half = info.half
	deck.top = info.top
	deck.arch = info.get('arch', 0.0)
	deck.ahead = Exact.sin(turn)
	deck.aside = Exact.cos(turn)
	return deck


## Where a dock's posts are, in metres from its beginning.
func posts() -> PackedFloat64Array:
	var found := PackedFloat64Array()
	for i in floori((length - POSTS.from) / POSTS.every) + 1: found.append(POSTS.from + i * POSTS.every)
	return found


## How much higher than its ends a bridge is, `along` metres from its beginning.
static func arch_over(long: float, high: float, along: float) -> float:
	return high * Exact.sin(PI * clampf(along / long, 0, 1))


func arch_at(along: float) -> float:
	return 0.0 if arch == 0 else arch_over(length, arch, along)


## How high its planks are at a spot, or -INF next to it.
func top_at(at_x: float, at_z: float) -> float:
	var dx := at_x - x
	var dz := at_z - z
	var reach := length + 1
	if dx > reach or dx < -reach or dz > reach or dz < -reach: return -INF
	var along := dx * ahead + dz * aside
	if along < 0 or along > length: return -INF
	var across := dx * aside - dz * ahead
	if across > half or across < -half: return -INF
	return top if arch == 0 else top + arch_over(length, arch, along)


## The middle of it.
func middle() -> Point:
	return beside(rotation, length / 2)
