class_name SeasonLook
extends RefCounted
# The colors of nature in each season: seasons.ts of Pawfire. The season itself is the global `season` of all shaders,
# which `game/sky` turns with `turn`.

const NATURES: Array[StringName] = [&"spring", &"summer", &"fall", &"winter"]
# Everything that there can be something for at a camp, nature and holidays
const SEASONS: Array[StringName] = [&"spring", &"summer", &"fall", &"winter", &"valentines", &"easter", &"pride", &"halloween", &"christmas", &"newyear"]
# How long it takes to get from one season to another, in seconds
const TURNS := 4.0
# The leaves of trees in fall, those of birches, and blossom in spring
const FALL_LEAVES: Array[String] = ["#ea8a35", "#d9572f", "#efb83a"]
const GOLDEN: Array[String] = ["#f7c63f", "#ffd95e", "#f3b235"]
const BLOSSOM := "#ffb9cf"
# How bright each part of a linear color is
const BRIGHTNESS := Vector3(0.2126, 0.7152, 0.0722)
# Colors a season has at most for one kind of plant
const MOST := 4

# What greens become in each season: every plant gets one of the colors, or stays as it is with "". `share` is how much of its own
# color it loses, and `light` how much brighter it gets than its own green.
const GRASS := {
	spring = { colors = ["#86d158"], share = 0.65, light = 1.06 },
	fall = { colors = ["#c4b04e"], share = 0.62 },
	winter = { colors = ["#b3ab72"], share = 0.6 },
}
const BUSH := {
	spring = { colors = ["#8ed565", ""], share = 0.5, light = 1.1 },
	fall = { colors = ["#d8703a", "", "#d9a53c", "#9a9a4a"], share = 0.88 },
	winter = { colors = ["#7f9a72"], share = 0.5 },
}
const FERN := {
	spring = { colors = ["#93d95f"], share = 0.6, light = 1.1 },
	fall = { colors = ["#cf8a3e", "#c4a548"], share = 0.85 },
}
const REEDS := {
	fall = { colors = ["#d8b463"], share = 0.85 },
	winter = { colors = ["#cbb684"], share = 0.9 },
}
# Half of them are in blossom in spring
const OAK := {
	spring = { colors = [BLOSSOM, "#a5dc6e"], share = 0.92, light = 1.4 },
	fall = { colors = FALL_LEAVES, share = 0.95, light = 1.05 },
}
const BIRCH := {
	spring = { colors = ["#b8e678"], share = 0.7, light = 1.12 },
	fall = { colors = ["#f7c63f", "#ffd95e", "#f3b235"], share = 0.96, light = 1.12 },
}
# One of a kind, and all of it in blossom in spring
const OLD_TREE := {
	spring = { colors = [BLOSSOM], share = 0.94, light = 1.42 },
	fall = { colors = ["#f0933b"], share = 0.95, light = 1.08 },
}

# How much of each season it is around the player: spring, summer, fall and winter, together always 1
static var now := Vector4(0, 1, 0, 0)

# Goes a step towards a season, or all the way for `seconds` = INF. Whether there's more of the way to go.
static func turn(nature: StringName, seconds: float) -> bool:
	var is_turning := false
	for i in NATURES.size():
		var goal := float(NATURES[i] == nature)
		if now[i] != goal: is_turning = true
		now[i] = move_toward(now[i], goal, seconds / TURNS)
	RenderingServer.global_shader_parameter_set("season", now)
	return is_turning

# How much of a season it is, from 0 to 1
static func share_of(nature: StringName) -> float: return now[NATURES.find(nature)]

# A number from 0 to 1 for whatever stands at a spot, which its colors are picked by. The shaders have the same.
static func lot_of(x: float, z: float) -> float: return fposmod(x * 7.13 + z * 3.71, 1.0)
# One of a few for a spot, the way the shaders pick them
static func drawn(items: Array, x: float, z: float) -> Variant: return items[mini(items.size() - 1, floori(lot_of(x, z) * items.size()))]

# What becomes of a green in the season it is right now, for a plant that stands at a spot, linear: `in_season` of the shaders, for
# what comes off one
static func in_season(green: Color, tints: Dictionary, x: float, z: float) -> Color:
	var turns := smoothstep(0.01, 0.06, green.g - green.r)
	var bright := green.r * BRIGHTNESS.x + green.g * BRIGHTNESS.y + green.b * BRIGHTNESS.z
	for nature in NATURES:
		var one: Dictionary = tints.get(nature, {})
		var color: String = drawn(one.colors, x, z) if one else ""
		if not color: continue
		var hue := hue_of(color, one.get("light", 1.0), one.share)
		green = green.lerp(Color(hue.x * bright, hue.y * bright, hue.z * bright), turns * share_of(nature) * hue.w)
	return green

static func linear(color: String) -> Color: return Color(color).srgb_to_linear()

# Tells a shader what becomes of green
static func tint(material: ShaderMaterial, tints: Dictionary) -> void:
	var all := PackedVector4Array()
	var counts := Vector4.ONE
	for i in NATURES.size():
		var one: Dictionary = tints.get(NATURES[i], {})
		var colors: Array = one.get("colors", [])
		counts[i] = maxi(1, colors.size())
		for k in MOST: all.append(hue_of(colors[k], one.get("light", 1.0), one.share) if k < colors.size() and colors[k] else Vector4.ZERO)
	material.set_shader_parameter("tints", all)
	material.set_shader_parameter("tint_counts", counts)

# A color with the brightness of 1, times `light`, and how much of it there is
static func hue_of(name: String, light: float, share: float) -> Vector4:
	var color := linear(name)
	var scale := light / (color.r * BRIGHTNESS.x + color.g * BRIGHTNESS.y + color.b * BRIGHTNESS.z)
	return Vector4(color.r * scale, color.g * scale, color.b * scale, share)
