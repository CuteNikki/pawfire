class_name Gait
extends RefCounted
## Counts someone's steps: every time a foot that was up comes down is one, and both at once are one as well.

## How many there have been.
var count := 0
## Which foot the last one was: 1 for the left, -1 for the right, and 0 for both.
var side := 0
var _left_down := true
var _right_down := true


func update(left_down: bool, right_down: bool) -> void:
	var left := left_down and not _left_down
	var right := right_down and not _right_down
	_left_down = left_down
	_right_down = right_down
	if not left and not right: return
	count += 1
	side = int(left) - int(right)
