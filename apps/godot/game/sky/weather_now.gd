class_name WeatherNow
extends RefCounted
# The weather around the player, on its way from one kind to the next (weather.ts)

# What a kind of weather does, each from 0 to 1: how much of the sky is covered, how much of the light the clouds take, how little
# far away things can be seen, and how much rain, snow and wind there is
enum { OVERCAST, GLOOM, HAZE, RAIN, SNOW, WIND }
const CONDITIONS := {
	"clear": [0.0, 0.0, 0.0, 0.0, 0.0, 0.15],
	"cloudy": [0.62, 0.3, 0.05, 0.0, 0.0, 0.3],
	"rain": [0.95, 0.6, 0.35, 0.6, 0.0, 0.4],
	"storm": [1.0, 0.95, 0.42, 1.0, 0.0, 1.0],
	"fog": [0.85, 0.15, 1.0, 0.0, 0.0, 0.05],
	"snow": [0.85, 0.0, 0.4, 0.0, 1.0, 0.2],
	"blizzard": [1.0, 0.3, 0.78, 0.0, 1.0, 1.0],
}
# How quickly the sky changes, as a share of the rest of the way per second
const EASE := 0.45
# How long it takes until everything is white or wet, and until that's gone again, in seconds
const SNOW_COMES := 45.0
const SNOW_GOES := 70.0
# It has to blow harder than this while it snows, from 0 to 1, for the ways to be snowed under
const BLOWN := 0.5
const WET_COMES := 12.0
const WET_GOES := 45.0
const PUDDLES_COME := 40.0
const PUDDLES_GO := 130.0
# Water only stays on the ground when it rains more than this, from 0 to 1
const POURS := 0.3
# How long either takes when a new season begins
const TURNING := 4.0
# After so many seconds, nothing is left to see of how the ground was before
const SETTLED_AFTER := 130
# How lightning flickers: when it lights up, in ms, how bright, and how quickly that fades, in ms. More than three flashes within a
# second would be dangerous for some people's eyes.
const FLICKERS := [[0.0, 0.7, 60.0], [150.0, 0.85, 90.0], [150.0, 0.15, 420.0]]
# It only glows once, slower and not as bright, for those who want less motion
const CALM_FLICKERS := [[0.0, 0.3, 500.0]]
const RISES := 18.0
const CALM_RISES := 220.0
# How much of it is left of lightning that's as far away as it gets
const FAR_FLASH := 0.3
# From this much rain and wind on, from 0 to 1, there's lightning
const STORM := 0.7

var overcast := 0.0
var gloom := 0.0
var haze := 0.0
var rain := 0.0
var snow := 0.0
var wind := 0.15
# How much snow lies around, how much of the ways a blizzard has covered as well, how wet everything is, and how full the puddles are, from
# 0 to 1
var snow_cover := 0.0
var snow_blown := 0.0
var wetness := 0.0
var puddles := 0.0
# How bright lightning itself is, and how much it lights up everything, from 0 to 1
var bolt := 0.0
var flash := 0.0
# For those who asked for it in the settings, whatever camp they come to
static var less_motion := false
var started := false
var was_hidden := false

# Whether there's lightning and thunder
func is_stormy() -> bool: return minf(rain, wind) > STORM

# `weather` is what it's like at the camp, `ago` how many ms ago the last lightning there was, or less than 0 for none, and `far`
# how far away. While it's `hidden` the sky is clear, but what lies on the ground stays, and afterwards it's at once what it is for
# everyone else. There's always as much snow as `lies`, and it comes and goes quickly while the season is `turning`.
func update(weather: String, seconds: float, ago := -1.0, far := 0.0, hidden := false, lies := 0.0, turning := false) -> void:
	var target: Array = CONDITIONS["clear" if hidden else weather]
	var falling: Array = CONDITIONS[weather]
	# Whoever joins sees it as it is
	var ease_by := 1.0 - exp(-EASE * seconds) if started and (hidden or not was_hidden) else 1.0
	was_hidden = hidden
	overcast = lerpf(overcast, target[OVERCAST], ease_by)
	gloom = lerpf(gloom, target[GLOOM], ease_by)
	haze = lerpf(haze, target[HAZE], ease_by)
	rain = lerpf(rain, target[RAIN], ease_by)
	snow = lerpf(snow, target[SNOW], ease_by)
	wind = lerpf(wind, target[WIND], ease_by)
	var step := func(now: float, falls: float, least: float, comes: float, goes: float) -> float:
		var goal := minf(1.0, maxf(falls * 1.5, least))
		return move_toward(now, goal, seconds / (TURNING if turning else (comes if goal > now else goes)) if started else 1.0)
	snow_cover = step.call(snow_cover, falling[SNOW], lies * (1.0 - falling[RAIN] * 0.5), SNOW_COMES, SNOW_GOES)
	snow_blown = step.call(snow_blown, falling[SNOW] if falling[WIND] > BLOWN else 0.0, 0.0, SNOW_COMES, SNOW_GOES)
	wetness = step.call(wetness, maxf(falling[RAIN], falling[SNOW] * 0.3), 0.0, WET_COMES, WET_GOES)
	puddles = step.call(puddles, maxf(0.0, falling[RAIN] - POURS) / (1.0 - POURS), 0.0, PUDDLES_COME, PUDDLES_GO)
	started = true
	bolt = glow_of(ago) if is_stormy() and ago >= 0.0 else 0.0
	flash = bolt * lerpf(1.0, FAR_FLASH, far)

# How bright lightning is after so many ms, from 0 to 1
func glow_of(ago: float) -> float:
	var rises := CALM_RISES if less_motion else RISES
	var sum := 0.0
	for flicker: Array in CALM_FLICKERS if less_motion else FLICKERS:
		var since: float = ago - flicker[0]
		if since >= 0.0: sum += flicker[1] * minf(1.0, since / rises) * exp(-maxf(0.0, since - rises) / flicker[2])
	return sum
