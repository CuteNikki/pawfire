class_name Doing
extends RefCounted
## Something a character does with its paws: fishing, eating off a stick, making a snowball. What it is changes the pose, the
## face, and where the paws are.

## Where its paws are, seen from its chest, for those that have to be somewhere.
var has_left := false
var has_right := false
var left := Vector3.ZERO
var right := Vector3.ZERO
## Whether it turns all of itself to whom it looks at, as when it hands something over.
var hands := false
## Whether it eats, and hardly looks at anything else.
var eats := false
## Whether that's just right.
var is_delicious := false


## What it waits with, as `Waiting` names it, while it has time for something else meanwhile. Or nothing.
func waits() -> StringName: return &""


## Changes the pose. `free` is whether it stands there and does nothing else.
func play(_pose: Joints, _free: bool) -> void: pass


## Its eyes and its mouth, or nothing if it doesn't make a face of its own.
func face() -> Array[StringName]: return []
