class_name Here
extends RefCounted
## The island around the player. Whatever is on it reads it from here, as they move to another one now and then.

static var land: Land
## What stands on it for part of the year.
static var extras: Extras
## Which of the smaller fires burn. The one in the middle always does.
static var _lit := {}


static func set_lit(fire: int, on: bool) -> void:
	if on: _lit[fire] = true
	else: _lit.erase(fire)


static func is_lit(fire: int) -> bool:
	return fire == 0 or _lit.has(fire)


## The closest campfire. Whether it burns is `is_lit(land.fires.find(fire))`, or ask `burns_near`.
static func fire_near(x: float, z: float) -> Point:
	return land.fire_near(x, z)


## Whether the closest campfire burns.
static func burns_near(x: float, z: float) -> bool:
	return is_lit(land.fires.find(land.fire_near(x, z)))


## The closest one that burns.
static func burning_near(x: float, z: float) -> Point:
	var best: Point = null
	var least := INF
	for i in land.fires.size():
		if not is_lit(i): continue
		var away := Exact.hypot(x - land.fires[i].x, z - land.fires[i].z)
		if away < least:
			least = away
			best = land.fires[i]
	return best


static func is_here(size: StringName, seed: int) -> bool:
	return land != null and land.size == size and land.seed == seed


## Goes to another island at once. Everything that stands on the old one has to be made anew.
static func move_to(size: StringName, seed: int) -> void:
	var kept := LandFile.read(size, seed)
	settle(kept if kept else Land.new(size, seed))


## The same with a loading screen: `await Here.travel_to(...)`. `progress` gets numbers from 0 to 1.
static func travel_to(size: StringName, seed: int, progress := Callable()) -> void:
	settle(await Land.found(size, seed, progress))


## Goes to an island that's there already.
static func settle(new_land: Land) -> void:
	land = new_land
	extras = Extras.new(land)
	_lit.clear()
