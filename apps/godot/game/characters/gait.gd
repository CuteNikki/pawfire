class_name Gait
extends RefCounted
## Counts someone's steps: every time a foot that was up comes down is one, and both at once are one as well.

## How many there have been.
var count := 0
## Which foot the last one was: 1 for the left, -1 for the right, and 0 for both.
var side := 0
## Whether each foot is on the ground.
var left_down := true
var right_down := true
## Whether a foot was up at all since it last stood there.
var is_going := false


func update(is_left_down: bool, is_right_down: bool) -> void:
	var left := is_left_down and not left_down
	var right := is_right_down and not right_down
	left_down = is_left_down
	right_down = is_right_down
	if not is_left_down or not is_right_down: is_going = true
	if not left and not right: return
	count += 1
	side = int(left) - int(right)


## Has both on the ground without a step.
func stand() -> void:
	left_down = true
	right_down = true
	is_going = false
