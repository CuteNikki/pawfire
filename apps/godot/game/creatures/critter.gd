class_name Critter
extends RefCounted
# One animal: where it is, where it's going and how it holds its wings. `Flock` moves and draws those of a kind.

var at := Vector3.ZERO
# In m/s, for those that fly
var speed := Vector3.ZERO
var target := Vector3.ZERO
# Where it began to go there
var from := Vector3.ZERO
# What it always comes back to
var home := Vector3.ZERO
var heading := 0.0
var pitch := 0.0
# Seconds until it thinks of something else to do, and since it began with this
var left := 0.0
var since := 0.0
var is_resting := true
# Whether it's going to sit down where it's going
var lands := false
var size := 1.0
# How dark it has to be for it to go to sleep, and how much of it is still there, from 0 to 1
var bedtime := 1.0
var awake := 1.0
var tint := Color.WHITE
# How far up its wings are, how far they swing and how fast, and when they began: see creature.gdshader
var wings := Vector3.ZERO
var phase := 0.0
# Which of its kind it is, and which of those that are drawn, or -1
var number := 0
var slot := -1
# Who is close to it, and which roofs it might get to on its way
var around: Array[Visitor] = []
var roofs: Array[Prop] = []
# What it lives on, and how high that is on its way, for those that crawl
var lives_on: Prop
var heights := PackedFloat32Array()

# How quickly it turns to where it's going, in radians per second, and the least it has to move for that, in m/s
const TURNS := 9.0
const DRIFTS := 0.08

# Steers towards the target at `pace` metres a second, and returns how far away that still is
func fly(seconds: float, pace: float, agility: float) -> float:
	var way := target - at
	var distance := way.length()
	speed = speed.lerp(way * (minf(pace, distance * 3) / maxf(distance, 0.0001)), 1 - exp(-agility * seconds))
	at += speed * seconds
	if speed.x * speed.x + speed.z * speed.z > DRIFTS * DRIFTS: turn_to(atan2(speed.x, speed.z), seconds * TURNS)
	return distance

func turn_to(way: float, most: float) -> void: heading = rotate_toward(heading, way, most)
