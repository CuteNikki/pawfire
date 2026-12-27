class_name SpeakerSettings
extends UiView
# Where a program's sound comes out. Browsers decide that themselves.

var _found: Array = []

# Finding out their names takes a moment, so it's only done once
func mounted() -> void:
	_found = DeviceNames.speakers()
	rerender()

func render() -> Variant:
	return H.view(DeviceRow, { &"label": "Sound output", &"setting": &"speakers_id", &"found": _found, &"about": "The speakers or headphones that you hear the game from.", &"is_off": false })
