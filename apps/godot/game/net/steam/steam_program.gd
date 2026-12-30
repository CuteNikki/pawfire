extends Node
# What only Steam's version of the program has: whoever plays signs in without typing anything, friends see where they are and can
# come along, and a controller is enough to type. main.gd makes it, and nothing in here is part of any other version.

const SteamLine := preload("res://game/net/steam/steam_line.gd")
const SignIn := preload("res://game/net/steam/steam_sign_in.gd")
# Each player has a folder of their own, as several can take turns on one computer or Steam Deck. The first one goes on with what the
# usual program has saved there.
const FOLDER := "user://steam"
# Whoever counts catches under the same in two places would lose some
const NOT_TWICE: Array[String] = [Storage.COUNTER]

var line := SteamLine.new()
var session: Session
var sign_in: SignIn

# Another one than GodotSteam's is for tests
func _init(given: Object = null) -> void:
	name = "Steam"
	process_mode = PROCESS_MODE_ALWAYS
	line.open(given)

# Where this player's things are
func folder(all := FOLDER, usual := Storage.USUAL) -> String:
	if not line.is_open(): return usual
	var own := all.path_join(line.player())
	if DirAccess.dir_exists_absolute(own): return own
	var is_first := not DirAccess.dir_exists_absolute(all)
	DirAccess.make_dir_recursive_absolute(own)
	if is_first and DirAccess.dir_exists_absolute(usual):
		var without := Storage.new(usual)
		for file in DirAccess.get_files_at(usual):
			if NOT_TWICE.any(func(key: String) -> bool: return without.path_of(key).get_file() == file): continue
			DirAccess.copy_absolute(usual.path_join(file), own.path_join(file), Storage.ONLY_ME)
	return own

func start(its_session: Session) -> void:
	session = its_session
	session.steam = self
	sign_in = SignIn.new(line, session)

func _process(_delta: float) -> void:
	line.step()
	if session: sign_in.step(ServerClock.here())

func _exit_tree() -> void: line.close()
