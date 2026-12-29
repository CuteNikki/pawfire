class_name Sounds
extends Node
# Everything there is to hear but voices (sounds.ts). It makes itself the first time it's needed:
#   Sounds.play(&"click")                                in the middle, for menus and messages
#   Sounds.play_at(&"splash", place, 28.0)               from a place, heard up to so many metres away
#   var rain := Sounds.loop(&"rain")                     goes on for as long as `rain.set_volume(0.6)` says so
#   Sounds.listen(head, yaw)                             where the player's ears are, every frame
#   Sounds.change({ &"nature_volume": 50 })              takes everything in `USUAL`, with the names and values of the settings
#
# In the browser all of them are samples: the browser itself plays them, on a thread of its own, so they don't crackle when a frame
# takes long. Godot would have to mix them between two frames there, as it has only one thread. Effects on buses don't work for
# samples, so there are none, and how loud everything is together is right without them.

# Something is played, as loud as it is next to its usual loudness, and from where, or null for what's in the middle
signal played(name: StringName, volume: float, pitch: float, place: Variant)

const MADE := "res://made/sounds/%s.res"
const LATER := "res://made/sounds/later/%s.res"
# How long they wait for the browser to get what there is to see, in seconds
const AFTER_THINGS := 15.0

# The settings it knows. Volumes are in percent, `background` is what there is to hear while the player is somewhere else: 'all',
# 'messages' or 'nothing', and `silenced` has the kinds of `SoundRecipes` that are turned off.
const USUAL := {
	&"main_volume": 100, &"nature_volume": 100, &"world_volume": 100, &"menu_volume": 100, &"message_volume": 100,
	&"music_volume": 100,
	&"background": &"messages", &"silenced": [],
}
const VOLUMES: Dictionary[StringName, StringName] = {
	SoundRecipes.NATURE: &"nature_volume", SoundRecipes.WORLD: &"world_volume", SoundRecipes.MENUS: &"menu_volume",
	SoundRecipes.MESSAGES: &"message_volume", SoundRecipes.MUSIC: &"music_volume",
}
# What isn't heard while the player is somewhere else, unless they want all of it
const IN_SIGHT: Array[StringName] = [SoundRecipes.NATURE, SoundRecipes.WORLD, SoundRecipes.MUSIC]

# How loud all of it is together. Files are all equally loud, see `tools/bakery/mastering.ts`: the levels in `SoundRecipes` are right
# as they are, and this is the one number to change if all of it should be louder or quieter next to voices.
const LOUDNESS := 1.0
# How much of the rest is left while someone talks, for every word to be heard, and how quickly it gets there and back, in seconds.
# `Music` does that itself.
const BEHIND_VOICES: Dictionary[StringName, float] = { SoundRecipes.NATURE: 0.55, SoundRecipes.WORLD: 0.7 }
const BACKS_OFF := 0.25
const COMES_BACK := 1.6
# What's heard again and again gets quieter, such as the steps of a whole crowd: a sound may be there so many times at full volume
# within about `FORGETS` seconds before it does. The player's own steps don't count.
const ENOUGH := 1.5
const FORGETS := 1.0
# The bus all groups go to. Each of those has its own, called as the group.
const BUS := &"sounds"
# How quickly volumes change, in seconds
const EASE := 0.08
# Changes smaller than this can't be heard, and don't count
const SMALL := 0.004
# The most sounds at once. The same one again has to wait for this long, in ms.
const MOST := 40
const APART := 25
# Up to where a sound is as loud as it gets, in metres
const CLOSE := 2.0
# What's this close to the ears is in the middle, such as the player's own steps
const HERE := 0.6
# How far to one side a sound can go, for Godot: as far as in Pawfire, where it never only reaches one ear
const SIDES := 1.6
# How loud each ear gets what's in the middle, for what's the same for both
const MIDDLE := sqrt(0.5)
# Godot's filter for what's far away, in Hz, fades in for the first 10 ms, even if it doesn't filter anything: a step next to the player was
# 3 dB quieter than their own. This turns it off. What's only heard from far away was set by ear with it, and keeps it.
const NO_FILTER := 20500.0
const FILTER := 5000.0
# Longer ones are unpacked when they are needed for the first time, and all others before, in seconds
const LONG := 5.0

static var _the: Sounds

