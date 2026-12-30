class_name UiColors
# Pawfire's colors for its interface, as in index.css, light and dark

static var light: Dictionary[StringName, Color] = _light()
static var dark: Dictionary[StringName, Color] = _dark()

# A color as CSS writes it, in colors of the screen
static func oklch(lightness: float, chroma: float, hue: float) -> Color:
	var a := chroma * cos(deg_to_rad(hue))
	var b := chroma * sin(deg_to_rad(hue))
	var l := pow(lightness + 0.3963377774 * a + 0.2158037573 * b, 3)
	var m := pow(lightness - 0.1055613458 * a - 0.0638541728 * b, 3)
	var s := pow(lightness - 0.0894841775 * a - 1.291485548 * b, 3)
	var linear := Color(
		4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
		-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
		-0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s,
	)
	return linear.clamp().linear_to_srgb()

static func _light() -> Dictionary[StringName, Color]:
	var foreground := oklch(0.33, 0.045, 45)
	return {
		&"background": oklch(0.98, 0.016, 82),
		&"foreground": foreground,
		&"card": oklch(0.98, 0.016, 82),
		&"card-foreground": foreground,
		&"primary": oklch(0.56, 0.15, 42),
		&"primary-foreground": oklch(0.99, 0.012, 82),
		# The same for thin lines, which need to be brighter in the dark
		&"primary-icon": oklch(0.56, 0.15, 42),
		&"secondary": oklch(0.93, 0.035, 72),
		&"secondary-foreground": foreground,
		&"muted": oklch(0.94, 0.026, 76),
		&"muted-foreground": oklch(0.49, 0.05, 48),
		&"accent": oklch(0.91, 0.055, 68),
		&"accent-foreground": foreground,
		&"destructive": oklch(0.52, 0.19, 22),
		&"destructive-fill": oklch(0.52, 0.19, 22),
		&"border": oklch(0.88, 0.035, 72),
		&"input": oklch(0.81, 0.045, 68),
		&"ring": oklch(0.68, 0.15, 50),
		&"tag": oklch(0.33, 0.045, 45),
		&"tag-foreground": oklch(0.98, 0.016, 82),
		# Lines of a graph on `muted`, which are easy to tell apart for those who see fewer colors, too
		&"graph-first": oklch(0.56, 0.15, 42),
		&"graph-second": oklch(0.5, 0.12, 250),
		&"name-orange": oklch(0.51, 0.13, 45),
		&"name-green": oklch(0.49, 0.1, 160),
		&"name-violet": oklch(0.51, 0.15, 305),
		&"name-blue": oklch(0.5, 0.12, 250),
		&"name-pink": oklch(0.515, 0.15, 0),
		&"party": oklch(0.915, 0.04, 260),
		&"party-foreground": oklch(0.45, 0.09, 260),
		&"whisper": oklch(0.915, 0.045, 330),
		&"whisper-foreground": oklch(0.45, 0.09, 330),
		&"white": Color.WHITE,
		&"black": Color.BLACK,
		&"transparent": Color.TRANSPARENT,
	}

static func _dark() -> Dictionary[StringName, Color]:
	var ink := Color("#2b2030")
	var foreground := oklch(0.94, 0.018, 80)
	return light.merged({
		&"background": ink,
		&"foreground": foreground,
		&"card": ink,
		&"card-foreground": foreground,
		&"primary-icon": oklch(0.68, 0.15, 50),
		&"secondary": oklch(0.34, 0.035, 312),
		&"secondary-foreground": foreground,
		&"muted": oklch(0.32, 0.032, 312),
		&"muted-foreground": oklch(0.76, 0.025, 320),
		&"accent": oklch(0.39, 0.045, 312),
		&"accent-foreground": foreground,
		&"destructive": oklch(0.74, 0.14, 18),
		&"border": oklch(0.39, 0.035, 312),
		&"input": oklch(0.49, 0.04, 312),
		&"tag": ink,
		&"graph-first": oklch(0.68, 0.15, 50),
		&"graph-second": oklch(0.7, 0.12, 245),
		&"name-orange": oklch(0.82, 0.1, 50),
		&"name-green": oklch(0.84, 0.09, 165),
		&"name-violet": oklch(0.82, 0.09, 305),
		&"name-blue": oklch(0.82, 0.08, 240),
		&"name-pink": oklch(0.82, 0.1, 0),
		&"party": oklch(0.4, 0.07, 265),
		&"party-foreground": oklch(0.86, 0.07, 265),
		&"whisper": oklch(0.42, 0.075, 325),
		&"whisper-foreground": oklch(0.86, 0.07, 325),
	} as Dictionary[StringName, Color], true)
