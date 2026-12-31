class_name Settings
extends RefCounted
# How the game looks, sounds and is played on this device. `Settings.of(&"run")` has one, `Settings.change({ &"run": &"hold" })`
# sets some and keeps them, and `Settings.the.changed` tells which have changed.

signal changed(name: StringName)

const FILE := "user://settings.json"
# How long after a change they are written there, in seconds
const KEEPS_AFTER := 0.3
const WEATHERS: Array[StringName] = [&"clear", &"cloudy", &"rain", &"storm", &"fog", &"snow", &"blizzard"]
const SEASONS: Array[StringName] = [
	&"spring", &"summer", &"fall", &"winter", &"valentines", &"easter", &"pride", &"halloween", &"christmas", &"newyear",
]
# Sounds that players can turn off by themselves, whatever their group's volume is
const SOUND_KINDS: Array[StringName] = [
	&"wind", &"rain", &"thunder", &"waves", &"river", &"birds", &"insects", &"steps", &"bell", &"plants", &"water", &"fishing",
	&"fire", &"fireworks", &"hugs", &"eating",
]

const QUALITIES: Dictionary[StringName, Dictionary] = {
	&"low": {
		&"resolution": &"half", &"shadows": &"off", &"shadow_distance": &"near", &"lamps": &"1", &"plants": &"few", &"particles": &"few",
		&"clouds": true, &"outlines": true, &"animals": true, &"smoothing": &"2",
	},
	&"medium": {
		&"resolution": &"most", &"shadows": &"simple", &"shadow_distance": &"usual", &"lamps": &"4", &"plants": &"some", &"particles": &"some",
		&"clouds": true, &"outlines": true, &"animals": true, &"smoothing": &"4",
	},
	&"high": {
		&"resolution": &"full", &"shadows": &"fine", &"shadow_distance": &"usual", &"lamps": &"4", &"plants": &"all", &"particles": &"all",
		&"clouds": true, &"outlines": true, &"animals": true, &"smoothing": &"4",
	},
}
# The same on this device: edges only take half as much work on phones, where pixels are too small to see much of that
static var qualities: Dictionary[StringName, Dictionary] = _qualities()
# From high over medium to low, with less to draw each time. What's missed the least goes first.
static var levels: Array[Dictionary] = [
	qualities[&"high"],
	qualities[&"high"].merged({ &"shadows": &"simple" }, true),
	qualities[&"medium"].merged({ &"resolution": &"full" }, true),
	qualities[&"medium"],
	qualities[&"medium"].merged({ &"shadow_distance": &"near", &"lamps": &"1" }, true),
	qualities[&"low"].merged({ &"resolution": &"most", &"shadows": &"simple" }, true),
	qualities[&"low"].merged({ &"resolution": &"most" }, true),
	qualities[&"low"],
]

# How far voices can be heard, in metres
const VOICE_DISTANCE := { "least": 5, "usual": 20, "most": 40, "step": 5 }
# In degrees
const FIELD_OF_VIEW := { "least": 40, "usual": 50, "most": 80, "step": 1 }
# In percent, for whatever can be faster or slower than usual
const SPEED := { "least": 20, "usual": 100, "most": 300, "step": 10 }
# In percent. They have to be found, still.
const VISIBILITY := { "least": 20, "usual": 100, "most": 100, "step": 10 }
# In tenths of a metre, as far as `OrbitCamera` goes
const DISTANCE := { "least": 20, "usual": 52, "most": 120, "step": 1 }
# In percent of all the way
const DEAD_ZONE := { "least": 4, "usual": 18, "most": 50, "step": 2 }
const PERCENT := { "least": 0, "usual": 100, "most": 100, "step": 1 }
# In percent of the pixels along each side that there are otherwise
const SHARPNESS := { "least": 67, "usual": 100, "most": 100, "step": 1 }

