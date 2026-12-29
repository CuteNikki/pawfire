class_name Daylight
extends RefCounted
# The light at any time of day, which follows the clock and the weather (daylight.ts). All colors in here are linear.

# The sky straight up, further down and at the horizon, which is also what the distance fades to. The sun, or the moon at night.
# What comes from the sky and off the ground, and gets everywhere. What's left of colors that no light falls on in the game,
# such as clouds and the sea.
enum { TOP, MIDDLE, HORIZON, SUN, ABOVE, BELOW, TINT }
# How bright the sun or the moon is. It has to be 0 where one takes over from the other. How bright the air is. From 0 by day to 1
# at night.
enum { SUNLIGHT, AIR, DARK }

const DAY := ["#79b8d9", "#c4e0dc", "#fde3bf", "#ffe6bf", "#cfe6f5", "#c9b48a", "#ffffff", 2.5, 1.65, 0.0]
const NIGHT := ["#080d28", "#121d47", "#283965", "#a9c4ff", "#6f8be0", "#343a62", "#34436f", 0.62, 0.62, 1.0]
# When the sun rises and sets, and the moon, how high they get, and which way they are halfway, in radians
const SUN_RISES := 5.2
const SUN_SETS := 20.6
const SUN_HIGHEST := 0.88
const SUN_MIDDLE := 0.8
const MOON_HIGHEST := 0.8
const MOON_MIDDLE := 0.5

# What the light looks like by the hour: its colors in the order above, and then its amounts
const MOODS := {
	4.0: NIGHT,
	SUN_RISES: ["#43589a", "#a78fb8", "#f3ab92", "#ffb38a", "#a4a8dc", "#83707c", "#a896b8", 0.0, 1.25, 0.55],
	6.6: ["#6fa6d2", "#ecd2c0", "#ffc798", "#ffc28c", "#ccd4f0", "#c2a688", "#f6dccb", 1.9, 1.45, 0.0],
	8.5: DAY,
	16.5: DAY,
	18.8: ["#6c9fcb", "#f2cfaa", "#ffb978", "#ffb670", "#d3d0ea", "#c69f78", "#ffe0c2", 2.2, 1.45, 0.0],
	20.0: ["#4c5f9e", "#cb8598", "#ff9c70", "#ff9458", "#aba3d6", "#927070", "#d3a4aa", 1.1, 1.3, 0.3],
	SUN_SETS: ["#34437f", "#8d6b9b", "#d98080", "#ff9458", "#9596d6", "#6f6076", "#9a86aa", 0.0, 1.2, 0.6],
	21.8: NIGHT,
}
const COLORS := 7
const AMOUNTS := 3

# How far along the horizon the sun and the moon go while they're up, in radians
const SWEEP := 2.7
# They sink this deep below the horizon, in radians, soon after they've set
const BELOW_IT := 0.35
const SINKS := 12.0
# Light never comes in lower than this, in radians, as shadows would never end
const LOWEST := 0.24
# What lightning turns the light into, and how much of it
const FLASH_COLOR := "#dfe6ff"
const FLASH_SHARE := 0.75
# How quickly it changes to another time that someone has set, as a share of the rest of the way per second
const EASE := 2.2
const HOURS := 24.0

# How bright each of the colors gets under clouds, which take the color out of all but the sun's
const COVERED := { TOP: 1.05, MIDDLE: 0.95, HORIZON: 0.9, ABOVE: 0.95, BELOW: 0.8, TINT: 0.9 }

class Light:
	var colors := PackedColorArray()
	var amounts := PackedFloat64Array()

	func _init() -> void:
		colors.resize(COLORS)
		amounts.resize(AMOUNTS)

static var flash_color := Color(FLASH_COLOR).srgb_to_linear()
static var hours := PackedFloat64Array()
static var moods: Array[Light] = []

var light := light_at(12)
# The way to the sun and the moon, and to where the light comes from
var sun := Vector3.UP
var moon := Vector3.UP
var source := Vector3.UP
# What's left of the colors that no light falls on, and what still water shows of the sky
var tint := Color.WHITE
var mirror := Color.WHITE
var started := false
# How far the light still is from what it should be, for all colors and amounts together
var behind := 0.0

static func after(hour: float, start: float) -> float: return fposmod(hour - start, HOURS)

