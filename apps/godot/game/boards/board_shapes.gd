class_name BoardShapes
extends Resource
# What boards and pieces look like, along with the lines around them, made by tools/bakery/boards.gd. The pieces of both sides are
# the same ones: each copy has the color of its side. Names are "<game> <what> <how>": what is &"board", one of the letters of
# the rules, or &"cross" and &"ring", and how is &"fine" for those who play, or &"coarse" from further away. &"connectFour shadow" is
# what the shadow of the rack is made of.

const FILE := "res://made/boards/boards.res"

@export var meshes: Dictionary[String, ArrayMesh]

static func open() -> BoardShapes: return load(FILE)

func shape(game: String, what: String, is_fine: bool) -> ArrayMesh: return meshes["%s %s %s" % [game, what, "fine" if is_fine else "coarse"]]
