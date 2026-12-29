class_name SnowballLanding
extends RefCounted
## When and where a snowball ends if nobody is in its way, the same for everyone who sees it. How it flies is up to
## `SnowballRules`.

## Whatever is this close below the edge of a roof hits it, in metres.
const EDGE := 0.3
## This much above planks still counts as above them, in metres.
const ABOVE := 0.05

## In seconds after it was thrown.
var time: float
var x: float
var y: float
var z: float
## 'solid' for the ground or something hard, 'branches' of a tree, or 'water'
var hit: StringName


func _init(its_time: float, at_x: float, at_y: float, at_z: float, what: StringName) -> void:
	time = its_time
	x = at_x
	y = at_y
	z = at_z
	hit = what


func place() -> Vector3:
	return Vector3(x, y, z)


## `others` are more things to hit.
static func of(land: Land, from: Vector3, velocity: Vector3, others: Array[Prop] = []) -> SnowballLanding:
	# Half of the digits aren't enough for everyone to see the same
	var before_x: float = from.x
	var before_y: float = from.y
	var before_z: float = from.z
	var seconds := SnowballRules.TICK
	while seconds < SnowballRules.LONGEST_THROW:
		var at_x := from.x + velocity.x * seconds
		var at_y := from.y + velocity.y * seconds - SnowballRules.GRAVITY * seconds * seconds / 2
		var at_z := from.z + velocity.z * seconds
		var ground := land.terrain_height(at_x, at_z)
		if (at_y <= 0 and ground < 0) or land.in_spring(at_x, at_y, at_z) > 0:
			return SnowballLanding.new(seconds, at_x, at_y, at_z, &'water')
		if at_y < ground or _lands_on_planks(land, at_x, at_z, before_y, at_y):
			return SnowballLanding.new(seconds, at_x, maxf(at_y, ground), at_z, &'solid')
		for props: Array[Prop] in [land.near(at_x, at_z), others]:
			for prop in props:
				var what := _hits(prop, before_x, before_y, before_z, at_x, at_y, at_z)
				if what: return SnowballLanding.new(seconds, before_x, before_y, before_z, what)
		before_x = at_x
		before_y = at_y
		before_z = at_z
		seconds += SnowballRules.TICK
	return SnowballLanding.new(SnowballRules.LONGEST_THROW, before_x, before_y, before_z, &'solid')


## Whether anything hard, planks from above or the branches of a tree are at `at`, on the way there from `before`, but for some of them.
static func is_in_the_way(land: Land, before: Vector3, at: Vector3, others: Array[Prop] = [], but: Array[Prop] = []) -> bool:
	if _lands_on_planks(land, at.x, at.z, before.y, at.y): return true
	for props: Array[Prop] in [land.near(at.x, at.z), others]:
		for prop in props:
			if _hits(prop, before.x, before.y, before.z, at.x, at.y, at.z) and prop not in but: return true
	return false


static func _lands_on_planks(land: Land, x: float, z: float, before: float, y: float) -> bool:
	if not land.is_by_planks(x, z): return false
	for deck in land.decks:
		var top := deck.top_at(x, z)
		if y < top and before >= top - ABOVE: return true
	return false


static func _hits(
	prop: Prop, before_x: float, before_y: float, before_z: float, x: float, y: float, z: float
) -> StringName:
	var kind: Dictionary = PropKinds.KINDS[prop.kind]
	var snowballs: Dictionary = kind.snowballs
	var branches: Dictionary = kind.branches
	var dx := x - prop.x
	var dz := z - prop.z
	var far := sqrt(dx * dx + dz * dz)
	var up := (y - prop.y) / prop.scale
	if branches and up > branches.from and up < branches.to:
		var wide: float = branches.wide * (branches.to - up) / (branches.to - branches.from)
		if far < wide * prop.scale: return &'branches'
	if snowballs.is_empty(): return &''
	if snowballs.has('high'):
		if up >= snowballs.high: return &''
		if not snowballs.has('half'):
			var wide: float = snowballs.wide * prop.scale if snowballs.has('wide') else prop.radius
			return &'solid' if far < wide else &''
		var ahead := sin(prop.rotation)
		var aside := cos(prop.rotation)
		var is_in: bool = absf(dx * ahead + dz * aside) < snowballs.depth * prop.scale \
			and absf(dx * aside - dz * ahead) < snowballs.half * prop.scale
		return &'solid' if is_in else &''
	var top := Surfaces.top_of(prop, x, z)
	if top == -INF: return &''
	if snowballs.up_to == &'top': return &'solid' if y < top else &''
	# Through the cloth or the planks, from either side
	var last := Surfaces.top_of(prop, before_x, before_z)
	var under := Surfaces.underside_of(prop, x, z)
	if last == -INF: return &'solid' if y < top and y > minf(under, top - EDGE) else &''
	return &'solid' if (y >= under if before_y < last else y < top) else &''
