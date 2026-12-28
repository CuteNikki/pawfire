class_name Intent
extends RefCounted
## What a player wants to do in a frame.

## Direction on the ground, at most 1 long.
var x: float
var z: float
var run: bool
var jump: bool
## Whether they wear a floatie, which carries them where it's deep.
var floats: bool
## Whether they can still swim where it's deep without one.
var swims: bool
## How hard they jump, as a part of the usual speed: water holds back whoever stands in it.
var leaps := 1.0
## Whether the campfire they're at doesn't burn, and is nothing but wood.
var is_cold: bool
