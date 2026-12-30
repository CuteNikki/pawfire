extends SceneTree
# Writes down what the programs for computers are made of and the licenses of all that, which have to come along with them:
# godot --headless --path . --script tools/licenses/licenses.gd -- FILE

const LINE := "\n\n--------------------------------------------------------------------------------\n\n"
const PARTS: Array[Array] = [
	["godot-livekit, for voices", "res://addons/godot-livekit/LICENSE"], ["LiveKit, for voices", "res://tools/licenses/livekit.txt"],
	["WebRTC, for voices", "res://tools/licenses/webrtc.txt"], ["Fredoka, a font", "res://tools/licenses/fredoka.txt"],
	["MoltenVK, for drawing on Macs with Intel", "res://tools/licenses/moltenvk.txt"],
	["Nunito, a font", "res://tools/licenses/nunito.txt"], ["Lucide, for icons", "res://tools/licenses/lucide.txt"],
	["Kenney's Input Prompts, for the buttons of controllers", "res://tools/bakery/prompts/License.txt"],
]

func _init() -> void:
	var parts: Array[String] = ["Pawfire is made with all of this. Thank you!", "Godot Engine\n\n" + Engine.get_license_text().strip_edges()]
	for part in PARTS: parts.append("%s\n\n%s" % [part[0], FileAccess.get_file_as_string(part[1]).strip_edges()])
	var inside := PackedStringArray(["What Godot itself is made of"])
	for one: Dictionary in Engine.get_copyright_info():
		for piece: Dictionary in one.parts: inside.append("%s\n  Copyright (c) %s\n  License: %s" % [one.name, "\n  Copyright (c) ".join(piece.copyright), piece.license])
	parts.append("\n\n".join(inside))
	var licenses := Engine.get_license_info()
	for name: String in licenses: parts.append("%s\n\n%s" % [name, String(licenses[name]).strip_edges()])
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(LINE.join(parts) + "\n")
	quit()