# Every setting: what it can be, as a list, limits, or its type for what's only looked at with care. The usual one is first below.
const OPTIONS: Dictionary[StringName, Variant] = {
	# Whether everything down to the particles goes along with how well the game runs
	&"auto_quality": TYPE_BOOL,
	&"resolution": [&"half", &"most", &"full", &"extra"],
	# How sharp the island is with that while the quality takes care of itself, which nobody chooses: see `Sharpness`
	&"sharpness": SHARPNESS,
	# Static ones are only those of what stands still, such as trees and tents
	&"shadows": [&"off", &"static", &"simple", &"fine"],
	&"shadow_distance": [&"near", &"usual", &"far"],
	# How many lanterns and torches give light at once
	&"lamps": [&"1", &"4", &"8", &"12"],
	&"plants": [&"few", &"some", &"all"],
	&"particles": [&"few", &"some", &"all"],
	&"clouds": TYPE_BOOL,
	&"outlines": TYPE_BOOL,
	&"animals": TYPE_BOOL,
	# How many times each pixel at an edge is looked at, for edges without steps
	&"smoothing": [&"off", &"2", &"4", &"8"],
	# How many frames there are in a second at most
	&"frames": [&"30", &"60", &"120", &"144", &"165", &"240", &"360", &"all"],
	# The same for programs while the player is in another window
	&"frames_away": [&"30", &"60", &"all"],
	# Whether programs wait for the screen with each frame. Adaptive ones don't when they are late.
	&"vsync": [&"on", &"adaptive", &"off"],
	# Which screen programs are on, from "1", or empty for wherever they open
	&"monitor": TYPE_STRING,
	# How a program is on the screen: borderless ones only cover all of it, exclusive ones have it for themselves
	&"display": [&"window", &"borderless", &"exclusive"],
	# What to show about how well it runs
	&"performance": [&"off", &"fps", &"line", &"small", &"all"],
	# What the sky looks like for this player alone, or as it is at the camp
	&"time": [&"camp", &"sunrise", &"noon", &"evening", &"sunset", &"night"],
	&"weather": [&"camp", &"clear", &"cloudy", &"rain", &"storm", &"fog", &"snow", &"blizzard"],
	# What grows and lies around, what stands there for it, and what there is to hear
	&"season": [&"camp", &"spring", &"summer", &"fall", &"winter", &"valentines", &"easter", &"pride", &"halloween", &"christmas", &"newyear"],
	# In any weather, but only at night
	&"aurora": [&"camp", &"on", &"off"],
	&"brightness": [&"dim", &"usual", &"bright"],
	&"colors": [&"soft", &"usual", &"vivid"],
	# Whether the interface is light or dark, or as the device is
	&"theme": [&"system", &"light", &"dark"],
	# How large names, speech bubbles and the chat are written
	&"text_size": [&"usual", &"large", &"largest"],
	# How large all of the interface of programs is, in percent
	&"interface_size": [&"75", &"100", &"125", &"150", &"200"],
	# For those who get sick from it, or asked their device for less of it
	&"less_motion": TYPE_BOOL,
	# Whose names are above their heads. The player's party counts as friends.
	&"names": [&"everyone", &"friends", &"nobody"],
	# How much of the world is in the picture from top to bottom, in degrees
	&"field_of_view": FIELD_OF_VIEW,
	# How far the camera turns when the player looks around, in percent of the usual
	&"sensitivity": SPEED,
	# The same for the stick of a controller
	&"pad_sensitivity": SPEED,
	# How far one step of the scroll wheel zooms, and everything else that does, in percent of the usual
	&"zoom_speed": SPEED,
	# How far away the camera is from the player, which nobody chooses but by zooming: see `MenuView`
	&"distance": DISTANCE,
	# Whether up looks down, and the other way around
	&"reverse_look": TYPE_BOOL,
	# How far a stick has to be pushed before it counts, in percent, as old ones never quite rest
	&"dead_zone": DEAD_ZONE,
	# Whether the right stick walks and the left one looks around
	&"swap_sticks": TYPE_BOOL,
	# Whose buttons are shown for a controller: one of `Prompts.CONTROLLERS`, or whichever it seems to be
	&"button_icons": [&"auto", &"xbox", &"xbox_360", &"playstation_5", &"playstation_4", &"playstation_3", &"switch_2", &"switch", &"joy_con_left", &"joy_con_right", &"gamecube", &"wii_u", &"steam_deck", &"steam_controller", &"steam_controller_2015", &"steam_frame"],
	# The names of keys on the buttons that do the same
	&"show_keys": TYPE_BOOL,
	# Whether controllers and phones shake for what shouldn't be missed
	&"vibration": TYPE_BOOL,
	# Where the thumb that walks is on a touch screen. Jumping is on the other side.
	&"walk_side": [&"left", &"right"],
	# Whether the stick there comes to wherever the thumb lands, or stays in its corner
	&"stick_place": [&"thumb", &"corner"],
	# Whether they run as soon as it's pushed all the way, instead of further than that
	&"always_run": TYPE_BOOL,
	# How large the stick and the buttons for the other thumb are
	&"touch_size": [&"small", &"usual", &"large"],
	# How well they can be seen on top of the world, in percent
	&"touch_visibility": VISIBILITY,
	# Whether the player holds a key to run, or presses it to start and again to stop
	&"run": [&"hold", &"toggle"],
	# The key for everything that has one: see `Keys`
	&"keys": TYPE_DICTIONARY,
	# How loud everything is, in percent, voices too, and how loud each kind of sound is next to that
	&"main_volume": PERCENT,
	&"nature_volume": PERCENT,
	&"world_volume": PERCENT,
	&"menu_volume": PERCENT,
	&"message_volume": PERCENT,
	&"music_volume": PERCENT,
	# What there is to hear while the player is in another tab, voices with all but `nothing`
	&"background": [&"all", &"messages", &"nothing"],
	# Which sounds the player doesn't want to hear at all
	&"silenced": TYPE_ARRAY,
	# Which speakers or headphones, as the device calls them. Empty for whichever it uses.
	&"speakers_id": TYPE_STRING,
	# Whether the player hears others and can talk to them
	&"voice": TYPE_BOOL,
	# Whether it's on while they hold a key, or all the time: for those close by, and for their party
	&"microphone": [&"push", &"open"],
	&"party_microphone": [&"push", &"open"],
	# Which one it is, as the device calls it. Empty for whichever the device uses.
	&"microphone_id": TYPE_STRING,
	# What is taken out of the player's voice: noise around them, and what comes out of their speakers
	&"noise_suppression": TYPE_BOOL,
	&"echo_cancellation": TYPE_BOOL,
	# How loud others are, in percent
	&"voice_volume": PERCENT,
	&"party_volume": PERCENT,
	# Up to where the player hears those close by, and up to where those hear them, in metres
	&"hears_until": VOICE_DISTANCE,
	&"heard_until": VOICE_DISTANCE,
	# What the player's Discord app shows, see DiscordStatus: whether it does, the camp, what they do there, a button to join them there, also if it's
	# their own that is only for those with an invite, and which animal they are
	&"discord": TYPE_BOOL,
	&"discord_camp": TYPE_BOOL,
	&"discord_doing": TYPE_BOOL,
	&"discord_join": TYPE_BOOL,
	&"discord_own": TYPE_BOOL,
	&"discord_animal": TYPE_BOOL,
}

