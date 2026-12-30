extends "res://tests/checks.gd"
# What there is to press in the world: next to what it's about, in front of nothing that matters, and all of it on the screen

const STEP := 1.0 / 60
const PILL := Vector2(110, 36)
const AWAY := 5.2

var above: AboveWorld
var camera := Camera3D.new()
var pill := Control.new()

func run() -> void:
	above = AboveWorld.new()
	camera.fov = 50.0
	root.add_child(camera)
	root.add_child(above)
	AboveWorld.offer_slot.add_child(pill)
	for size: Vector2 in [Vector2(1280, 720), Vector2(390, 844), Vector2(320, 568), Vector2(667, 375)]: await _at(size)
	await _says_above_all()
	pill.queue_free()
	AboveWorld.offer_slot.remove_child(pill)
	above.queue_free()
	camera.queue_free()

func _at(size: Vector2) -> void:
	root.size = Vector2i(size)
	await process_frame
	above.set_anchors_preset(Control.PRESET_TOP_LEFT)
	above.size = size
	var called := "%dx%d" % [size.x, size.y]
	pill.size = PILL
	# Something on a meadow: above it, as ever
	above.head = Vector3.INF
	above.hide_label(AboveWorld.offer_slot)
	var thing := Vector3(0, 0, -AWAY)
	_show(thing, 0.3)
	is_true(_pill().end.y <= _around(thing, 0.3).position.y and absf(_pill().get_center().x - size.x / 2) < 1, "%s: above what it's about" % called)
	# A bobber behind the player's own head, a catch in front of it, and food next to it
	above.head = Vector3(0, 0, -AWAY)
	for one: Array in [["behind the head", Vector3(0, -0.2, -AWAY * 1.7), 0.3], ["below the face", Vector3(0.1, -0.35, -AWAY + 0.3), 0.25], ["beside the head", Vector3(0.45, -0.1, -AWAY), 0.15]]:
		above.hide_label(AboveWorld.offer_slot)
		_show(one[1], one[2])
		is_true(not _pill().intersects(_around(above.head, AboveWorld.HEAD).grow(-1)), "%s, %s: not in front of the face" % [called, one[0]])
		if one[0] != "behind the head": is_true(not _pill().intersects(_around(one[1], one[2]).grow(-1)), "%s, %s: not in front of what it's about" % [called, one[0]])
		is_true(Rect2(Vector2.ZERO, size).encloses(_pill()), "%s, %s: all on the screen" % [called, one[0]])
	# Food over the fire, with a friend right behind it
	above.friend_head = Vector3(0.75, -0.3, -AWAY + 0.2)
	above.hide_label(AboveWorld.offer_slot)
	_show(Vector3(0.45, -0.1, -AWAY), 0.15)
	is_true(not _pill().intersects(_around(above.friend_head, AboveWorld.HEAD).grow(-1)), "%s: not in front of a friend's face" % called)
	is_true(not _pill().intersects(_around(above.head, AboveWorld.HEAD).grow(-1)), "%s: nor the own one with a friend there" % called)
	above.friend_head = Vector3.INF
	# Where a hint is already
	above.head = Vector3.INF
	above.hide_label(AboveWorld.offer_slot)
	_show(thing, 0.15)
	var hint := Control.new()
	root.add_child(hint)
	hint.size = PILL
	hint.position = _pill().position - Vector2(PILL.x / 2, 0)
	AboveWorld.hint = hint
	above.hide_label(AboveWorld.offer_slot)
	_show(thing, 0.15)
	is_true(not _pill().intersects(hint.get_global_rect()) and Rect2(Vector2.ZERO, size).encloses(_pill()), "%s: not behind a hint" % called)
	above.head = Vector3(0, 0, -AWAY)
	hint.free()
	# Said above the head, which goes over whatever is above it
	var tag := NameTag.new("")
	above.add(tag)
	above.own = tag
	tag.tell("Burnt to a crisp", 5.0)
	above.place(tag, Vector3(0, 0.6, -AWAY))
	for i in 60:
		_show(Vector3(0.1, 0.5, -AWAY), 0.15)
		await process_frame
	var words := Rect2(tag.position + tag.box.position, tag.box.size)
	is_true(words.size.x > 50 and not _pill().intersects(words), "%s: what they say isn't covered" % called)
	# A wheel right on top of them
	AboveWorld.wheel = Rect2(size / 2 - Vector2(150, 150), Vector2(300, 300))
	above.place(tag, Vector3(0, 0.1, -AWAY))
	for i in 60:
		above.update(camera)
		await process_frame
	words = Rect2(tag.position + tag.box.position, tag.box.size)
	# On a phone held sideways there isn't quite the room for both
	if size.y > 400: is_true(not words.intersects(AboveWorld.wheel) and Rect2(Vector2.ZERO, size).encloses(words), "%s: above a wheel, to be read" % called)
	AboveWorld.wheel = Rect2()
	above.take_out(tag)
	above.own = null
	above.hide_label(AboveWorld.offer_slot)
	_goes_over()

