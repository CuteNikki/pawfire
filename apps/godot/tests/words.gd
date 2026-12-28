extends "res://tests/checks.gd"
# Whether what the player says can be read while they look at whoever they talk to

# How long it takes until all of it is where it goes, in ms
const SETTLES := 800
const LONG := "Hello, does anyone want to come fishing with me at the river?"

func _boxed(tag: NameTag) -> Rect2: return Rect2(tag.position + tag.box.position, tag.box.size)

func run() -> void:
	root.size = Vector2i(1280, 720)
	var above := AboveWorld.new()
	root.add_child(above)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(Vector3(0, 2.2, 5), Vector3(0, 1.4, 0))
	var mine := NameTag.new()
	var other := NameTag.new("Bee")
	var third := NameTag.new("Cleo")
	for tag: NameTag in [mine, other, third]: above.add(tag)
	above.own = mine
	above.place(mine, Vector3(0, 1.6, 0))
	above.place(other, Vector3(0.1, 1.6, -1.2))
	above.place(third, Vector3(0.1, 1.6, -1.6))
	mine.say([{ text = LONG, mention = false }], 60, false)
	var goes_on := func() -> void:
		var until := Time.get_ticks_msec() + SETTLES
		while Time.get_ticks_msec() < until:
			above.update(camera)
			await process_frame
	await goes_on.call()
	var usual := mine.position
	is_true(_boxed(mine).size.y > 0 and _boxed(mine).intersects(_boxed(other)), "it would be behind the other one's name")
	above.neighbor = other
	await goes_on.call()
	is_true(not _boxed(mine).intersects(_boxed(other)) and mine.position.y < usual.y, "what the player says goes above the name of whoever is close")
	other.say([{ text = "That sounds nice!", mention = false }], 60, false)
	await goes_on.call()
	is_true(not _boxed(mine).intersects(_boxed(other)), "and above what they say")
	is_true(_boxed(mine).position.y >= 0, "but not out of the picture")
	above.place(other, Vector3(3, 1.6, -1.2))
	await goes_on.call()
	is_equal(mine.position, usual, "and back once they are beside each other")
	above.take_out(other)
	await goes_on.call()
	is_equal(mine.position, usual, "nothing is left of whoever goes")
	above.free()
	camera.free()