static var defaults: Dictionary[StringName, Variant] = _defaults()
# What the settings are on this device until the player changes them
static var usual: Dictionary[StringName, Variant] = _usual()
static var the := Settings.new()

static func _defaults() -> Dictionary[StringName, Variant]:
	var all: Dictionary[StringName, Variant] = {
		&"auto_quality": true, &"frames": &"all", &"frames_away": &"all", &"vsync": &"on", &"display": &"window", &"monitor": "", &"performance": &"off", &"time": &"camp", &"weather": &"camp", &"season": &"camp",
		&"aurora": &"camp", &"brightness": &"usual", &"colors": &"usual", &"theme": &"system", &"text_size": &"usual", &"interface_size": &"100", &"less_motion": false,
		&"names": &"everyone", &"reverse_look": false, &"swap_sticks": false, &"button_icons": &"auto", &"show_keys": true, &"vibration": true, &"walk_side": &"left",
		&"stick_place": &"thumb", &"always_run": false, &"touch_size": &"usual", &"run": &"hold", &"keys": Keys.USUAL.duplicate(),
		&"background": &"messages", &"speakers_id": "", &"silenced": [], &"voice": true, &"microphone": &"push", &"party_microphone": &"push", &"microphone_id": "",
		&"noise_suppression": false, &"echo_cancellation": false,
		&"discord": true, &"discord_camp": true, &"discord_doing": true, &"discord_join": true, &"discord_own": false, &"discord_animal": true,
	}
	all.merge(QUALITIES[&"high"])
	for name in OPTIONS:
		if OPTIONS[name] is Dictionary: all[name] = OPTIONS[name].usual
	return all

