class_name SpeakerSettings
extends UiView
# Where a program's sound comes out. Browsers decide that themselves.

# What was found the last time, to show until it's known again
static var _found: Array = []

# Finding out their names takes up to a second on some computers, so that goes on next to the game
func seen() -> void:
	var asker := get_instance_id()
	WorkerThreadPool.add_task(func() -> void: _hear.call_deferred(DeviceNames.speakers(), asker))

static func _hear(names: Array, asker: int) -> void:
	_found = names
	# They may have left the settings by then
	if is_instance_id_valid(asker): (instance_from_id(asker) as SpeakerSettings).rerender()

func render() -> Variant:
	return H.view(DeviceRow, { &"label": "Sound output", &"setting": &"speakers_id", &"found": _found, &"about": "The speakers or headphones that you hear the game from.", &"is_off": false })
