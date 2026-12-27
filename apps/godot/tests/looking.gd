extends "res://tests/checks.gd"
# How often someone finds out what's around them: in each frame while they move, and only a few times a second while they stand still,
# but at once when they are put somewhere else

const STEP := 1.0 / 60

class Counting extends Avatar:
	var looks := 0
	func _look_around(to: Pose) -> void:
		looks += 1
		super(to)

func run() -> void:
	var land := Land.new(&"small", 7)
	Here.settle(land)
	var avatar := Counting.new(Looks.random_look(func() -> float: return 0.3), "Ada")
	root.add_child(avatar)
	var dry := Pose.at(Vector3(land.spawn.x, land.floor_height(land.spawn.x, land.spawn.z), land.spawn.z))
	avatar.place(dry)
	_stay(avatar, dry, 1)
	is_equal(avatar.looks, 1, "once they are there")
	_stay(avatar, dry, 60)
	is_true(avatar.looks >= 5 and avatar.looks <= 7, "about five times a second while they stand still: %d" % avatar.looks)
	avatar.looks = 0
	var walks := Pose.at(dry.place())
	for i in 30:
		walks = Pose.at(walks.place())
		walks.x += 0.05
		walks.y = land.floor_height(walks.x, walks.z)
		avatar.update(walks, STEP, 0.0, 0.0)
	is_equal(avatar.looks, 30, "in each frame on their way")
	# In the sea, with something that floats
	var x := land.half - 1
	while land.floor_height(x, 0) > -Movement.FLOAT_DEPTH * 2: x -= 1
	var wet := Pose.at(Vector3(x, -Movement.FLOAT_DEPTH - 0.1, 0))
	avatar.animal.has_floatie = true
	avatar.place(wet)
	_stay(avatar, wet, 1)
	is_true(avatar.is_afloat(), "they float")
	avatar.place(dry)
	_stay(avatar, dry, 1)
	is_true(not avatar.is_afloat(), "and don't anymore in the first frame at home")
	avatar.queue_free()

func _stay(avatar: Avatar, there: Pose, frames: int) -> void: for i in frames: avatar.update(there, STEP, 0.0, 0.0)
