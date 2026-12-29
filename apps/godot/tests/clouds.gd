extends "res://tests/checks.gd"
# What clouds and fog take from the sky: auroras shine less through them and not at all through fog

const FRAME := 1.0 / 60
# How long a change of the weather is watched, in seconds: long enough for the sky to be as it stays
const TURNS := 20.0
const NIGHT := 1.0
# Those with a closed sky
const CLOSED: Array[String] = ["rain", "storm", "snow", "blizzard"]
# What's left of an aurora behind that: something, but clearly less than on a clear night
const FAINT := Vector2(0.02, 0.2)

var _heaven := Heaven.new()
var _camera := Camera3D.new()

func run() -> void:
	root.add_child(_camera)
	root.add_child(_heaven)
	_heaven.settle(Land.new(&"small", 1))
	_auroras()
	_heaven.free()
	_camera.free()

func _auroras() -> void:
	for kind: String in ["clear", "always"]:
		_heaven.aurora = kind
		_turn("clear")
		is_true(_heaven.curtains.strength > 0.95, "an aurora on a clear night (%s)" % kind)
		_turn("fog")
		is_true(_heaven.curtains.strength < 0.001, "none in fog (%s): %s" % [kind, _heaven.curtains.strength])
	for weather in CLOSED:
		_turn(weather)
		is_true(_heaven.curtains.strength < FAINT.y, "it's faint in %s: %s" % [weather, _heaven.curtains.strength])
	_turn("snow")
	is_true(_heaven.curtains.strength > FAINT.x, "there's a little of it in snow: %s" % _heaven.curtains.strength)
	_heaven.aurora = "none"
	_turn("clear")
	is_true(_heaven.curtains.strength < 0.001, "none on other nights")

func _turn(weather: String) -> void:
	_heaven.weather = weather
	for i in roundi(TURNS / FRAME):
		_heaven.hour = NIGHT
		SharedTime.exact += FRAME
		_heaven.update(FRAME, Vector3(0, 1, 0), _camera)
