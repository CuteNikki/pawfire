class_name ReportSound
extends UiView
# Plays what someone said a minute before and after they were reported for it. It's only loaded once somebody wants to hear it.
# Props: report: its id

# How often it shows where it is, in seconds
const TICK := 0.25

# &"idle", &"loading", &"playing" or &"failed"
var _state := &"idle"
var _player := AudioStreamPlayer.new()
var _at := 0.0

func mounted() -> void:
	add_child(_player, false, INTERNAL_MODE_BACK)
	_player.finished.connect(func() -> void:
		_at = 0
		_become(&"idle"))

func _become(state: StringName) -> void:
	_state = state
	rerender()

static func _time(seconds: float) -> String: return "%d:%02d" % [floori(seconds / 60), int(seconds) % 60]

func _press() -> void:
	if _state == &"playing":
		_at = _player.get_playback_position()
		_player.stop()
		_become(&"idle")
		return
	if not _player.stream:
		_become(&"loading")
		var bytes := await Ui.game.read_report_sound(props.report)
		if bytes: _player.stream = AudioStreamWAV.load_from_buffer(bytes)
		if not _player.stream:
			_become(&"failed")
			return
	_player.volume_linear = minf(1, float(Settings.of(&"voice_volume")) / 100)
	_player.play(_at)
	_become(&"playing")

func _seek(to: float) -> void:
	_at = to
	if _state == &"playing": _player.seek(to)
	rerender()

func render() -> Variant:
	if _state == &"failed": return H.text("What they said isn't there anymore.", &"Muted")
	var is_playing := _state == &"playing"
	if is_playing: _at = _player.get_playback_position()
	var long := _player.stream.get_length() if _player.stream else 0.0
	return [H.row([
		H.button("", &"SmallRound", _press, { &"icon": &"pause" if is_playing else &"play", &"least": Vector2(32, 32), &"tooltip_text": "Pause" if is_playing else "Listen", &"accessibility_name": "Pause" if is_playing else "Listen to what they said", &"is_off": _state == &"loading" }),
		Rows.slider("Where to listen", _at, { least = 0, most = long if long else 1.0, step = 0.1 }, _seek, { &"is_off": not long }),
		# As wide as it gets
		H.label("%s / %s" % [_time(_at), _time(long) if long else "-:--"], &"MutedNumber", { &"custom_minimum_size": Vector2(84, 0), &"horizontal_alignment": HORIZONTAL_ALIGNMENT_RIGHT }),
	], 12), H.every(TICK, rerender) if is_playing else null]

# What there is to hear about a report
static func of(report: Dictionary) -> Variant:
	match report.get("sound"):
		null: return null
		"there": return H.view(ReportSound, { &"report": report.id })
		"soon": return H.text("What they say is still being recorded, for a minute after the report.", &"Muted")
	return H.text("They didn't say anything a minute before or after that.", &"Muted")