# Once a friend wants a hug there's one more thing to press, below what they said before that
func _says_above_all() -> void:
	const TWO_PILLS := 76.0
	var tag := NameTag.new("Birch")
	var name_pill := Control.new()
	name_pill.size = PILL
	AboveWorld.neighbor_slot.add_child(name_pill)
	above.add(tag)
	above.place(tag, Vector3(0, 0, -AWAY))
	above.neighbor = tag
	tag.slot = AboveWorld.neighbor_slot
	tag.tell("Wanna hug?", 5.0)
	for high: float in [PILL.y, TWO_PILLS, PILL.y]:
		name_pill.size.y = high
		for i in 3:
			above.update(camera)
			await process_frame
		is_true(absf(tag.box.size.y - high - NameTag.GAP - tag._remark.size.y) < 1, "what they say is right above %.0f pixels to press" % high)
	above.take_out(tag)
	AboveWorld.neighbor_slot.remove_child(name_pill)
	name_pill.free()

# It changes sides without a leap, and doesn't go back and forth
func _goes_over() -> void:
	above.head = Vector3.INF
	above.hide_label(AboveWorld.offer_slot)
	var thing := Vector3(0, 0, -AWAY)
	_show(thing, 0.2)
	var before := _pill().position
	above.head = thing + Vector3(0, 0.6, 0)
	var furthest := 0.0
	var turns := 0
	for i in 60:
		var side: int = above._sides[AboveWorld.offer_slot]
		above.update(camera)
		furthest = maxf(furthest, _pill().position.distance_to(before))
		before = _pill().position
		turns += int(side != above._sides[AboveWorld.offer_slot])
	is_true(turns <= 1, "one side after the other")
	is_true(furthest < 60, "glides over: %.0f pixels at most" % furthest)
	# Out of the picture and back: where it would be if it had never been anywhere else
	for away: Vector3 in [Vector3(0, 0, AWAY), Vector3(AWAY * 20, 0, -AWAY)]:
		above.head = thing + Vector3(0, 0.6, 0)
		for i in 60: _show(thing, 0.2)
		_show(away, 0.2)
		is_true(not AboveWorld.offer_slot.visible, "out of the picture")
		above.head = Vector3.INF
		_show(thing, 0.2)
		var back := _pill()
		above.hide_label(AboveWorld.offer_slot)
		_show(thing, 0.2)
		is_equal(back, _pill(), "where it belongs at once when it's back")

func _show(at: Vector3, reach: float) -> void:
	above.place_beside(AboveWorld.offer_slot, at, reach)
	above.update(camera)

func _pill() -> Rect2: return Rect2(AboveWorld.offer_slot.position - Vector2(PILL.x / 2, PILL.y), PILL)

func _around(at: Vector3, reach: float) -> Rect2: return AboveWorld._around(camera.unproject_position(at), AboveWorld._across(camera, at, reach))
