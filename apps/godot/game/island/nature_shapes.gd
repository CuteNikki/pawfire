class_name NatureShapes
extends Resource
# What everything that grows or lies around looks like, the same on every island: see tools/bakery/nature.gd.
# Corners have their linear color in CUSTOM0, and the `cap` that snow lies on in its alpha. Trees that lose their leaves
# have the spot those go back to in CUSTOM1.

@export var meshes: Dictionary[String, ArrayMesh] = {}