static func _usual() -> Dictionary[StringName, Variant]:
	var all := defaults.duplicate()
	# Phones have less to draw with, and get hot
	if DisplayServer.is_touchscreen_available() and is_phone(): all.merge(qualities[&"medium"], true)
	all[&"less_motion"] = _wants_less_motion()
	return all

# Whether the player has asked their device for that
static func _wants_less_motion() -> bool:
	if OS.has_feature("web"): return true if JavaScriptBridge.eval("matchMedia('(prefers-reduced-motion: reduce)').matches", true) else false
	return DisplayServer.accessibility_should_reduce_animation() == 1

# How many pixels the island is drawn with for each one of the page, along one side. On screens with very fine pixels, twice as many
# as the page has are enough.
static func picture_scale() -> float:
	var share: float = RESOLUTIONS[of(&"resolution")]
	if of(&"auto_quality"): share = maxf(share * of(&"sharpness") / 100.0, minf(share, RESOLUTIONS[&"half"]))
	return minf(1.0, 2.0 / pixel_density()) * share
static func pixel_density() -> float: return maxf(1.0, (Engine.get_main_loop() as SceneTree).root.content_scale_factor)
# Whether it's a device that's mostly used with fingers
static func is_phone() -> bool: return OS.has_feature("mobile") or OS.has_feature("web_ios") or OS.has_feature("web_android")

var values: Dictionary[StringName, Variant] = {}

static func _qualities() -> Dictionary[StringName, Dictionary]:
	var all := QUALITIES.duplicate()
	if is_phone(): all[&"medium"] = all[&"medium"].merged({ &"smoothing": &"2" }, true)
	return all

func _init() -> void:
	var text := WholeFile.read_text(FILE)
	var saved: Variant = JSON.parse_string(text) if text else OldSettings.find()
	values = read(saved)
	# Only for this time: -- --settings={"season":"fall"}
	for argument in Arguments.given():
		if argument.begins_with("--settings="): values = read(values.merged(JSON.parse_string(argument.trim_prefix("--settings=")), true))

static func of(name: StringName) -> Variant: return the.values[name]

static var _is_kept_soon := false

# Without `keeps` it's only for now, and gone the next time
static func change(changes: Dictionary, keeps := true) -> void:
	var news: Array[StringName] = []
	for name: StringName in changes:
		if typeof(the.values[name]) == typeof(changes[name]) and the.values[name] == changes[name]: continue
		the.values[name] = changes[name]
		news.append(name)
	if not news: return
	if keeps: _keep_soon()
	for name in news: the.changed.emit(name)

# A slider that's moved changes them many times a second
static func _keep_soon() -> void:
	if _is_kept_soon: return
	var tree := Engine.get_main_loop() as SceneTree
	if not tree: return _keep()
	_is_kept_soon = true
	tree.create_timer(KEEPS_AFTER, true, false, true).timeout.connect(keep_now)

# Before the program ends, or nobody may come back to it
static func keep_now() -> void: if _is_kept_soon: _keep()

static func _keep() -> void:
	_is_kept_soon = false
	# Without a place to keep them, they are only for this time
	WholeFile.write(FILE, JSON.stringify(the.values).to_utf8_buffer())

# Whether a setting can be this
static func allows(name: StringName, value: Variant) -> bool:
	var options: Variant = OPTIONS[name]
	if options is Array: return (value is String or value is StringName) and StringName(value) in options
	if options is Dictionary: return (value is int or value is float) and value >= options.least and value <= options.most and fmod(value - options.least, options.step) == 0.0
	if options == TYPE_STRING: return value is String
	return typeof(value) == options

# Makes settings of whatever was saved, with the usual ones for what's missing or unknown
static func read(saved: Variant) -> Dictionary[StringName, Variant]:
	var all := usual.duplicate()
	if not saved is Dictionary: return all
	for name in OPTIONS:
		if not saved.has(String(name)): continue
		var value: Variant = saved[String(name)]
		if name == &"keys": all[name] = Keys.read(value)
		elif name == &"silenced":
			if value is Array: all[name] = SOUND_KINDS.filter(func(kind: StringName) -> bool: return String(kind) in value)
		elif allows(name, value): all[name] = StringName(value) if OPTIONS[name] is Array else int(value) if OPTIONS[name] is Dictionary else value
	return all

