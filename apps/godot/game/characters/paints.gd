class_name Paints
extends RefCounted
## The colors of characters and of what they wear.

const INK := Color("33242e")
const WHITE := Color("fffaf2")
const PRINTS: Array[String] = ["plain", "stripes", "dots"]

## What a monkey's face is like, without its fur.
const SKIN := Color("ffd9b3")
## How different the inside of the ears has to be from the fur around it, out of 1.
const APART := 0.34
## The ones with a face of their own, which a pattern goes around instead of over it.
const OWN_FACES: Array[String] = ["redPanda", "raccoon", "monkey", "sheep"]
## The ones whose ears don't have the color of the coat, so that a patch can't cover one of them.
const OWN_EARS: Array[String] = ["redPanda", "raccoon", "sheep", "axolotl"]


## The color of fabric, by its name or as it is.
static func cloth(color: String) -> Color: return Looks.color_of(Looks.CLOTH_COLORS, color)


## A color between two others, as light mixes.
static func mix(a: Color, b: Color, amount: float) -> Color:
	return a.srgb_to_linear().lerp(b.srgb_to_linear(), amount).linear_to_srgb()


## As shaders take them.
# A color for a shader, as it is: Vulkan takes every `Color` that a shader for the world is given for one of the screen, and turns it into light
static func plain(color: Color) -> Vector3: return Vector3(color.r, color.g, color.b)

static func linear(color: Color) -> Vector3:
	var light := color.srgb_to_linear()
	return Vector3(light.r, light.g, light.b)


## The color for the inside of the ears: darker where it would blend in with the fur, or lighter if that is dark.
static func inside_ear(color: Color, fur: Color) -> Color:
	var difference := Vector3(color.r - fur.r, color.g - fur.g, color.b - fur.b).length()
	var away := WHITE if fur.r + fur.g + fur.b < 1.0 else Color("7a2530")
	return mix(color, away, maxf(0.0, 1.0 - difference / APART) * 0.4)


## The color for a line drawn on fur: ink, or a lighter shade of the fur where ink wouldn't show.
static func line_on(fur: Color) -> Color:
	var light := fur.srgb_to_linear()
	return mix(fur, WHITE, 0.5) if light.r * 0.2126 + light.g * 0.7152 + light.b * 0.0722 < 0.13 else INK


## What colors an animal has where: its coat, the light part of its face, belly, paws, bands, ears, spots, what's around the
## eyes (where the lines have to be seen), and marks, which are whatever it has of its own: the rings around its tail, all of
## that, or the dots on its back.
static func of_coat(look: Dictionary) -> Dictionary[String, Color]:
	var colors := _of_pattern(look)
	var coat := colors.coat
	var paws := colors.paws
	var mark := Looks.color_of(Looks.COAT_COLORS, look.mark)
	var light := mix(coat, WHITE, 0.82)
	# What is dark on them has the color of the pattern where that is about the same parts
	var marked: bool = look.pattern in ["mittens", "mask", "points"]
	var socks: bool = look.pattern == "socks"
	var legs := (mark if marked else mix(coat, INK, 0.7)) if paws == coat else paws
	# An animal's own markings stay what they are, whatever the pattern
	match look.species:
		"redPanda": colors.merge({"light": light, "belly": legs, "paws": legs, "marks": light, "ears": light, "eyes": coat}, true)
		"raccoon":
			var dark := mark if marked else mix(coat, INK, 0.7)
			colors.merge({"light": light, "belly": mark if socks else light, "paws": legs, "marks": dark, "ears": light, "eyes": dark}, true)
		"monkey":
			var skin := mark if socks else mix(coat, SKIN, 0.85)
			colors.merge({"light": skin, "belly": skin, "paws": skin if paws == coat else paws, "eyes": skin}, true)
		"dog":
			if colors.ears == coat: colors.ears = mix(coat, INK, 0.3)
		"mouse": colors.marks = inside_ear(Looks.color_of(Looks.NOSE_COLORS, look.beans), coat)
		"deer": colors.merge({"paws": legs, "marks": light}, true)
		"sheep":
			# Its face and legs, which have less wool
			var skin := mark if marked or socks else mix(coat, SKIN, 0.7)
			colors.merge({"light": skin, "belly": coat, "paws": skin if paws == coat else paws, "ears": skin, "eyes": skin}, true)
		# Its gills
		"axolotl": colors.ears = mark if marked else inside_ear(Looks.color_of(Looks.NOSE_COLORS, look.beans), coat)
	return colors


## What a pattern colors on any animal.
static func _of_pattern(look: Dictionary) -> Dictionary[String, Color]:
	var coat := Looks.color_of(Looks.COAT_COLORS, look.coat)
	var mark := Looks.color_of(Looks.COAT_COLORS, look.mark)
	var light := mix(coat, WHITE, 0.82)
	var colors: Dictionary[String, Color] = {
		"coat": coat, "light": light, "belly": light, "paws": coat, "bands": coat, "marks": coat, "spots": coat, "ears": coat, "eyes": coat,
	}
	match look.pattern:
		"socks": colors.merge({"light": mark, "belly": mark, "paws": mark}, true)
		"tabby": colors.merge({"bands": mark, "marks": mark}, true)
		"flame": colors.paws = mark
		"patches": colors.spots = mark
		"points": colors.merge({"light": coat, "belly": coat, "paws": mark, "ears": mark, "eyes": mark}, true)
		"mittens": colors.merge({"paws": mark, "ears": mark}, true)
		"mask": colors.merge({"paws": mark, "ears": mark, "eyes": mark}, true)
	return colors
