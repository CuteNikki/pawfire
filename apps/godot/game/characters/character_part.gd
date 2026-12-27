class_name CharacterPart
extends Resource
## The numbers of one part of a character, to be joined with others: see `CharacterShapes`. Not a mesh, as getting these back
## from the graphics card takes long in a browser.

@export var positions: PackedVector3Array
@export var normals: PackedVector3Array
## What only its paint knows: see `character.gdshader`.
@export var own: PackedByteArray
## Four joints for each corner, and how much each of them has to say.
@export var joints: PackedInt32Array
@export var weights: PackedFloat32Array
@export var index: PackedInt32Array
## The same with only what can still be seen under something worn over it, by its name, and which corners that needs: from where to
## where, as pairs. The index counts only those.
@export var under: Dictionary[String, PackedInt32Array]
@export var under_corners: Dictionary[String, PackedInt32Array]
