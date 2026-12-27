class_name Checked
# Small questions about values that come from somewhere else: a file, the server, or what someone typed. JSON only has
# floats, so whole numbers are those without anything behind the point.

const LARGEST_WHOLE := 9007199254740991.0

static func is_number(value: Variant) -> bool: return (value is float or value is int) and is_finite(value)

static func is_whole(value: Variant) -> bool: return is_number(value) and absf(value) <= LARGEST_WHOLE and floorf(value) == value

# From 0 up to `most`, without that one
static func is_whole_below(value: Variant, most: float) -> bool: return is_whole(value) and value >= 0 and value < most

# The value if it's one of those, or else `otherwise`. Also tells text from numbers, where Godot only complains.
static func one_of(value: Variant, options: Array, otherwise: Variant = null) -> Variant:
	for option in options:
		if is_same_value(value, option): return option
	return otherwise

static func is_same_value(a: Variant, b: Variant) -> bool:
	if (a is float or a is int) and (b is float or b is int): return a == b
	# Keys of dictionaries written in code are StringNames, and those from JSON aren't
	if (a is String or a is StringName) and (b is String or b is StringName): return String(a) == String(b)
	return typeof(a) == typeof(b) and a == b

# The same all the way down, no matter which numbers are whole and which are floats
static func is_same_all(a: Variant, b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size(): return false
		for key in a: if not b.has(key) or not is_same_all(a[key], b[key]): return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size(): return false
		for i in a.size(): if not is_same_all(a[i], b[i]): return false
		return true
	return is_same_value(a, b)
