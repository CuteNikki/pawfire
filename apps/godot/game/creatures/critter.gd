class_name Critter
extends RefCounted
# One animal: where it is, where it's going and how it holds its wings. `Flock` moves and draws those of a kind.

var at := Vector3.ZERO
# Seconds that passed since it last did anything
var owed := 0.0
# Whether it was just put somewhere
var is_put := true
# The middle of everywhere it goes, and how far it gets from there, in metres along the ground
var middle := Vector2.ZERO
var reach := 0.0
# In m/s, for those that fly
var speed := Vector3.ZERO
var target := Vector3.ZERO
# Where it began to fly there, for those that fly in one go
var from := Vector3.ZERO
# Where it goes when, and where it lives
var trip: Trip
var home := Vector3.ZERO
var heading := 0.0
var pitch := 0.0
var is_resting := false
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
# Who is close to it, and whether that made it leave its way, which leads around everything
var around: Array[Visitor] = []
var strays := false
# Another way it takes from now on, once nobody sees it, and whether nobody saw it yet
var next_trip: Trip
var is_new := true
# How much higher than usual it flies, for those that fly in one go, and for which stop of its trip that is
var climb := 1.0
var climbs_for := -1
# What it lives on, for those that crawl
var lives_on: Prop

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
