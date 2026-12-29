class_name AboveWorld
extends Control
# Keeps names and whatever else belongs to a spot in the world over it, below the rest of the interface (labels.ts)

# Labels stay this far past the sides of the picture, in pixels: half as wide as the widest one, and a bit
const PAST := 200.0

# For the interface: what's in them grows up and to both sides of a spot. In place of the name of whoever is close enough to do
# something with, and above what there is to do right here.
static var neighbor_slot := _slot()
static var offer_slot := _slot()
# Both of them, as big as the screen. The interface has it where nothing that's only there to be read covers what there is to press.
static var prompts := _prompts()

# What the player says, and the tag of whoever is close enough to do something with, or null
var own: NameTag
var neighbor: NameTag
# How far the player's words are moved up, in pixels
var _up := 0.0

# Where each of them is in the world
var _spots: Dictionary[Control, Vector3] = {}
var _shown: Array[Control] = []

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
func hide_label(label: Control) -> void: if _spots.erase(label): label.visible = false

func update(camera: Camera3D) -> void:
	_shown.clear()
	var from := camera.global_position
	for label in _spots:
		var at := _spots[label]
		if camera.is_position_behind(at):
			label.visible = false
			continue
		var on_screen := camera.unproject_position(at)
		var is_in_picture := on_screen.x > -PAST and on_screen.x < size.x + PAST and on_screen.y > -PAST and on_screen.y < size.y + PAST
		label.visible = is_in_picture
		if not is_in_picture: continue
		label.position = on_screen
		if label.get_parent() == self: _shown.append(label)
	# Whoever is closer is in front
	_shown.sort_custom(func(a: Control, b: Control) -> bool: return from.distance_squared_to(_spots[a]) > from.distance_squared_to(_spots[b]))
	for i in _shown.size(): if _shown[i].z_index != i: _shown[i].z_index = i
	_arrange_slots()
	_make_room(camera.get_process_delta_time())

# The player mostly looks at whoever they talk to, whose name would be in front of what they say. So that goes up, above the name
# and all the other one says.
func _make_room(seconds: float) -> void:
	const EDGE := 8.0
	const GAP := 4.0
	const GLIDES := 12.0
	var up := 0.0
	if own and own.visible and neighbor and neighbor.visible and own.has_bubbles():
		var mine := Rect2(own.position + own.box.position, own.box.size)
		var theirs := Rect2(neighbor.position + neighbor.box.position, neighbor.box.size)
		if mine.grow(GAP).intersects(theirs): up = clampf(mine.end.y - theirs.position.y + GAP, 0.0, maxf(0.0, mine.position.y - EDGE))
	_up = lerpf(_up, up, 1.0 - exp(-GLIDES * seconds))
	if own: own.position.y -= roundf(_up)

# What's to press is never cut off by the edge of the screen, below what someone says, or below each other
func _arrange_slots() -> void:
	const EDGE := 8.0
	const GAP := 4.0
	var above := Rect2()
	for slot in [neighbor_slot, offer_slot]:
		var inner: Control = slot.get_child(0) if slot.get_child_count() > 0 else null
		if not slot.visible or not inner or not inner.visible or inner.size.x == 0: continue
		# It has it in its middle, at the bottom
		var half := inner.size.x / 2 + EDGE
		slot.position.x = clampf(slot.position.x, half, maxf(size.x - half, half))
		var rect := Rect2(slot.position - Vector2(inner.size.x / 2, inner.size.y), inner.size)
		if rect.intersects(above): slot.position.y += above.end.y + GAP - rect.position.y
		above = rect
