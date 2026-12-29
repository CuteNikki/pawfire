class_name LandField
extends RefCounted
## Values on a grid around 0, 0, each worked out the first time someone asks for it. In between, it's the two triangles that
## each square is drawn as, so that feet are exactly on the ground. They are kept with half of the digits, as in Pawfire, so
## everything made out of them is the same as there.

## Half its width in metres. Everything further out is like its edge.
var half: float
## How many corners there are in a row.
var side: int
## NAN for those that nobody asked for yet.
var values: PackedFloat32Array


func _init(its_half: float) -> void:
	half = its_half
	side = roundi(half * 2 / Land.CELL) + 1
	values.resize(side * side)
	values.fill(NAN)


## What it's at a corner of the grid. Each kind of field has its own way.
func _work_out(_column: int, _row: int) -> float:
	return 0.0


## The value at a corner of the grid, by its place in `values`.
func corner(i: int) -> float:
	var known := values[i]
	if not is_nan(known): return known
	values[i] = _work_out(i % side, i / side)
	return values[i]


## Works out all corners that nobody asked for yet, in one row of the squares of `LandCoast.BLOCK`.
func finish_row(row: int) -> void:
	var cells := LandCoast.BLOCK_CELLS
	var end := side if (row + 1) * cells >= side - 1 else (row + 1) * cells
	for i in range(row * cells * side, end * side):
		if is_nan(values[i]): values[i] = _work_out(i % side, i / side)


func at(x: float, z: float) -> float:
	var last := side - 1
	var gx := clampf((x + half) / Land.CELL, 0, last)
	var gz := clampf((z + half) / Land.CELL, 0, last)
	var column := mini(last - 1, int(gx))
	var row := mini(last - 1, int(gz))
	var fx := gx - column
	var fz := gz - row
	var i := row * side + column
	var right := values[i + 1]
	if is_nan(right): right = corner(i + 1)
	var below := values[i + side]
	if is_nan(below): below = corner(i + side)
	if fx + fz <= 1:
		var near := values[i]
		if is_nan(near): near = corner(i)
		return near + fx * (right - near) + fz * (below - near)
	var far := values[i + side + 1]
	if is_nan(far): far = corner(i + side + 1)
	return far + (1 - fx) * (below - far) + (1 - fz) * (right - far)


## Adds what it's `at` some of the steps of a straight way: all at once, as this is asked very often.
func add_along(found: PackedFloat32Array, from: Vector3, to: Vector3, steps: int, first: int, last: int) -> void:
	var most := side - 1
	for step in range(first, last + 1):
		var spot := from.lerp(to, step / float(steps))
		var gx := clampf((spot.x + half) / Land.CELL, 0, most)
		var gz := clampf((spot.z + half) / Land.CELL, 0, most)
		var column := mini(most - 1, int(gx))
		var row := mini(most - 1, int(gz))
		var fx := gx - column
		var fz := gz - row
		var i := row * side + column
		var right := values[i + 1]
		var below := values[i + side]
		var other := values[i] if fx + fz <= 1 else values[i + side + 1]
		if is_nan(right + below + other): found.append(at(spot.x, spot.z))
		elif fx + fz <= 1: found.append(other + fx * (right - other) + fz * (below - other))
		else: found.append(other + (1 - fx) * (below - other) + (1 - fz) * (right - other))


## Whether a straight way, without its two ends, stays above it, and above 0: `least` at its ends, and up to `most` further from
## those, by `grows` for all of the way.
func is_below(from: Vector3, to: Vector3, steps: int, least: float, grows: float, most: float) -> bool:
	var end := side - 1
	for step in range(1, steps):
		var share := step / float(steps)
		var spot := from.lerp(to, share)
		var above := spot.y - minf(most, least + minf(share, 1 - share) * grows)
		if above < 0: return false
		var gx := clampf((spot.x + half) / Land.CELL, 0, end)
		var gz := clampf((spot.z + half) / Land.CELL, 0, end)
		var column := mini(end - 1, int(gx))
		var row := mini(end - 1, int(gz))
		var fx := gx - column
		var fz := gz - row
		var i := row * side + column
		var right := values[i + 1]
		var below := values[i + side]
		var other := values[i] if fx + fz <= 1 else values[i + side + 1]
		if is_nan(right + below + other): other = at(spot.x, spot.z)
		elif fx + fz <= 1: other += fx * (right - other) + fz * (below - other)
		else: other += (1 - fx) * (below - other) + (1 - fz) * (right - other)
		if above < other: return false
	return true
