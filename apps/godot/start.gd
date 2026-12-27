extends Node
# Begins with the game, or with another scene to take a picture of or to try something: -- --scene=res://tests/scenes/light.tscn

const GAME := "res://game/main.tscn"

func _ready() -> void:
	var scene := GAME
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--scene="): scene = argument.trim_prefix("--scene=")
	get_tree().change_scene_to_file.call_deferred(scene)
