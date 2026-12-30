class_name Things
extends Node3D
# Everything made by hand on an island: campfires, logs, tents, shelters, tables, signs, docks and bridges, the racks and buoys, the
# bench and the lanterns of the old tree, the stone circle, the wreck, the lighthouse and hot springs, and what only stands there in
# a season (island.ts, spots.ts, boards.ts and decorations.ts of Pawfire).
#
#   var things := Things.new()
#   things.season = &"christmas"                  # also a nature, such as &"winter", and whenever it changes
#   add_child(things)
#   await things.make(Here.land, Here.extras, lamps)   # over many frames. `lamps` is a `Lamps`, which has all light of fires.
#   things.melts = nature.melt                    # fires and hot springs keep the snow away
#   # Before every picture, and before `lamps.update(seconds, eyes)`:
#   things.update(seconds, camera, eyes, dark)    # the Camera3D, the head of the player, and how dark it is, from 0 to 1
#
# To go to another island, free this one and make a new one. Fires burn while `Here.is_lit(i)` says so, and take a moment to.
#
# Others can ask or tell:
# - `glow_of(fire)`: how much a fire burns, from 0 to 1. `flames_at(fire)` is where its light comes from.
# - `log_top(prop, x, z)`: how high the top of a log really is there, or NAN next to it. What else can be stood on is in `Land`.
# - `set_fineness(pixels)`: how many real pixels there are in one, on phones.
# - `shape(name)`: another shape, such as `board chess`, for the games. `paints.things.whole` is what it's made of.
# - `shows_animals`: whether bats fly around at Halloween.

const WORKS := 10.0
# How far it is once everything is put together, and once it has shadows too, from 0 to 1
const JOINED := 0.4
const CAST := 0.8
# Things this close to a fire, or to the middle of a place, are drawn along with it, and all others in squares this wide, in metres
const TOGETHER := 18.0
const SQUARE := 36.0
# How high above the ground the light of a fire comes from, and its flames begin, in metres
const LIGHT_ABOVE := 1.0
const FLAMES_ABOVE := 0.14
# How long a fire takes to burn after someone lit it, and to go out, in seconds
const CATCHES := 2.2
# A first small flame is there right with the sound of it, in seconds, and how high that is as a share of the last ones
const FIRST_FLAME_IN := 0.16
const FIRST_FLAME := 0.4
const GOES_OUT := 6.0
# How much lower flames burn in heavy rain and in heavy snow, as a share of their height
const LOWER_IN_RAIN := 0.34
const LOWER_IN_SNOW := 0.2
# How far from the middle of a fire and how high above the ground a snowball still falls into it, in metres: they end where its
# stones are
const EMBERS_WIDE := 0.95
const EMBERS_HIGH := 1.1
# How long its steam goes up, in seconds, how far down the flames go for it, and how soon they are down and up again
const STEAMS := 3.0
const DUCKS := 0.45
const DUCKS_IN := 0.12
const DUCKS_FOR := 1.4
# The eyes of whoever is on a dock or a bridge are at least this far above where it begins, in metres
const ON_DECK := 0.3
# What may be in the way of the camera, and from how far away nobody can be behind it. All that's lower than 0.7 m stays whole.
const SINGLE: Array[StringName] = [&"sign", &"rack", &"tent", &"shelter", &"oldTree", &"wreck", &"lighthouse"]
const LOW: Array[StringName] = [&"campfire", &"log", &"table"]
# How far the wind, or a line around it, may take something out of its box, in metres
const SWAYS := 0.5

var land: Land
var lamps: Lamps
var paints := ThingPaints.new()
var shelf: ThingShelf
var giving_way := GivingWay.new()
var decks: Array[Deck] = []
var deck_ways: Array[GivingWay] = []
var fires: Array[Lamps.Glow] = []
var spots := SpotLights.new()
var decorations := Decorations.new()
var melts := Callable():
	set(value):
		melts = value
		melted.fill(-1.0)
