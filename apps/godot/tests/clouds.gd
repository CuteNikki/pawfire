extends "res://tests/checks.gd"
# What clouds and fog take from the sky and the ground: auroras shine less through them and not at all through fog, and the shadows of the
# sun fade and come back without a jump

const FRAME := 1.0 / 60
# How long a change of the weather is watched, in seconds: long enough for the sky to be as it stays
const TURNS := 20.0
const NIGHT := 1.0
const NOON := 12.0
# More than this between two frames would be seen as a jump, as a share of the shadow
const JUMP := 0.02
# Those with a closed sky
const CLOSED: Array[String] = ["rain", "storm", "snow", "blizzard"]
# What's left of an aurora behind that: something, but clearly less than on a clear night
const FAINT := Vector2(0.02, 0.2)

var _heaven := Heaven.new()
var _camera := Camera3D.new()
var _hour := NOON

func run() -> void:
	root.add_child(_camera)
	root.add_child(_heaven)
	_heaven.settle(Land.new(&"small", 1))
	_heaven.sun.set_kind("fine", "usual")
	_shadows()
	_auroras()
	_heaven.free()
	_camera.free()

func _shadows() -> void:
	_turn("clear")
	is_near(_heaven.sun.shadow_opacity, 1.0, "shadows in clear weather")
	for weather in CLOSED:
		is_true(_turn(weather) < JUMP, "shadows fade without a jump in " + weather)
		is_true(_heaven.sun.shadow_opacity > 0.0 and _heaven.sun.shadow_opacity < 0.5, "shadows in %s are faint, but not gone: %s" % [weather, _heaven.sun.shadow_opacity])
		is_true(_turn("clear") < JUMP, "shadows come back without a jump after " + weather)
		is_near(_heaven.sun.shadow_opacity, 1.0, "shadows after " + weather, 0.02)
	_turn("cloudy")
	is_true(_heaven.sun.shadow_opacity > 0.5 and _heaven.sun.shadow_opacity < 0.9, "shadows between clouds: %s" % _heaven.sun.shadow_opacity)

func _auroras() -> void:
	_hour = NIGHT
	# Whoever picked them has them in any weather
	_heaven.aurora = "always"
	for weather: String in ["clear", "fog"] + CLOSED:
		_turn(weather)
		is_true(_heaven.curtains.strength > 0.95, "one that was picked in %s: %s" % [weather, _heaven.curtains.strength])
	_heaven.aurora = "clear"
	_turn("clear")
	is_true(_heaven.curtains.strength > 0.95, "an aurora on a clear night")
	_turn("fog")
	is_true(_heaven.curtains.strength < 0.001, "none in fog: %s" % _heaven.curtains.strength)
	for weather in CLOSED:
		_turn(weather)
		is_true(_heaven.curtains.strength < FAINT.y, "it's faint in %s: %s" % [weather, _heaven.curtains.strength])
	_turn("snow")
	is_true(_heaven.curtains.strength > FAINT.x, "there's a little of it in snow: %s" % _heaven.curtains.strength)
	_heaven.aurora = "none"
	_turn("clear")
	is_true(_heaven.curtains.strength < 0.001, "none on other nights")

# Has the weather change, and says how much the shadows did between two frames at most
func _turn(weather: String) -> float:
	_heaven.weather = weather
	var most := 0.0
	for i in roundi(TURNS / FRAME):
		var before := _heaven.sun.shadow_opacity
		_heaven.hour = _hour
		SharedTime.exact += FRAME
		_heaven.update(FRAME, Vector3(0, 1, 0), _camera)
		most = maxf(most, absf(_heaven.sun.shadow_opacity - before))
	return most
