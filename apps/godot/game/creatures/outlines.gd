class_name Outlines
extends Resource
# How far everything that stands on an island reaches from its middle, at every height and to all sides, for animals to get around
# it: see tools/bakery/outlines.gd. All of it is for one that isn't scaled.

# In how many heights, and to how many sides
const LEVELS := 24
const WAYS := 16

# By what it is: how high above its foot it begins and ends, and how far it reaches at most
@export var sizes: Dictionary[StringName, Vector3] = {}
# How far each level reaches to each side, one level after the other, from the lowest one on. Below 0 where there's nothing.
@export var reaches: Dictionary[StringName, PackedFloat32Array] = {}
