class_name Arguments
# What the game was started with, behind `--`: the only place that reads it, for all of it to go through `given`. tests/arguments.gd sees to
# that.
#
# Steam's version is started by others as well: a friend's invitation says what comes along when the player joins them, and a changed game can
# have Steam say anything there. So there's only what a player needs, and whatever else is for trying something is left out as if nobody had
# said it. Some of that would otherwise run code out of a file, or have the game write to one.

# In everything else, this is what decides. Boot loads it by its name, and only with Steam: an update could have another one of it.
const FEATURE := "steam"
# To a friend's camp: CampCalls
const CAMP := "^--camp=[A-Za-z0-9]{1,16}$"
# Another server only if it's on this computer, or someone could be led to sign in at a server of somebody else's: ServerAddress
const SERVER := "^--server=http://(localhost|127\\.0\\.0\\.1)(:\\d{1,5})?$"
# How the game starts its own helpers: start.gd, ShaderHelpers
const HELPS := "--prepares-shaders-for="
const HELPERS := "helpers"

static func given(all := OS.get_cmdline_user_args(), is_steams := OS.has_feature(FEATURE), own_folder := OS.get_user_data_dir()) -> PackedStringArray:
	if not is_steams: return all
	return PackedStringArray(Array(all).filter(_may_be_there.bind(own_folder)))

static func _may_be_there(argument: String, own_folder: String) -> bool:
	# Such a helper has its own user folder inside of that of the game that it's for, which nobody can say from outside
	if argument.begins_with(HELPS): return own_folder.begins_with(argument.trim_prefix(HELPS).path_join(HELPERS) + "/")
	return [CAMP, SERVER].any(func(allowed: String) -> bool: return RegEx.create_from_string(allowed).search(argument) != null)

# Whether Godot itself was told how large the window is, which it does by itself
static func has_size() -> bool: return "--resolution" in OS.get_cmdline_args()
