class_name Drowsy
extends RefCounted
# Finds out when nothing at all has been done with the player for so long that they doze off, and wakes them as soon as anything is.
# By the clock instead of by frames, as a browser stops those in the background.

# How long that takes, in seconds, and by a warm fire or late in the evening
const AFTER := 90.0
const SOONER := 60.0
const COZY: Array[StringName] = [&"warm", &"warmLate", &"late", &"spring"]
# Where nobody could sleep without a roof
const TOO_WET: Array[StringName] = [&"rain", &"storm", &"blizzard"]
# Sticks that nobody touches still move a little
const PUSHED := 0.25

var dozes := false
# In seconds, which tests replace
var clock := func() -> float: return Time.get_ticks_msec() / 1000.0
var _since := 0.0
var _struck := -1

func _init() -> void: stir()

# For everything that a window hears
func hear(event: InputEvent) -> void:
	if event is InputEventJoypadMotion and absf(event.axis_value) < PUSHED: return
	stir()

# Someone does something with them, or something happens to them
func stir() -> void:
	_since = clock.call()
	dozes = false

# `can` is whether they have nothing else to do, `place` one of `Fidgets.PLACES`, and `lightning` that of `CampNow`
func update(can: bool, place: StringName, lightning: Dictionary) -> void:
	var is_close: bool = lightning and lightning.shape != _struck and lightning.far < Weather.STRIKES.close
	if lightning: _struck = lightning.shape
	if not can or place in TOO_WET or is_close: stir()
	elif not dozes: dozes = clock.call() - _since > (SOONER if place in COZY else AFTER)
