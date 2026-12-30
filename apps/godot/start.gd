extends Node
# Begins with the game, or with another scene to take a picture of or to try something: -- --scene=res://tests/scenes/light.tscn

const GAME := "res://game/main.tscn"
# What takes about the same time each when the game is loaded one after the other, for the loading screen to say how far that is
const PARTS: Array[String] = [
	"res://game/shared/land.gd", "res://game/characters/animal.gd", "res://game/session.gd", "res://game/island/things.gd",
	"res://game/sky/heaven.gd", "res://game/player/player.gd", "res://game/ui/game_ui.gd",
]
# With `Arguments.HELPS` it's no game, but one of `ShaderHelpers`, for the program with the user folder that comes after it. That one needs
# little of the game, so it's only loaded then.
const HELPER := "res://game/play/shader_helper.gd"

# How many of them there are already
var _loaded := 0

func _ready() -> void:
	get_tree().auto_accept_quit = false
	var scene := GAME
	for argument in Arguments.given():
		if argument.begins_with(Arguments.HELPS): return add_child(load(HELPER).new(argument.trim_prefix(Arguments.HELPS)))
		if argument.begins_with("--scene="): scene = argument.trim_prefix("--scene=")
	# The browser compiles what the menu takes while everything else loads
	BrowserPage.prepare_shaders(Season.season_now())
	var packed: PackedScene = await _load_aside(scene) if ProgramStart.is_program() else load(scene)
	if not Ending.is_near: get_tree().change_scene_to_packed.call_deferred(packed)

func _notification(what: int) -> void: if what == NOTIFICATION_WM_CLOSE_REQUEST: Ending.begin(get_tree())

# In a thread of its own, for the loading screen to go on meanwhile. Browsers have none, and a page that does that itself.
func _load_aside(scene: String) -> PackedScene:
	add_child(LoadingScreen.new())
	var paths := (PARTS if scene == GAME else [] as Array[String]) + [scene]
	# Each stays until the last one has it
	var loaded: Array[Resource] = []
	await Aside.run(func() -> void:
		for path in paths:
			loaded.append(load(path))
			_loaded += 1
			if Ending.is_near: return, func() -> void: LoadingScreen.part = LoadingScreen.LOADED * _loaded / paths.size())
	return loaded.back() as PackedScene
