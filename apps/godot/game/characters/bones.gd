class_name Bones
extends RefCounted
## The bones of a character, in the order of its skeleton. After the last one here come those of its ears, of which each kind has its own.

const HIPS := 0
const HEAD := 1
const LEFT_ARM := 2
const RIGHT_ARM := 3
const LEFT_LEG := 4
const RIGHT_LEG := 5
const CHEST := 6
## The first of as many as `Tail.PARTS`.
const TAIL := 7
const BELL := 11
## Two for the left arm, above its elbow and at its wrist, and then two for the right one.
const STRETCH := 12
## The left one and then the right one.
const LOWER_ARM := 16
const LEFT_FOOT := 18
const RIGHT_FOOT := 19
const EARS := 20
