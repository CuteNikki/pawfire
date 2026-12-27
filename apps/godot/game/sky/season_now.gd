class_name SeasonNow
extends RefCounted
# The season around the player, on its way from one to the next (seasons.ts)

const NATURES: Array[String] = ["spring", "summer", "fall", "winter"]
# How long it takes to get from one season to another, in seconds
const TURNS := 4.0

# How much of each season it is: spring, summer, fall and winter as x, y, z and w, together always 1
var shares := Vector4(0, 1, 0, 0)
# Whether it's turning right now
var turning := false
var started := false

func update(nature: String, seconds: float) -> void:
	var most := seconds / TURNS if started else 1.0
	started = true
	turning = false
	for i in NATURES.size():
		var goal := float(NATURES[i] == nature)
		if shares[i] != goal: turning = true
		shares[i] = move_toward(shares[i], goal, most)

# How much of a season it is, from 0 to 1
func share_of(nature: String) -> float: return shares[NATURES.find(nature)]
