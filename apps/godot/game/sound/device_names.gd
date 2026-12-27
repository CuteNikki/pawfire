class_name DeviceNames
# What to call microphones and speakers. Linux tells programs only what it calls them itself, such as
# alsa_input.usb-Maker_Some_Microphone-00.analog-stereo, but it has better names for people.

const ASKS := "/usr/bin/pactl"
# How many channels it has, and which way it's plugged in, in the names of Linux
const ENDS := " (Analog (Stereo|Mono|Input|Output|Surround.*)|Digital (Stereo|Mono|Input|Output|Surround.*?)( \\(.*\\))?|Multichannel( Input| Output)?|Mono)$"

# [{ id, name }] for what Godot calls them: microphones are "sources" on Linux, and speakers are "sinks"
static func of(ids: Array, kind := "sources") -> Array[Dictionary]:
	return named(ids, _ask(kind) if OS.get_name() == "Linux" else {})

static func microphones() -> Array[Dictionary]: return of(_real(AudioServer.get_input_device_list()))
static func speakers() -> Array[Dictionary]: return of(_real(AudioServer.get_output_device_list()), "sinks")
static func _real(ids: PackedStringArray) -> Array: return Array(ids).filter(func(id: String) -> bool: return id != "Default")

# What the sound system calls each of them, for people
static func _ask(kind: String) -> Dictionary:
	var said: Array = []
	if not FileAccess.file_exists(ASKS) or OS.execute(ASKS, ["--format=json", "list", kind], said) != 0 or not said: return {}
	return read(JSON.parse_string(said[0]))

static func read(answer: Variant) -> Dictionary:
	var names := {}
	if not answer is Array: return names
	for one: Variant in answer:
		if one is Dictionary and one.get("name") is String and one.get("description") is String and one.description: names[one.name] = one.description
	return names

static func named(ids: Array, names: Dictionary) -> Array[Dictionary]:
	var full := {}
	for id: String in ids: full[id] = names[id] if id in names else _tidy(id)
	var short := {}
	var ends := RegEx.create_from_string(ENDS)
	for id: String in ids: short[id] = ends.sub(full[id], "") if id in names else full[id]
	var all: Array[Dictionary] = []
	# Two of the same maker may only differ in what comes at the end
	for id: String in ids: all.append({ id = id, name = short[id] if short.values().count(short[id]) == 1 else full[id] })
	return all

# The best there is without asking
static func _tidy(id: String) -> String:
	var found := RegEx.create_from_string("^alsa_(input|output)\\.(usb|pci)-(.+?)(-\\d+)?\\.[\\w-]+$").search(id)
	if not found: return id
	if found.get_string(2) == "pci": return "Built-in microphone" if found.get_string(1) == "input" else "Built-in speakers"
	var words := found.get_string(3).replace("_", " ").split(" ", false)
	# Many makers are in there twice
	if words.size() > 1 and words[0] == words[1]: words.remove_at(0)
	return " ".join(words)