var melted: Array[float] = []
var flames: MultiMesh
# How much of each there is, from 0 to 1 (`WeatherNow`)
var rain := 0.0
var snow := 0.0
var logs: Dictionary[Prop, ThingTop] = {}
var table_lights: Array[Lamps.Glow] = []
var is_made := false
var _flames_paint: ShaderMaterial
var _height := 1.0
var _hissing := -1
# What fell into a fire just now, by its number: since when it steams, as in `Hisses`, how much, and on which side
var _doused: Dictionary[int, Vector4] = {}
var season := &"summer":
	set(value):
		season = value
		decorations.season = value
var shows_animals := true:
	set(value):
		shows_animals = value
		decorations.shows_animals = value


# `tell` hears how far it is, from 0 to 1
func make(its_land: Land, extras: Extras, its_lamps: Lamps, milliseconds := WORKS, tell := func(_part: float) -> void: pass) -> void:
	land = its_land
	lamps = its_lamps
	shelf = ThingShelf.open("island")
	var pause := Pause.new(milliseconds)
	# Unpacking it takes long enough
	if pause.is_due(): await pause.over()
	var groups: Dictionary[String, ThingJoiner] = {}
	# Shadows of all of them together are for the sun. Fires and lamps only get to some, and look six ways for that, so they have the tall things
	# one by one.
	var casts: Dictionary[String, ThingJoiner] = {}
	var by_fires: Dictionary[String, ThingJoiner] = {}
	var stones := ThingJoiner.new()
	var counts := {}
	for at_prop in land.props.size():
		var prop := land.props[at_prop]
		tell.call(JOINED * at_prop / land.props.size())
		if not SINGLE.has(prop.kind) and not LOW.has(prop.kind) and prop.kind != &"stone": continue
		var number: int = counts.get(prop.kind, 0)
		counts[prop.kind] = number + 1
		var shape := _shape_of(prop, number)
		var at := place_of(prop)
		var key := _group_of(prop)
		# Each has a lantern of its own, which leaves out its shadow
		var cast_key := "table %d" % number if prop.kind == &"table" else key
		if not casts.has(cast_key): casts[cast_key] = ThingJoiner.new()
		casts[cast_key].add_shadow(shape, at)
		if prop.kind != &"table":
			var fire_key := "%s %d" % [prop.kind, number] if SINGLE.has(prop.kind) else key
			if not by_fires.has(fire_key): by_fires[fire_key] = ThingJoiner.new()
			by_fires[fire_key].add_shadow(shape, at)
		if SINGLE.has(prop.kind): _stand(shape, at, paints.tents if prop.kind == &"tent" else paints.signs if prop.kind == &"sign" else paints.things)
		elif prop.kind == &"stone": stones.add(shape, at)
		else:
			if not groups.has(key): groups[key] = ThingJoiner.new()
			groups[key].add(shape, at, number if prop.kind == &"campfire" else -1)
			if prop.kind == &"log": logs[prop] = ThingTop.new(shape)
			if prop.kind == &"campfire": _add_fire(prop, number)
		if pause.is_due(): await pause.over()
	for i in land.decks.size():
		var deck := land.decks[i]
		var at := Transform3D(Basis(Vector3.UP, deck.rotation), Vector3(deck.x, 0, deck.z))
		var way := GivingWay.new()
		var shape := Decks.shape_of(deck, i)
		_stand(shape, at, paints.things, way)
		var cast := ThingJoiner.new()
		cast.add_shadow(shape, at)
		casts["deck %d" % i] = cast
		decks.append(deck)
		deck_ways.append(way)
		if pause.is_due(): await pause.over()
	for key in groups:
		_draw(groups[key].shape().mesh(), paints.things.whole)
		if pause.is_due(): await pause.over()
	if stones.places: _stand(stones.shape(), Transform3D.IDENTITY, paints.things)
	var table_casts: Array[MeshInstance3D] = []
	tell.call(JOINED)
	for key in casts:
		var cast := _cast(casts[key])
		if key.begins_with("table "): table_casts.append(cast)
		elif not key.begins_with("deck "): cast.layers = Crowd.SUN_ONLY
		if pause.is_due(): await pause.over()
	for key in by_fires:
		_cast(by_fires[key]).layers = Lamps.CASTS
		if pause.is_due(): await pause.over()
	tell.call(CAST)
	_make_flames()
	if pause.is_due(): await pause.over()
	add_child(spots)
	await spots.make(land, lamps, pause)
	table_lights = spots.tables
	for i in table_lights.size(): table_lights[i].cast = table_casts[i]
	shelf.forget()
	decorations.season = season
	add_child(decorations)
	# In the browser they may still be on their way, and nobody has to wait for them
	if Later.is_there(Later.THINGS): await decorations.make(land, extras)
	else: decorations.make(land, extras)
	is_made = true