static func make_moods() -> void:
	for hour: float in MOODS:
		var mood := Light.new()
		for i in COLORS: mood.colors[i] = Color(MOODS[hour][i] as String).srgb_to_linear()
		for i in AMOUNTS: mood.amounts[i] = MOODS[hour][COLORS + i]
		hours.append(hour)
		moods.append(mood)

# All of the light at a time of day
static func light_at(hour: float) -> Light:
	if moods.is_empty(): make_moods()
	var next := hours.bsearch(hour, false) % hours.size()
	var last := (next + hours.size() - 1) % hours.size()
	var part := smoothstep(0.0, 1.0, after(hour, hours[last]) / after(hours[next], hours[last]))
	var from := moods[last]
	var to := moods[next]
	var now := Light.new()
	for i in COLORS: now.colors[i] = from.colors[i].lerp(to.colors[i], part)
	for i in AMOUNTS: now.amounts[i] = lerpf(from.amounts[i], to.amounts[i], part)
	return now

# How dark it is at a time of day, from 0 to 1
static func dark_at(hour: float) -> float: return light_at(hour).amounts[DARK]

# Clouds take the color out of the sky, and light away: `overcast` is how much of it they cover, `gloom` how dark they are
static func cover(now: Light, overcast: float, gloom: float) -> void:
	if overcast < 0.001: return
	var shade := 1.0 - gloom * 0.6
	for i: int in COVERED:
		var color := now.colors[i]
		var level: float = (color.r * 0.25 + color.g * 0.55 + color.b * 0.2) * COVERED[i] * shade
		now.colors[i] = color.lerp(Color(level * 0.92, level, level * 1.12), overcast * 0.85)
	now.amounts[SUNLIGHT] *= 1.0 - overcast * (0.55 + gloom * 0.3)

# The way to the sun or the moon
static func way_to(is_sun: bool, hour: float, lowest := -INF) -> Vector3:
	var rises := SUN_RISES if is_sun else SUN_SETS
	var up := after(SUN_SETS if is_sun else SUN_RISES, rises)
	# From 0 as it rises to 1 as it sets, and a little below or beyond for the rest
	var part := after(hour, rises) / up
	var down := (HOURS - up) / up
	if part > 1.0 + down / 2.0: part -= 1.0 + down
	var height := -BELOW_IT * minf(1.0, maxf(-part, part - 1.0) * SINKS) if part < 0.0 or part > 1.0 else 0.0
	if height == 0.0: height = sin(part * PI) * (SUN_HIGHEST if is_sun else MOON_HIGHEST)
	var altitude := maxf(lowest, height)
	var around := (SUN_MIDDLE if is_sun else MOON_MIDDLE) + (clampf(part, 0.0, 1.0) - 0.5) * SWEEP
	return Vector3(sin(around) * cos(altitude), sin(altitude), cos(around) * cos(altitude))

static func turned(way: Vector3, to: Vector3, ease_by: float) -> Vector3:
	var on_way := way.lerp(to, ease_by)
	# Halfway between two opposite ways there's none
	return to if on_way.length_squared() < 0.01 else on_way.normalized()

# `overcast` is how much of the sky is covered, `gloom` how dark that makes it, and `flash` how much lightning lights it up
func update(hour: float, seconds: float, overcast := 0.0, gloom := 0.0, flash := 0.0) -> void:
	var ease_by := 1.0 - exp(-EASE * seconds) if started else 1.0
	started = true
	var now := light_at(hour)
	cover(now, overcast, gloom)
	behind = 0.0
	for i in COLORS:
		var goal := now.colors[i]
		var color := light.colors[i].lerp(goal, ease_by)
		behind += absf(goal.r - color.r) + absf(goal.g - color.g) + absf(goal.b - color.b)
		light.colors[i] = color
	for i in AMOUNTS:
		light.amounts[i] = lerpf(light.amounts[i], now.amounts[i], ease_by)
		behind += absf(now.amounts[i] - light.amounts[i])
	sun = turned(sun, way_to(true, hour), ease_by)
	moon = turned(moon, way_to(false, hour), ease_by)
	var is_day := after(hour, SUN_RISES) < after(SUN_SETS, SUN_RISES)
	source = turned(source, way_to(is_day, hour, LOWEST), ease_by)
	tint = light.colors[TINT].lerp(flash_color, flash * FLASH_SHARE)
	mirror = light.colors[MIDDLE].lerp(light.colors[HORIZON], 0.4).lerp(flash_color, flash * FLASH_SHARE)
