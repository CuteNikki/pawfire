extends "res://tests/checks.gd"
# What microphones are called

const USB := "alsa_input.usb-SteelSeries_SteelSeries_Alias_Pro_1-00.analog-stereo"
const CAMERA := "alsa_input.usb-Remo_Tech_Co.__Ltd._OBSBOT_Meet_2-02.analog-stereo"
const OWN := "alsa_input.pci-0000_10_00.6.analog-stereo"

static func _names(ids: Array, told: Dictionary) -> Array: return MicrophoneNames.named(ids, told).map(func(one: Dictionary) -> String: return one.name)

func run() -> void:
	var told := MicrophoneNames.read([
		{ "name": USB, "description": "SteelSeries Alias Pro 1 Analog Stereo" }, { "name": CAMERA, "description": "OBSBOT Meet 2 Analog Stereo" },
		{ "name": OWN, "description": "Built-in Audio Analog Stereo" }, { "name": "odd" }, 3,
	])
	is_equal(_names([USB, CAMERA, OWN], told), ["SteelSeries Alias Pro 1", "OBSBOT Meet 2", "Built-in Audio"], "as the system says")
	is_equal(MicrophoneNames.named([USB], told)[0].id, USB, "and still the same one")
	is_equal(_names(["a", "b"], { "a": "Card Analog Stereo", "b": "Card Digital Stereo (IEC958)" }), ["Card Analog Stereo", "Card Digital Stereo (IEC958)"], "two of the same")
	is_equal(_names([USB, CAMERA, OWN, "bluez_input.12_34"], {}), ["SteelSeries Alias Pro 1", "Remo Tech Co. Ltd. OBSBOT Meet 2", "Built-in microphone", "bluez_input.12_34"], "when nobody can be asked")
	is_equal(_names(["Microphone (Yeti Stereo Microphone)", "Studio Pro"], {}), ["Microphone (Yeti Stereo Microphone)", "Studio Pro"], "those of Windows stay")
	is_equal([MicrophoneNames.read(null), MicrophoneNames.read({})], [{}, {}], "or it says something else")
	print("  here: ", MicrophoneNames.of([USB, CAMERA, OWN]).map(func(one: Dictionary) -> String: return one.name))
