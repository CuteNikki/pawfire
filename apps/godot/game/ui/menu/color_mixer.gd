class_name ColorMixer
extends UiView
# What any color is made with: what kind it is, how strong and how bright, or its number. In a popover next to the other colors.
# Props: value: a function that says which it is now, on_pick(color)

const AROUND := { &"least": 0.0, &"most": 360.0, &"step": 1.0 }
const PART := { &"least": 0.0, &"most": 100.0, &"step": 1.0 }
# How many stops a track gets. One around all colors needs more.
const STOPS := 12
const SWATCH := 36.0

# Out of 360, and of 100. They stay what they were for black, white and gray, which could be of any color.
var _mixed := Vector3.ZERO
# Null if it is as the sliders say
var _typed: Variant = null

func mounted() -> void: watch(&"look")

static func mixed(parts: Vector3) -> Color: return Color.from_hsv(fmod(parts.x / AROUND.most, 1.0), parts.y / PART.most, parts.z / PART.most)
static func number_of(color: Color) -> String: return "#" + color.to_html(false)

# What someone typed or pasted, or ""
static func read(text: String) -> String:
	var number := text.strip_edges().to_lower().trim_prefix("#")
	const SHORT := 3
	if number.length() == SHORT: number = "".join(PackedStringArray(Array(number.split("")).map(func(one: String) -> String: return one + one)))
	return "#" + number if Looks.is_own_color("#" + number) else ""

func _follow_color(color: Color) -> void:
	if number_of(mixed(_mixed)) == number_of(color): return
	if color.v > 0:
		if color.s > 0: _mixed.x = roundf(color.h * AROUND.most)
		_mixed.y = color.s * PART.most
	_mixed.z = color.v * PART.most

func _mix(axis: int, to: float) -> void:
	_mixed[axis] = to
	_typed = null
	props.on_pick.call(number_of(mixed(_mixed)))
	rerender()

func _type(text: String) -> void:
	_typed = text
	var color := read(text)
	if color: props.on_pick.call(color)
	rerender()

# With all of it taken out, it says which color it is again
func _leave() -> void:
	if not _typed is String or _typed: return
	_typed = null
	rerender()

func _slider(label: String, axis: int, limits: Dictionary) -> Dictionary:
	var stops := PackedColorArray()
	for i in STOPS + 1:
		var at := _mixed
		at[axis] = limits.most * i / STOPS
		# All of them at their best, or there'd be nothing to see around black
		if axis == 0: at = Vector3(at.x, PART.most, PART.most)
		stops.append(Color.from_hsv(minf(at.x / AROUND.most, 1.0), at.y / PART.most, at.z / PART.most))
	return H.column([H.label(label, &"Bold"), H.of(UiColorSlider, {
		&"min_value": limits.least, &"max_value": limits.most, &"step": limits.step, &"stops": stops, &"shown": _mixed[axis], &"accessibility_name": label,
	}, null, { &"picked": func(to: float) -> void: _mix(axis, to) })], 2)

func render() -> Variant:
	var color: Color = props.value.call()
	_follow_color(color)
	return H.room(Vector4(12, 10, 12, 12), H.column([
		_slider("Color", 0, AROUND), _slider("Strength", 1, PART), _slider("Brightness", 2, PART),
		H.row([
			H.of(UiRound, { &"paint": color, &"custom_minimum_size": Vector2(SWATCH, SWATCH), &"size_flags_horizontal": Control.SIZE_SHRINK_BEGIN, &"size_flags_vertical": H.MIDDLE, &"disabled": true, &"focus_mode": Control.FOCUS_NONE }),
			H.of(UiField, { &"shown": number_of(color) if _typed == null else _typed, &"max_length": 7, &"accessibility_name": "Color code" }, null, { &"typed": _type, &"focus_exited": _leave }),
		], 12),
	], 10), { &"size_flags_horizontal": H.FILL })
