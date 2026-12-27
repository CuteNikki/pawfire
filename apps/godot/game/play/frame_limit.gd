class_name FrameLimit
# How many frames there are in a second at most, and whether they wait for the screen. Browsers always wait for it.

const WAITS: Dictionary[StringName, DisplayServer.VSyncMode] = {
	&"on": DisplayServer.VSYNC_ENABLED, &"adaptive": DisplayServer.VSYNC_ADAPTIVE, &"off": DisplayServer.VSYNC_DISABLED,
}

static func _of(limit: StringName) -> int: return 0 if limit == &"all" else int(String(limit))

# As the settings say. `is_away` while the player is in another window.
static func follow(is_away: bool) -> void:
	var limit := _of(Settings.of(&"frames"))
	if is_away and WindowMode.can_change():
		var there := _of(Settings.of(&"frames_away"))
		if there: limit = mini(limit, there) if limit else there
	Engine.max_fps = limit
	if WindowMode.can_change() and DisplayServer.window_get_vsync_mode() != WAITS[Settings.of(&"vsync")]: DisplayServer.window_set_vsync_mode(WAITS[Settings.of(&"vsync")])
