class_name AboveWorld
extends Control
# Keeps names and whatever else belongs to a spot in the world over it, below the rest of the interface (labels.ts)

# Labels stay this far past the sides of the picture, in pixels: half as wide as the widest one, and a bit
const PAST := 200.0
# What stays free around the edge of the screen, and between two of them, in pixels
const EDGE := 8.0
const GAP := 4.0
# How big a ball around someone's head is, that nothing to press goes in front of, in metres, and where its middle is, seen from
# where the head turns
const HEAD := 0.42
const HEAD_MIDDLE := Vector3(0, 0.26, 0)
# What's to press goes above what it's about if it can, or else beside or below it: how much better that is, in pixels that it would
# be closer. It stays on the side it's on unless another one is better by this much, and glides over then.
const SIDES: Array[Vector2] = [Vector2.UP, Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN]
const WORSE: Array[float] = [0.0, 30.0, 30.0, 80.0]
const STAYS := 40.0
const GLIDES := 14.0
# How much worse every square pixel is that covers something, and how many things there can be to get past
const COVERS := 1.0
const TRIES := 4

# For the interface: what's in them grows up and to both sides of a spot. In place of the name of whoever is close enough to do
# something with, and above what there is to do right here.
static var neighbor_slot := _slot()
static var offer_slot := _slot()
# Both of them, as big as the screen. The interface has it where nothing that's only there to be read covers what there is to press.
static var prompts := _prompts()
# The first hints, which what there is to press here isn't behind, or nothing while there are none
static var hint: Control
# The chat, whose corner stays free as well
static var chat: ChatBox
# Where a wheel is right now, which is in front of all of this
static var wheel := Rect2()

# What the player says, and the tag of whoever is close enough to do something with, or null
var own: NameTag
var neighbor: NameTag
# Where the player's own head turns, or nowhere while there's none to be seen
var head := Vector3.INF
# The same for whoever is close enough to do something with
var friend_head := Vector3.INF
# How far the player's words are moved up, in pixels
var _up := 0.0

# Where each of them is in the world
var _spots: Dictionary[Control, Vector3] = {}
var _shown: Array[Control] = []
# What some slots are about, as how big a ball around their spot has to be seen, in metres, and in pixels for now
var _reaches: Dictionary[Control, float] = {}
var _wide: Dictionary[Control, float] = {}
# Which of `SIDES` they are on, and how far from the middle of what they're about
var _sides: Dictionary[Control, int] = {}
var _offsets: Dictionary[Control, Vector2] = {}

static func _slot() -> Control:
	var slot := Control.new()
	slot.mouse_filter = MOUSE_FILTER_IGNORE
	slot.visible = false
	return slot

static func _prompts() -> Control:
	var all := Control.new()
	all.mouse_filter = MOUSE_FILTER_IGNORE
	all.set_anchors_preset(PRESET_FULL_RECT)
	for slot in [neighbor_slot, offer_slot]: all.add_child(slot)
	return all

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	clip_contents = true

# With the program, as nobody takes them anymore
static func free_slots() -> void: prompts.free()

func add(label: Control) -> void:
	label.visible = false
	add_child(label)

func take_out(label: Control) -> void:
	_spots.erase(label)
	if label == neighbor: neighbor = null
	label.queue_free()

# Where it is from now on, or nowhere to be seen
func place(label: Control, at: Vector3) -> void: _spots[label] = at
# Next to something, which can still be seen: a ball around `middle` that reaches so far, in metres
func place_beside(label: Control, middle: Vector3, reach: float) -> void:
	place(label, middle)
	_reaches[label] = reach

func hide_label(label: Control) -> void:
	if not _spots.erase(label): return
	_reaches.erase(label)
	_sides.erase(label)
	label.visible = false

func update(camera: Camera3D) -> void:
	_shown.clear()
	var from := camera.global_position
	for label in _spots:
		var at := _spots[label]
		if camera.is_position_behind(at):
			label.visible = false
			_sides.erase(label)
			continue
		var on_screen := camera.unproject_position(at)
		var is_in_picture := on_screen.x > -PAST and on_screen.x < size.x + PAST and on_screen.y > -PAST and on_screen.y < size.y + PAST
		label.visible = is_in_picture
		if not is_in_picture:
			# Back in it, it's where it belongs at once, instead of gliding there from another side
			_sides.erase(label)
			continue
		label.position = on_screen
		if _reaches.has(label): _wide[label] = _across(camera, at, _reaches[label])
		if label.get_parent() == self: _shown.append(label)
	# Whoever is closer is in front
	_shown.sort_custom(func(a: Control, b: Control) -> bool: return from.distance_squared_to(_spots[a]) > from.distance_squared_to(_spots[b]))
	for i in _shown.size(): if _shown[i].z_index != i: _shown[i].z_index = i
	_make_room(camera.get_process_delta_time())
	_arrange_slots(camera)

