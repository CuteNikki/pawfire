class_name BenchmarkScene
extends RefCounted
# Something that the benchmark plays and measures

var name := ""
# What's different from noon on a clear day in summer
var sky := {}
# How long it takes until things are as they stay, and how long it's looked at then, in seconds
var settles := 1.5
var lasts := 4.0
# Whether it begins with another island, where it's fine to wait
var loads := false
# Gets there, given the BenchmarkActor. All of that counts as arriving.
var begin := Callable()
# With every frame, given the actor, the seconds since it began, and those since the last frame
var go := Callable()
var end := Callable()

func _init(its_name: String, more: Dictionary) -> void:
	name = its_name
	for part: String in more: set(part, more[part])