var settings := USUAL.duplicate()
var ears := AudioListener3D.new()
var _cooked: Dictionary[StringName, Cooked] = {}
# Which variant of each came last, and when, in ms: those from around the player, and their own, which nobody else gets in the way of
var _last: Dictionary[StringName, int] = {}
var _others_at: Dictionary[StringName, int] = {}
var _own_at: Dictionary[StringName, int] = {}
# What plays the last one of each from around the player, how loud that is, and how much there had been of it before
var _others_by: Dictionary[StringName, Dictionary] = {}
var _free: Array[AudioStreamPlayer] = []
var _free_around: Array[AudioStreamPlayer3D] = []
var _playing := 0
# What's still to be loaded, one a frame, and what's to be played in a moment
var _waiting: Array[StringName] = []
var _unpacking: Array[AudioStream] = []
var _soon: Array[Dictionary] = []
# What's on its way out: its player, what that plays, and how much quieter it gets in a second
var _fades: Array[Dictionary] = []
var _loops: Array[SoundLoop] = []
# How much there has been of each a moment ago, and when, in ms
var _often: Dictionary[StringName, Vector2] = {}
# Whether someone else talks, and how far the rest has got out of their way by now, from 0 to 1
var _is_talking := false
var _behind := 0.0
# How loud each bus is, and should be
var _now: Dictionary[StringName, float] = {}
var _wanted: Dictionary[StringName, float] = {}
var _is_away := false
# Browsers only let a page make sounds once the player has done something on it
var _is_awake := not OS.has_feature("web")
var _is_sampled := OS.has_feature("web")
# Browsers call this, and forget it if nothing here holds it
var _on_visible: JavaScriptObject

static func the() -> Sounds:
	if _the == null:
		_the = Sounds.new()
		_the.name = "Sounds"
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_the)
	return _the

# Plays a sound once, as another one of its kind than the last time. `volume` is next to how loud it usually is, `pitch` 2 is an
# octave higher, and `after` in how many seconds. Without it being there yet, it's just not heard.
static func play(name: StringName, volume := 1.0, pitch := 1.0, after := 0.0) -> void: the()._play(name, volume, pitch, after, null, true)

# The same from a place that can be heard from `reach` metres away, without the first `skip` seconds of it. It's the player's
# own if `is_own`, however close others are. Returns what plays it, or null, for `fade_out`.
static func play_at(name: StringName, place: Vector3, reach: float, volume := 1.0, pitch := 1.0, after := 0.0, skip := 0.0, is_own := false) -> Node:
	var away := the().ears.position.distance_to(place)
	return the()._play(name, volume * fading(away, reach), pitch, after, place if away > HERE else null, is_own, skip)

# The same for what everyone around hears at once: always that `take` of it, counted on and on, and exactly that pitch, where
# `higher` goes from -1 to 1 for as much as the recipe says it varies
static func play_take(name: StringName, take: int, higher: float, place: Vector3, reach: float, volume := 1.0) -> void:
	var away := the().ears.position.distance_to(place)
	# Below 0 it would be any of them
	the()._play(name, volume * fading(away, reach), 1.0, 0.0, place if away > HERE else null, false, 0.0, absi(take), higher)

# The same from a direction, wherever that is, without the first `skip` seconds of it
static func play_from(name: StringName, place: Vector3, volume := 1.0, pitch := 1.0, skip := 0.0) -> void: the()._play(name, volume, pitch, 0.0, place, false, skip)

# Ends a sound before it's over, in so many seconds. `player` is what `play_at` gave back for it, which may play others by now.
static func fade_out(name: StringName, player: Node, seconds: float) -> void:
	if player and player.playing and player.stream in the().cooked(name).variants: the()._fades.append({ player = player, stream = player.stream, by = player.volume_linear / seconds })

# A sound that goes on, silent until it gets a volume. One that comes from somewhere is `placed`. The second one of the same sound has to be
# `behind` the first, as a share of all of it, or both are heard as one with an echo.
static func loop(name: StringName, placed := false, behind := 0.0) -> SoundLoop: return SoundLoop.new(the(), name, placed, behind)

# Where the player hears from: their head, turned as the camera is, 0 for looking along -z
static func listen(at: Vector3, yaw: float) -> void:
	var ears := the().ears
	if at != ears.position: ears.position = at
	if not is_equal_approx(yaw, ears.rotation.y): ears.rotation.y = yaw

static func change(changes: Dictionary) -> void:
	for name: StringName in USUAL:
		if changes.has(name): the().settings[name] = changes[name]
	the()._set_volumes()

# How loud something is that's so far away
static func fading(away: float, reach: float) -> float: return (1.0 - clampf((away - CLOSE) / (reach - CLOSE), 0.0, 1.0)) ** 2

# The player is somewhere else, such as in another tab, or back
static func set_away(is_away: bool) -> void:
	the()._is_away = is_away
	the()._set_volumes()
	# No frame comes anymore to do it bit by bit
	if is_away: the()._ease_volumes(INF)

static func is_away() -> bool: return the()._is_away

