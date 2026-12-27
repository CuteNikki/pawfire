class_name CreatureShapes
extends Resource
# What each kind of animal looks like, made by tools/bakery/creatures.gd. Corners have their linear color in CUSTOM0, and whether
# it's tinted for each animal in its w. UV is what a wing turns around: how far to the side, and how high up. It's 0 for all else.

@export var meshes: Dictionary[String, ArrayMesh]