func update(seconds: float, camera: Camera3D, eyes: Vector3, dark: float) -> void:
	if not is_made: return
	var from := camera.global_position
	giving_way.look(from, eyes)
	# Whoever is on top of one, or higher up than that, has nothing of it in the way
	for i in decks.size(): deck_ways[i].look(from, from if eyes.y > decks[i].top + ON_DECK else eyes)
	for i in fires.size():
		var fire := fires[i]
		fire.glow = clampf(fire.glow + (seconds / CATCHES if Here.is_lit(i) else -seconds / GOES_OUT), 0, 1)
		if fire.glow == melted[i]:
			if _doused.has(i): _show_fire(i)
			continue
		melted[i] = fire.glow
		_show_fire(i)
		if melts: melts.call(i, fire.at.x, fire.at.z, fire.glow)
	_fall_into_fires()
	spots.update(seconds, eyes, dark)
	decorations.update(seconds, camera, eyes, dark)


func glow_of(fire: int) -> float: return fires[fire].glow
# How much of its usual size the flames of a fire have that burns so much
static func flames_of(glow: float) -> float: return smoothstep(0.0, FIRST_FLAME_IN / CATCHES, glow) * lerpf(FIRST_FLAME, 1.0, glow)
# The same for the one closest to a spot that burns, which crackles as much
func flames_near(at: Vector3) -> float:
	var fire := Here.burning_near(at.x, at.z)
	return flames_of(fires[land.fires.find(fire)].glow) if fire else 0.0
func flames_at(fire: int) -> Vector3: return fires[fire].at
func set_fineness(pixels: float) -> void:
	paints.set_fineness(pixels)
	decorations.fineness = pixels
func shape(name: String) -> ThingShape: return shelf.shape(name)


func log_top(prop: Prop, x: float, z: float) -> float:
	if not logs.has(prop): return NAN
	var from := place_of(prop).affine_inverse() * Vector3(x, prop.y + 2, z)
	return prop.y + logs[prop].at(from.x, from.y, from.z) * prop.scale


static func place_of(prop: Prop) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, prop.rotation).scaled(Vector3.ONE * prop.scale), Vector3(prop.x, prop.y, prop.z))


# How a thing looks. `number` counts those of the same kind, for no two next to each other to be the same.
func _shape_of(prop: Prop, number: int) -> ThingShape:
	match prop.kind:
		&"log": return shelf.shape("log %d" % (number % 36))
		&"tent": return shelf.shape("tent %d" % (number % 4))
		&"table": return shelf.shape("table %d" % (number % 4))
		&"shelter": return shelf.shape("shelter %d" % prop.shape)
		&"stone": return shelf.shape("stone %d" % (prop.shape % 9))
		&"oldTree": return SpotLights.loosen(shelf.shape("old tree"))
		&"sign": return Signs.shape_of(prop)
	return shelf.shape(prop.kind)


# Which of them are drawn together
func _group_of(prop: Prop) -> String:
	var best := ""
	var least := TOGETHER
	for list: Array in [land.fires, land.spots]:
		for i in list.size():
			var away := prop.distance_to(list[i])
			if away >= least: continue
			least = away
			best = "%s %d" % ["fire" if list == land.fires else "spot", i]
	return best if best else "%d %d" % [floori(prop.x / SQUARE), floori(prop.z / SQUARE)]


