class_name ConnectionSign
# How good someone's connection is, which takes a moment to find out for those who have just come

# What it's called and how many bars it has, by the ping in ms up to which it's that good
const LEVELS := [[80.0, "Very good", &"signal"], [150.0, "Good", &"signal-high"], [300.0, "Slow", &"signal-medium"], [INF, "Bad", &"signal-low"]]

static func of(id: String) -> Dictionary:
	var ping: Variant = UiState.the.pings.get(id)
	var level: Array = []
	if ping != null: for one: Array in LEVELS: if not level and ping <= one[0]: level = one
	var is_bad: bool = level and level[0] == INF
	return H.row([
		H.of(UiIcon, { &"icon": level[2] if level else &"signal", &"side": 16.0, &"color": &"destructive" if is_bad else &"muted-foreground", &"modulate": Color(1, 1, 1, 1.0 if level else 0.25), &"tooltip_text": level[1] + " connection" if level else "", &"mouse_filter": Control.MOUSE_FILTER_PASS }),
		H.label("-" if ping == null else "%d ms" % ping, &"MutedNumber", { &"theme_override_colors/font_color": Ui.color(&"destructive" if is_bad else &"muted-foreground") }),
	], 4)
