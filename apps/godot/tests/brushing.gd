extends "res://tests/checks.gd"
# How often plants rustle when someone gets through them: about once for each, however fast they are, and not all the time

const OFTEN := 60.0
const RUNNING := 6.4
const WALKING := 2.0

# Plants stand every so many metres along z, as wide as `radius`
class Field:
	extends Plants
	var apart := 1.0
	var radius := 0.4
	var kind := &"fern"
	func loose_near(x: float, z: float) -> Array[Plants.Loose]:
		var found: Array[Plants.Loose] = []
		for i in range(-1, 2):
			var one := Plants.Loose.new()
			one.kind = kind
			one.at = Vector3(0, 0, (roundf(z / apart) + i) * apart)
			one.radius = radius
			one.colors = ["#ffffff"]
			if absf(one.at.x - x) < Plants.SQUARE: found.append(one)
		return found

func run() -> void:
	# One every 5 metres
	is_equal(_rustles(RUNNING, 5.0, 0.4, 20.0), 4, "running past four bushes")
	is_equal(_rustles(WALKING, 5.0, 0.4, 20.0), 4, "and walking")
	# Ferns next to ferns
	var dense := _rustles(RUNNING, 0.7, 0.4, 12.0)
	is_true(dense >= 5 and dense <= 8, "running for 1.9 seconds through ferns rustles %d times" % dense)
	# Through a single one that's huge
	var wide := _rustles(WALKING, 10.0, 9.0, 5.0)
	is_true(wide >= 3 and wide <= 4, "5 metres through one bush rustle %d times" % wide)
	is_equal(_rustles(0.0, 1.0, 0.4, 0.0), 0, "nobody rustles who stands still")

# How often it rustles for someone who gets so far
func _rustles(speed: float, apart: float, radius: float, far: float) -> int:
	var particles := Particles.new()
	var feet := Feet.new(particles)
	var field := Field.new()
	field.apart = apart
	field.radius = radius
	feet.plants = field
	var count := [0]
	feet.brushed.connect(func(_id: Variant, _pose: Pose, _amount: float) -> void: count[0] += 1)
	var pose := Pose.new()
	pose.grounded = true
	pose.speed = speed
	var last := Feet.Seen.new()
	last.grounded = true
	last.brushed_at = Vector3(0, 0, apart / 2.0)
	var walker := { steps = 0, side = 1, foot = Vector3.ZERO }
	var steps := roundi(far / speed * OFTEN) if speed else roundi(OFTEN)
	for i in steps:
		feet.time += 1.0 / OFTEN
		feet.walk(1, pose, Vector3(0, 0, apart / 2.0 + speed * i / OFTEN), last, 0.0, walker)
	field.free()
	particles.free()
	return count[0]
