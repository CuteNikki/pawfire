class_name Notice
extends RefCounted
## What around someone has their attention, and what they make of that.

## Where it is, in the world.
var at := Vector3.ZERO
## A mood of `Expressions`.
var feeling := &"curious"
## Whom or what it's about, as a text, to react to it in the same way on every screen.
var about := "0"
## How happy they are for someone else, from 0 to 1, and for how long it has gone on, in seconds.
var joy := 0.0
var time := 0.0
## What they do about it, one of those in `Reactions`, or nothing but look, and for how long, in seconds.
var manner := &""
var lasts := 0.0
