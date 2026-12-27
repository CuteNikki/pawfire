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
## Whether the campfire they're at doesn't burn, and is nothing but wood.
var is_cold: bool
