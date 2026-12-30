extends "res://tests/checks.gd"
# From how far away characters have simpler shapes: by how much of them a pixel hides, on every screen and with every quality

var animal := Animal.new(Looks.random_look(func() -> float: return 0.3))

func run() -> void:
	root.add_child(animal)
	var usual := Figure.pixel
	var fine := Figure.fineness
	is_equal(_levels([2, 5, 8, 20]), [0, 1, 2, 3], "simpler with every step on a usual screen")
	# A picture that's only enlarged to the size of the screen has bigger pixels
	Figure.fineness = 0.5
	is_equal(_levels([1.9, 2.1, 3.8, 9.1]), [0, 1, 2, 3], "twice as close with half the pixels")
	# Those of dense screens are smaller than anyone can see
	Figure.fineness = 3.0
	is_equal(_levels([2, 5, 8, 20]), [0, 1, 2, 3], "no finer than usual on a dense screen")
	Figure.fineness = 1.0
	Figure.pixel = usual * 1080 / 844
	is_equal(_levels([3, 3.3, 6, 14.5]), [0, 1, 2, 3], "closer on a low screen")
	Figure.fineness = 1.5
	is_equal(_levels([3, 3.3, 6, 14.5]), [0, 1, 2, 3], "also on a phone's, which is low and dense")
	Figure.fineness = 1.0
	Figure.pixel = usual / 2
	is_equal(_levels([2, 5, 8, 20]), [0, 1, 2, 3], "no finer than usual on a high one")
	Figure.pixel = usual
	is_equal(_levels([2, 2.5, 4.6, 11], true), [0, 1, 2, 3], "closer in a crowd")
	# Nobody goes back and forth right where it changes
	animal.set_distance(7.6, false)
	animal.set_distance(7.4, false)
	is_equal(animal.figure.level, 2, "it stays for a little closer")
	animal.set_distance(6.7, false)
	is_equal(animal.figure.level, 1, "but not for much")
	# Lines are as wide on every quality, so only the distance counts for them
	Figure.fineness = 0.5
	animal.set_distance(33.0, false)
	is_true(animal.figure.paint.next_pass != null, "it has lines until they're too thin")
	animal.set_distance(35.0, false)
	is_true(animal.figure.paint.next_pass == null, "and none further away")
	animal.set_distance(33.0, false)
	is_true(animal.figure.paint.next_pass == null, "also a little closer")
	Figure.fineness = fine
	animal.free()

func _levels(distances: Array, crowded := false) -> Array:
	return distances.map(func(distance: float) -> int:
		animal.figure.level = 0
		animal.set_distance(distance, crowded)
		return animal.figure.level)