# Someone talks who can be heard, or nobody does anymore
static func make_room(is_talking: bool) -> void: the()._is_talking = is_talking

# Whether anything can be heard yet
func is_awake() -> bool: return _is_awake

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_add_bus(BUS, &"Master")
	for group in SoundRecipes.GROUPS: _add_bus(group, BUS)
	_set_volumes()
	_ease_volumes(INF)
	for name in SoundRecipes.ALL: _waiting.append(name)

func _add_bus(bus: StringName, to: StringName) -> void:
	if AudioServer.get_bus_index(bus) >= 0: return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	AudioServer.set_bus_send(AudioServer.bus_count - 1, to)

func _ready() -> void:
	add_child(ears)
	ears.make_current()
	if not OS.has_feature("web"): return
	_on_visible = JavaScriptBridge.create_callback(func(_event: Array) -> void: set_away(JavaScriptBridge.get_interface("document").hidden))
	JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _on_visible)
	if not Later.is_there(Later.SOUNDS): _wait_for_others()

func _notification(what: int) -> void:
	if _the != self or OS.has_feature("web"): return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: set_away(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN: set_away(false)

func _input(event: InputEvent) -> void: if not _is_awake and can_wake(event): wake()

func wake() -> void: _is_awake = true

# Whether browsers let a page make sounds from this on: a key other than Escape, a mouse button, or a finger that's lifted
static func can_wake(event: InputEvent) -> bool:
	# Godot makes a mouse out of fingers, which presses too early
	if event.device == InputEvent.DEVICE_ID_EMULATION: return false
	if event is InputEventKey: return event.pressed and event.keycode != KEY_ESCAPE
	if event is InputEventMouseButton: return event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
	return event is InputEventScreenTouch and not event.pressed and not event.canceled

# The game can begin without most of them. What there is to see has the line for itself first, but not forever.
func _wait_for_others() -> void:
	await Later.arrives(Later.THINGS, AFTER_THINGS)
	await Later.arrives(Later.SOUNDS)
	for name in SoundRecipes.ALL:
		if not _cooked.has(name): _waiting.append(name)

# A sound, or null while it isn't there
func cooked(name: StringName) -> Cooked:
	if _cooked.has(name): return _cooked[name]
	for folder: String in [MADE, LATER]:
		if not ResourceLoader.exists(folder % name): continue
		_cooked[name] = load(folder % name)
		return _cooked[name]
	return null

func is_silenced(name: StringName) -> bool:
	var silenced: Array = settings.silenced
	return not silenced.is_empty() and SoundRecipes.kinds_of(name).any(func(kind: StringName) -> bool: return kind in silenced)

func _play(name: StringName, volume: float, pitch: float, after: float, place: Variant, is_own: bool, skip := 0.0, take := -1, higher := 0.0) -> Node:
	if volume <= SMALL or not _is_awake or not is_inside_tree() or is_silenced(name): return null
	var now := Time.get_ticks_msec()
	if after > 0.0:
		_soon.append({ at = now + after * 1000.0, name = name, volume = volume, pitch = pitch, place = place, is_own = is_own })
		return null
	var one := cooked(name)
	var before := _own_at if is_own else _others_at
	if one == null: return null
	# Of all who do the same at once, the closest is heard, whoever comes first
	if now - before.get(name, -APART) < APART and (is_own or not _make_way(name, volume)): return null
	if _playing >= MOST and not is_own: return null
	var count := one.variants.size()
	var variant: int = (_last.get(name, -1) + 1 + randi() % maxi(1, count - 1)) % count if take < 0 else take % count
	_last[name] = variant
	before[name] = now
	var recipe := SoundRecipes.ALL[name]
	var varies: float = recipe.get(&"varies", 0.0)
	var player := _player(place)
	player.stream = one.variants[variant]
	player.bus = recipe.group
	player.pitch_scale = pitch * 2.0 ** (randf_range(-varies, varies) if take < 0 else higher * varies)
	if not is_own: _others_by[name] = { player = player, stream = player.stream, volume = volume, often = _often.get(name, Vector2.ZERO) }
	var left := _again(name, volume, now) if not is_own or not recipe.group in IN_SIGHT else 1.0
	player.volume_linear = recipe.level * volume * left * (MIDDLE if place == null else 1.0)
	if place != null: player.attenuation_filter_cutoff_hz = NO_FILTER if recipe.group == SoundRecipes.WORLD and not recipe.has(&"far") else FILTER
	_playing += 1
	player.play(skip)
	played.emit(name, volume, pitch, place)
	return player

# Stops one from around the player that has just begun, for a louder one of its kind. Returns whether it did.
func _make_way(name: StringName, volume: float) -> bool:
	var last := _others_by[name]
	if volume <= last.volume: return false
	if last.player.playing and last.player.stream == last.stream:
		last.player.stop()
		_is_free(last.player)
	_often[name] = last.often
	return true

# How much of a sound is left after all of its kind that were heard a moment ago
func _again(name: StringName, volume: float, now: int) -> float:
	var often: Vector2 = _often.get(name, Vector2.ZERO)
	var before := often.x * exp((often.y - now) / (FORGETS * 1000.0))
	_often[name] = Vector2(before + volume * volume, now)
	return 1.0 / sqrt(1.0 + before / ENOUGH)

# One that's free. Those that come from a place have it.
func _player(place: Variant) -> Node:
	if place == null:
		if _free: return _free.pop_back()
		var player := AudioStreamPlayer.new()
		_set_up(player)
		player.finished.connect(_is_free.bind(player))
		return player
	var around: AudioStreamPlayer3D = _free_around.pop_back() if _free_around else null
	if around == null:
		around = make_placed()
		around.finished.connect(_is_free.bind(around))
	around.position = place
	return around

func _is_free(player: Node) -> void:
	_playing -= 1
	if player is AudioStreamPlayer3D: _free_around.append(player)
	else: _free.append(player)

func _set_up(player: Node) -> void:
	player.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE if _is_sampled else AudioServer.PLAYBACK_TYPE_STREAM
	add_child(player)

# One for both ears that's in the middle, for whoever takes care of it themselves
func make_wide(group: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = group
	_set_up(player)
	return player

# Godot only works out the side something comes from: how loud it is far away is up to `fading`
func make_placed() -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.attenuation_filter_db = 0.0
	player.max_db = 6.0
	player.panning_strength = SIDES
	player.area_mask = 0
	_set_up(player)
	return player

func _process(seconds: float) -> void:
	_behind = move_toward(_behind, float(_is_talking), seconds / (BACKS_OFF if _is_talking else COMES_BACK))
	_ease_volumes(seconds)
	var now := Time.get_ticks_msec()
	for one: Dictionary in _soon.duplicate():
		if now < one.at: continue
		_soon.erase(one)
		_play(one.name, one.volume, one.pitch, 0.0, one.place, one.is_own)
	for one in _loops.duplicate(): one.step(seconds)
	for fade: Dictionary in _fades.duplicate(): _fade(fade, seconds)
	if _waiting: _prepare(_waiting.pop_front())
	elif _unpacking and _is_sampled:
		var stream: AudioStream = _unpacking.pop_front()
		if not AudioServer.is_stream_registered_as_sample(stream): AudioServer.register_stream_as_sample(stream)

# It's silent until it's over, and then there for the next one
func _fade(one: Dictionary, seconds: float) -> void:
	var is_same: bool = one.player.playing and one.player.stream == one.stream
	if is_same: one.player.volume_linear = maxf(0.0, one.player.volume_linear - one.by * seconds)
	if not is_same or one.player.volume_linear <= 0.0: _fades.erase(one)

func _prepare(name: StringName) -> void:
	var one := cooked(name)
	if one == null: return
	for stream in one.variants:
		if stream.get_length() < LONG: _unpacking.append(stream)

func _set_volumes() -> void:
	# Half of it should sound half as loud
	var loudness := func(percent: float) -> float: return (percent / 100.0) ** 2
	var hears: StringName = settings.background if _is_away else &"all"
	_wanted[&"Master"] = 0.0 if hears == &"nothing" else loudness.call(settings.main_volume)
	_wanted[BUS] = LOUDNESS
	for group in SoundRecipes.GROUPS:
		_wanted[group] = 0.0 if hears != &"all" and group in IN_SIGHT else loudness.call(settings[VOLUMES[group]])

func _ease_volumes(seconds: float) -> void:
	for bus in _wanted:
		var volume: float = _now.get(bus, -1.0)
		var wanted := _wanted[bus] * lerpf(1.0, BEHIND_VOICES.get(bus, 1.0), _behind)
		if volume == wanted: continue
		volume = lerpf(maxf(0.0, volume), wanted, 1.0 - exp(-seconds / EASE))
		if absf(volume - wanted) < SMALL: volume = wanted
		_now[bus] = volume
		# The browser can't do nothing at all
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), maxf(volume, 0.00001))

func start_loop(one: SoundLoop) -> void:
	if not one in _loops: _loops.append(one)
func end_loop(one: SoundLoop) -> void: _loops.erase(one)
func loops_heard() -> Array[StringName]:
	var heard: Array[StringName] = []
	for one in _loops: if one.volume() > SMALL and not one.name() in heard: heard.append(one.name())
	return heard