const GRAPHICS: Array[StringName] = [
	&"resolution", &"shadows", &"shadow_distance", &"lamps", &"plants", &"particles", &"clouds", &"outlines", &"animals",
	&"smoothing",
]

static func _is_like(graphics: Dictionary) -> bool: return GRAPHICS.all(func(name: StringName) -> bool: return of(name) == graphics[name])

# Which quality the settings add up to, or nothing for a mix
static func quality() -> StringName:
	for name in qualities:
		if _is_like(qualities[name]): return name
	return &""

# Which of the levels they are at, or -1 for none of them
static func level() -> int:
	for i in levels.size():
		if _is_like(levels[i]): return i
	return -1

# What's on which page of the settings, all there is
const PAGES: Dictionary[StringName, Array] = {
	&"graphics": [
		&"auto_quality", &"resolution", &"shadows", &"shadow_distance", &"lamps", &"plants", &"particles", &"clouds", &"outlines",
		&"animals", &"smoothing", &"display", &"monitor", &"vsync", &"frames", &"frames_away", &"performance",
	],
	&"view": [&"time", &"weather", &"season", &"aurora", &"brightness", &"colors", &"theme", &"text_size", &"interface_size", &"names", &"less_motion"],
	&"audio": [
		&"main_volume", &"nature_volume", &"world_volume", &"menu_volume", &"message_volume", &"music_volume", &"silenced",
		&"background", &"speakers_id", &"voice",
		&"hears_until", &"heard_until", &"voice_volume", &"party_volume", &"microphone", &"party_microphone", &"microphone_id",
		&"noise_suppression", &"echo_cancellation",
	],
	&"privacy": [&"discord", &"discord_camp", &"discord_doing", &"discord_join", &"discord_own", &"discord_animal"],
	&"controls": [
		&"sensitivity", &"pad_sensitivity", &"zoom_speed", &"field_of_view", &"run", &"reverse_look", &"dead_zone", &"swap_sticks", &"button_icons",
		&"vibration", &"walk_side", &"stick_place", &"touch_size", &"touch_visibility", &"always_run", &"show_keys", &"keys",
	],
}

# What a page has in some settings
static func page_of(page: StringName, from: Dictionary) -> Dictionary:
	var some := {}
	for name: StringName in PAGES[page]: some[name] = from[name]
	return some

# Whether a page is as it usually is. How much there is to draw may be anything while that goes up and down by itself.
static func is_usual(page: StringName) -> bool:
	return PAGES[page].all(func(name: StringName) -> bool: return of(name) == usual[name] or (name in GRAPHICS and of(&"auto_quality")))

# The share of the screen's pixels, along each side, that get drawn
const RESOLUTIONS := { &"half": 0.5, &"most": 0.75, &"full": 1.0, &"extra": 1.5 }
# How many looks an edge gets
const SMOOTHINGS: Dictionary[StringName, Viewport.MSAA] = { &"off": Viewport.MSAA_DISABLED, &"2": Viewport.MSAA_2X, &"4": Viewport.MSAA_4X, &"8": Viewport.MSAA_8X }
# The share of all plants or particles that there are
const SHARES := { &"few": 0.3, &"some": 0.65, &"all": 1.0 }
# The hour of the day the sky stays at
const HOURS := { &"camp": -1.0, &"sunrise": 6.0, &"noon": 12.0, &"evening": 18.5, &"sunset": 20.1, &"night": 0.0 }
# How large the stick and the buttons are, next to the usual
const TOUCH_SIZES := { &"small": 0.8, &"usual": 1.0, &"large": 1.3 }
# How large text is, next to the usual
const TEXT_SIZES := { &"usual": 1.0, &"large": 1.2, &"largest": 1.4 }
# How far shadows reach, next to the usual
const SHADOW_DISTANCES := { &"near": 0.6, &"usual": 1.0, &"far": 1.7 }
# How bright the picture is, next to how it's drawn
const BRIGHTNESS := { &"dim": 0.8, &"usual": 1.0, &"bright": 1.15 }
# The same for how colorful it is
const COLORFULNESS := { &"soft": 0.75, &"usual": 1.0, &"vivid": 1.25 }
