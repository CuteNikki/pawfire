class_name Walkers
extends WorldPart
# Everyone at the camp the way the grass, the snow and small animals notice them: where they step, and how still they are

# What everyone's feet do, for all that hears or sees it: { at, speed, pose, steps, feet_together } by id
var by_id := {}
# Those of them who moved in the last frame
var _walked: Array[Dictionary] = []
# By which id the player is among them
var own_id := ""
# The same people, for small animals
var visitors: Array[Visitor] = []
var _visitor_of: Dictionary[String, Visitor] = {}
# Who has a butterfly on their head, or null
var _host: Visitor

func forget(id: String) -> void:
	by_id.erase(id)
	if not _visitor_of.has(id): return
	visitors.erase(_visitor_of[id])
	_visitor_of.erase(id)

# Whether animals can see someone
func show(id: String, is_shown: bool) -> void: if _visitor_of.has(id): _visitor_of[id].is_shown = is_shown

func find(seconds: float) -> void:
	for walker in _walked: walker.rests = true
	_walked.clear()
	for visitor in visitors: visitor.still += seconds
	# Someone new counts as well, even if they don't move yet
	var moved: Array = world.company.moved if by_id.size() == everyone.size() else everyone.values()
	for one: Avatar in moved:
		var id: String = one.id if one is RemoteAvatar else own_id
		var walker: Dictionary = by_id.get_or_add(id, { at = Vector3.ZERO, speed = 0.0, pose = one.pose, steps = 0, side = 0, foot = Vector3.ZERO, stamps = 0, changes = -1, rests = false })
		if walker.changes == one.changes: continue
		walker.rests = false
		_walked.append(walker)
		walker.changes = one.changes
		walker.at = one.pose.place()
		walker.speed = one.pose.speed
		var steps := one.animal.steps()
		if steps != walker.steps:
			walker.steps = steps
			walker.side = one.animal.step_side()
			walker.foot = one.animal.foot_at(walker.side)
		if one.animal.stamps() != walker.stamps:
			walker.stamps = one.animal.stamps()
			world.footfalls.stamp(id, one.animal.foot_at(one.animal.stamp_side()), one.animal.stamp_side() == 0, one.pose.place())
		walker.wide = 0.42 if one.is_afloat() else Splashes.WIDE
		if not _visitor_of.has(id):
			_visitor_of[id] = Visitor.new()
			_visitor_of[id].id = id
			visitors.append(_visitor_of[id])
		var visitor := _visitor_of[id]
		var at := one.at()
		# A head with a paw on it is no place to land either
		var has_moved := visitor.at.distance_squared_to(at) > 0.005 * 0.005 or one.animal.is_patted() or Animal.is_touch(one.animal.emote)
		if has_moved: visitor.still = 0.0
		visitor.at = at
		visitor.head = one.animal.head_top()
		visitor.is_shown = one.visible

# Whoever has a butterfly on their head holds it still
func seat_guest(host: Visitor) -> void:
	if host == _host: return
	if _host and everyone.has(_host.id): everyone[_host.id].animal.has_guest = false
	if host and everyone.has(host.id): everyone[host.id].animal.has_guest = true
	_host = host