# The player mostly looks at whoever they talk to, whose name would be in front of what they say. So that goes up, above the name
# and all the other one says, and above a wheel as well, or nobody would read there that they are about to go under.
func _make_room(seconds: float) -> void:
	const RISES := 12.0
	var up := 0.0
	if neighbor: neighbor.follow_slot()
	if own and own.visible and own.has_bubbles():
		var mine := Rect2(own.position + own.box.position, own.box.size)
		var theirs: Array[Rect2] = []
		if wheel: theirs.append(wheel)
		if neighbor and neighbor.visible: theirs.append(Rect2(neighbor.position + neighbor.box.position, neighbor.box.size))
		for one in theirs: if mine.grow(GAP).intersects(one): up = maxf(up, clampf(mine.end.y - one.position.y + GAP, 0.0, maxf(0.0, mine.position.y - EDGE)))
	_up = lerpf(_up, up, 1.0 - exp(-RISES * seconds))
	if own: own.position.y -= roundf(_up)

# How many pixels something so many metres large takes up there
static func _across(camera: Camera3D, at: Vector3, metres: float) -> float:
	return camera.unproject_position(at).distance_to(camera.unproject_position(at + camera.global_basis.y * metres))

# What's to press is never cut off by the edge of the screen, and never in front of what it's about, the head of the player or of whoever
# is close by, that one's name, or what the player says, nor where a hint or the chat is
func _arrange_slots(camera: Camera3D) -> void:
	if not neighbor_slot.visible and not offer_slot.visible: return
	var taken: Array[Rect2] = []
	for one: Vector3 in [head, friend_head]: if one != Vector3.INF and not camera.is_position_behind(one): taken.append(_around(camera.unproject_position(one), _across(camera, one, HEAD)))
	if own and own.visible and own.has_bubbles(): taken.append(Rect2(own.position + own.box.position, own.box.size))
	if is_instance_valid(hint) and hint.is_visible_in_tree(): taken.append(hint.get_global_rect())
	var lines := chat.covers() if is_instance_valid(chat) and chat.is_visible_in_tree() else Rect2()
	if lines: taken.append(lines)
	for slot in [neighbor_slot, offer_slot]:
		var inner: Control = slot.get_child(0) if slot.get_child_count() > 0 else null
		if not slot.visible or not inner or not inner.visible or inner.size.x == 0: continue
		if _reaches.has(slot): slot.position = _beside(slot, inner.size, taken, camera.get_process_delta_time())
		# It has it in its middle, at the bottom
		var rect := _inside(Rect2(slot.position - Vector2(inner.size.x / 2, inner.size.y), inner.size))
		slot.position = rect.position + Vector2(inner.size.x / 2, inner.size.y)
		taken.append(rect)

static func _around(middle: Vector2, wide: float) -> Rect2: return Rect2(middle - Vector2(wide, wide), Vector2(wide, wide) * 2)

func _inside(rect: Rect2) -> Rect2:
	rect.position = rect.position.clamp(Vector2(EDGE, EDGE), (size - rect.size - Vector2(EDGE, EDGE)).max(Vector2(EDGE, EDGE)))
	return rect

# Where the middle of the lower edge of something that large goes, next to what it's about
func _beside(slot: Control, large: Vector2, taken: Array[Rect2], seconds: float) -> Vector2:
	var at := slot.position
	var about := _around(at, _wide.get(slot, 0.0))
	var before: int = _sides.get(slot, -1)
	var best := -1
	var least := INF
	var goes := Vector2.ZERO
	for i in SIDES.size():
		var rect := _inside(_past(SIDES[i], Rect2(at - large / 2, large), about, taken))
		var middle := rect.get_center()
		var cost := middle.distance_to(at) - absf(SIDES[i].x) * large.x / 2 + WORSE[i] + rect.intersection(about).get_area() * COVERS
		for one in taken: cost += rect.intersection(one).get_area() * COVERS
		if i == before: cost -= STAYS
		if cost >= least: continue
		least = cost
		best = i
		goes = middle - at + Vector2(0, large.y / 2)
	_sides[slot] = best
	_offsets[slot] = goes if before < 0 else (_offsets[slot] as Vector2).lerp(goes, 1.0 - exp(-GLIDES * seconds))
	return (at + _offsets[slot]).round()

# That way until it's in front of nothing anymore, beginning on the screen: what it's about can be past the edge
func _past(side: Vector2, rect: Rect2, about: Rect2, taken: Array[Rect2]) -> Rect2:
	rect = _inside(_next_to(side, rect, about))
	for i in TRIES:
		var is_free := true
		for one in taken:
			if not rect.intersects(one): continue
			rect = _next_to(side, rect, one)
			is_free = false
		if is_free: break
	return rect

static func _next_to(side: Vector2, rect: Rect2, thing: Rect2) -> Rect2:
	match side:
		Vector2.UP: rect.position.y = thing.position.y - GAP - rect.size.y
		Vector2.DOWN: rect.position.y = thing.end.y + GAP
		Vector2.LEFT: rect.position.x = thing.position.x - GAP - rect.size.x
		_: rect.position.x = thing.end.x + GAP
	return rect
