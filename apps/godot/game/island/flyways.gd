class_name Flyways
extends RefCounted
# Where there's room to fly: flyways.ts of Pawfire

# How far trees reach and how high they are, and how far others do that are wider than what keeps players away, in metres
const TREES := { &"pine": Vector2(2, 6.4), &"oak": Vector2(1.9, 4.8), &"birch": Vector2(1.1, 5.4), &"oldTree": Vector2(4.8, 9.3), &"grinningTree": Vector2(1.4, 4.1), &"christmasTree": Vector2(1.4, 4.1), &"eggTree": Vector2(3.4, 7.3) }
const REACHES := { &"tent": 2.44, &"shelter": 3.0, &"table": 0.9, &"sign": 0.8, &"rack": 0.8, &"log": 1.0, &"campfire": 1.0 }
const LOW: Array[StringName] = [&"log", &"campfire"]
# How steep the way over something is
const CLIMB := 1.1
# A way around the camp has this many parts, and leads between so many metres from the fire
const PARTS := 90
const FROM := 4.0
const TO := 22.0
const STEP := 0.5
# How bad it is to fly through something, closer or further away than wanted, and not straight ahead
const THROUGH := 400.0
const FAR := 0.15
const TURN := 0.8

static func reach_of(prop: Prop) -> float:
	if TREES.has(prop.kind): return TREES[prop.kind].x * prop.scale
	return REACHES[prop.kind] * prop.scale if REACHES.has(prop.kind) else prop.radius


static func close_to(land: Land, more: Array[Prop], within: float) -> Array[Prop]:
	var found: Array[Prop] = []
	for list: Array[Prop] in [land.props, more]:
		for prop in list: if prop.x * prop.x + prop.z * prop.z < within * within and prop.kind != &"rail": found.append(prop)
	return found


# Whether nothing is on or above a spot for `margin` metres around
static func is_open(close: Array[Prop], x: float, z: float, margin: float) -> bool:
	for prop in close:
		var away := reach_of(prop) + margin
		if (x - prop.x) ** 2 + (z - prop.z) ** 2 < away * away: return false
	return true


# How high something has to fly at a spot, or up to `wide` metres next to it, to get over all trees, `above` metres from their tops
static func over_trees(close: Array[Prop], x: float, z: float, above: float, wide := 0.0) -> float:
	var height := 0.0
	for prop in close:
		if not TREES.has(prop.kind): continue
		height = maxf(height, prop.y + TREES[prop.kind].y * prop.scale + above - maxf(0, sqrt((x - prop.x) ** 2 + (z - prop.z) ** 2) - wide) * CLIMB)
	return height


# A way around the camp for what's `wide` metres from its middle to its sides, around everything that stands there and as close
# to being `away` metres from the fire as it can: how far it's from there for each of its parts
static func way_around(close: Array[Prop], away: float, wide: float) -> PackedFloat32Array:
	var lanes := int((TO - FROM) / STEP) + 1
	var usual := PackedFloat64Array()
	for lane in lanes: usual.append((FROM + lane * STEP - away) ** 2 * FAR)
	var spots := PackedVector2Array()
	var reaches := PackedFloat64Array()
	for prop in close:
		if LOW.has(prop.kind): continue
		spots.append(Vector2(prop.x, prop.z))
		reaches.append(reach_of(prop) + wide)
	var costs := PackedFloat32Array()
	for part in PARTS:
		var way := Vector2(sin(TAU * part / PARTS), cos(TAU * part / PARTS))
		var own := usual.duplicate()
		for i in spots.size():
			var spot := spots[i]
			var reach := reaches[i]
			# Only the lanes that lead through it
			var aside := absf(way.cross(spot))
			if aside >= reach: continue
			var middle := way.dot(spot)
			var half := sqrt(reach * reach - aside * aside)
			for lane in range(maxi(0, floori((middle - half - FROM) / STEP)), mini(lanes, ceili((middle + half - FROM) / STEP) + 1)):
				var far := FROM + lane * STEP
				var inside := reach - sqrt((way.x * far - spot.x) ** 2 + (way.y * far - spot.y) ** 2)
				if inside > 0: own[lane] += THROUGH * (1 + inside)
		costs.append_array(PackedFloat32Array(Array(own)))
	# Three times around, of which the one in the middle ends where it began: neither end of the whole way says where that is
	var best := PackedFloat32Array()
	best.resize(lanes)
	var came := PackedInt32Array()
	for i in PARTS * 3:
		var next := PackedFloat32Array()
		for lane in lanes:
			var least := best[lane]
			var chosen := lane
			for other: int in [lane - 1, lane + 1]:
				if other < 0 or other >= lanes or best[other] + TURN >= least: continue
				least = best[other] + TURN
				chosen = other
			next.append(least + costs[(i % PARTS) * lanes + lane])
			came.append(chosen)
		best = next
	var at := 0
	for lane in lanes: if best[lane] < best[at]: at = lane
	var fars := PackedFloat32Array()
	fars.resize(PARTS)
	for i in range(PARTS * 3 - 1, PARTS - 1, -1):
		if i < PARTS * 2: fars[i - PARTS] = FROM + at * STEP
		at = came[i * lanes + at]
	# Without corners
	var smooth := PackedFloat32Array()
	for i in PARTS: smooth.append((fars[i - 1] + fars[i] * 2 + fars[(i + 1) % PARTS]) / 4)
	return smooth


static func spot_on(way: PackedFloat32Array, turn: float) -> Vector2:
	var at := fposmod(turn / TAU, 1.0) * PARTS
	var part := int(at)
	return Vector2(sin(turn), cos(turn)) * lerpf(way[part % PARTS], way[(part + 1) % PARTS], at - part)
