extends Node
# What only Steam's version of the program has: whoever plays signs in without typing anything, friends see where they are and can
# come along, and a controller is enough to type. main.gd makes it, and nothing in here is part of any other version.

const SteamLine := preload("res://game/net/steam/steam_line.gd")
const SteamSignIn := preload("res://game/net/steam/steam_sign_in.gd")
const SteamStatus := preload("res://game/net/steam/steam_status.gd")
const SteamKeyboard := preload("res://game/net/steam/steam_keyboard.gd")
# Each player has a folder of their own, as several can take turns on one computer or Steam Deck. The first one goes on with what the
# usual program has saved there.
const FOLDER := "user://steam"
# Whoever counts catches under the same in two places would lose some
const NOT_TWICE: Array[String] = [Storage.COUNTER]
# What a folder is called until all of it is there, and a file as well: Storage.write
const UNFINISHED := ".new"
# An empty file in a player's folder, once nothing of the usual program's can come there anymore
const SETTLED := "settled"

var line := SteamLine.new()
var session: Session
var sign_in: SteamSignIn
var status: SteamStatus
var keyboard := SteamKeyboard.new(line)
# The camp of a friend they want to join, until the game can go there
var _asked := ""

# Another one than GodotSteam's is for tests
func _init(given: Object = null) -> void:
	name = "Steam"
	process_mode = PROCESS_MODE_ALWAYS
	line.open(given)
	WebPage.shows = line.show_page

# Where this player's things are
func folder(all := FOLDER, usual := Storage.USUAL) -> String:
	if not line.is_open(): return usual
	var own := all.path_join(line.player())
	var others := Array(DirAccess.get_directories_at(all)) if DirAccess.dir_exists_absolute(all) else []
	var is_first := others.all(func(name: String) -> bool: return name == line.player() or name.ends_with(UNFINISHED))
	_remove(own + UNFINISHED)
	if FileAccess.file_exists(own.path_join(SETTLED)): return own
	# When that doesn't work, such as on a full disk, it's tried again the next time, until they have made something of their own here.
	# If there's nothing yet, what comes later may be somebody else's.
	if is_first and _is_used(usual) and not _has_anything(own): _bring(usual, own)
	else: _settle(own)
	DirAccess.make_dir_recursive_absolute(own)
	return own

static func _has_anything(folder_of: String) -> bool:
	var saved := Storage.new(folder_of)
	return not saved.read_part(Storage.GUEST).is_empty() or not saved.read_part(Storage.ACCOUNT).is_empty()

# Also if it can't be read right now
static func _is_used(folder_of: String) -> bool:
	var saved := Storage.new(folder_of)
	return FileAccess.file_exists(saved.path_of(Storage.GUEST)) or FileAccess.file_exists(saved.path_of(Storage.ACCOUNT))

static func _settle(which: String) -> void:
	DirAccess.make_dir_recursive_absolute(which)
	FileAccess.open(which.path_join(SETTLED), FileAccess.WRITE)

static func _files_to_bring(usual: String) -> Array:
	var saved := Storage.new(usual)
	var others := NOT_TWICE.map(func(key: String) -> String: return saved.path_of(key).get_file())
	var files := Array(DirAccess.get_files_at(usual)).filter(func(file: String) -> bool: return not file.ends_with(UNFINISHED) and file not in others)
	files.sort()
	return files

# Either all of it or nothing
static func _bring(usual: String, own: String) -> void:
	var unfinished := own + UNFINISHED
	DirAccess.make_dir_recursive_absolute(unfinished)
	var files := _files_to_bring(usual)
	for file: String in files:
		var from := usual.path_join(file)
		var to := unfinished.path_join(file)
		# On a full disk it says that all went well
		if DirAccess.copy_absolute(from, to, Storage.ONLY_ME) == OK and FileAccess.get_file_as_bytes(to) == FileAccess.get_file_as_bytes(from): continue
		_remove(unfinished)
		return
	# While the usual program writes one of them, that can be missing
	if not files or files != _files_to_bring(usual): return _remove(unfinished)
	_settle(unfinished)
	# What the game has written there by itself meanwhile
	_remove(own)
	if DirAccess.rename_absolute(unfinished, own) != OK: _remove(unfinished)

# There are only files in them
static func _remove(which: String) -> void:
	if not DirAccess.dir_exists_absolute(which): return
	for file in DirAccess.get_files_at(which): DirAccess.remove_absolute(which.path_join(file))
	DirAccess.remove_absolute(which)

func start(its_session: Session) -> void:
	session = its_session
	session.steam = self
	sign_in = SteamSignIn.new(line, session)
	status = SteamStatus.new(line, session)
	line.asked_to_join.connect(func(link: String) -> void: _asked = SteamStatus.asked_for(link))

# Where a friend was when the player pressed "Join game", which started the game
func invited_to() -> String: return SteamStatus.asked_for(line.launched_with())

func _process(_delta: float) -> void:
	line.step()
	keyboard.step()
	if not session: return
	sign_in.step(ServerClock.here())
	# As for Discord, nobody's friends see someone trying something
	if ServerAddress.origin == ServerAddress.LIVE: status.step(Time.get_ticks_msec())
	if _asked and not BrowserPage.is_covered:
		session.camp_calls.go_to(_asked)
		_asked = ""

func _exit_tree() -> void:
	WebPage.shows = Callable()
	line.close()
