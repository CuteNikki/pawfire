class_name CloudShapes
extends Resource
# The clouds there are, made by tools/bakery/sky.gd: a few shapes, and where each of them floats

@export var shapes: Array[ArrayMesh] = []
# A list of `Transform3D` for each shape
@export var places: Array[Array] = []