func _draw(mesh: Mesh, paint: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


# Something tall enough for the player to be behind it
func _stand(shape: ThingShape, at: Transform3D, pair: ThingPaints.Pair, way := giving_way) -> void:
	var node := _draw(shape.mesh(), pair.whole)
	node.transform = at
	var box := at * shape.mesh().get_aabb()
	way.add(node, box.get_center(), box.size.length() / 2 + SWAYS, pair.whole, pair.clear)


func _cast(joiner: ThingJoiner) -> MeshInstance3D:
	var node := _draw(joiner.shape().shadow(), null)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return node


func _add_fire(prop: Prop, number: int) -> void:
	var fire := Lamps.Fire.new()
	fire.at = Vector3(prop.x, prop.y + LIGHT_ABOVE, prop.z)
	fire.glow = float(Here.is_lit(number))
	fires.append(fire)
	melted.append(-1.0)
	lamps.fires.append(fire)


# All of them at once
func _make_flames() -> void:
	flames = MultiMesh.new()
	flames.transform_format = MultiMesh.TRANSFORM_3D
	flames.mesh = Flames.sheets(Flames.EMBERS, Flames.PUFFS, Flames.WAFTS)
	flames.instance_count = fires.size()
	for i in fires.size(): _show_fire(i)
	var node := MultiMeshInstance3D.new()
	node.multimesh = flames
	_flames_paint = Flames.material(1.0)
	_flames_paint.set_shader_parameter(&"is_campfire", true)
	node.material_override = _flames_paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _show_fire(i: int) -> void:
	var fire := fires[i]
	paints.set_burning(i, fire.glow)
	var foot := fire.at + Vector3.DOWN * (LIGHT_ABOVE - FLAMES_ABOVE)
	flames.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(flames_of(fire.glow) * (1.0 - _ducked(i)), 0.0001)), foot))


# A snowball ended at a spot. Returns the number of the fire it fell into, which hisses and steams, or -1 if there's none that burns.
func douse(at: Vector3) -> int:
	for i in fires.size():
		var fire := fires[i]
		var away := at - (fire.at + Vector3.DOWN * LIGHT_ABOVE)
		if fire.glow < 0.5 or absf(away.y) > EMBERS_HIGH or Vector2(away.x, away.z).length() > EMBERS_WIDE: continue
		_doused[i] = Vector4(fposmod(SharedTime.exact, SharedTime.STARTS_OVER), 1.0, atan2(away.x, away.z), 0.0)
		_hissing = -1
		return i
	return -1


# How long ago something fell into a fire, in seconds
func _since_doused(i: int) -> float: return fposmod(SharedTime.exact - _doused[i].x, SharedTime.STARTS_OVER)


# How far down its flames are because of that, as a share of their height
func _ducked(i: int) -> float:
	if not _doused.has(i): return 0.0
	var since := _since_doused(i)
	return DUCKS * smoothstep(0.0, DUCKS_IN, since) * (1.0 - smoothstep(DUCKS_IN, DUCKS_FOR, since))


# How high flames burn in rain and snow, as a share of their height
static func flames_height(in_rain: float, in_snow: float) -> float:
	return 1.0 - maxf(in_rain * LOWER_IN_RAIN, in_snow * LOWER_IN_SNOW)


# What rain and snow do to the flames
func _fall_into_fires() -> void:
	var height := flames_height(rain, snow)
	if height != _height:
		_height = height
		_flames_paint.set_shader_parameter(&"height", height)
	for i: int in _doused.keys(): if _since_doused(i) > STEAMS: _doused.erase(i)
	var turn := Hisses.round_of(SharedTime.exact)
	if turn == _hissing: return
	_hissing = turn
	var hisses := PackedVector4Array()
	for i in fires.size():
		if _doused.has(i):
			hisses.append(_doused[i])
			continue
		var hiss := Hisses.at(fires[i].at.x, fires[i].at.z, turn, rain, snow)
		hisses.append(Vector4(fposmod(hiss.from, SharedTime.STARTS_OVER), hiss.strength * fires[i].glow, hiss.turn, 0.0))
	_flames_paint.set_shader_parameter(&"hisses", hisses)


# `Lamps` stays when an island goes. Leaving the tree isn't enough to tell: that also happens to whatever only moves.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE or not is_instance_valid(lamps): return
	for fire in fires: lamps.fires.erase(fire)
	for light in table_lights: lamps.remove(light)
