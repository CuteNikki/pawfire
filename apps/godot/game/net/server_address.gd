class_name ServerAddress
# Where the server is. In the browser it's the one the game itself comes from. The program knows its address, and another one can
# be given to it: -- --server=http://127.0.0.1:4000

const LIVE := "https://play.pawfire.xyz"
# The website about it, with the terms and the privacy policy
const SITE := "https://pawfire.xyz"
# For anything that isn't the finished game, so that nobody ends up in the real one while trying something
const TRYING := "http://localhost:3002"
const ARGUMENT := "--server="

# What Steam's version takes instead: a friend's invitation can have anything in it that the game is started with, and nobody may get
# someone to sign in at a server of theirs with it
const HERE := "^http://(localhost|127\\.0\\.0\\.1)(:\\d+)?$"

# Such as https://play.pawfire.xyz, without anything behind it
static var origin := find()

static func find() -> String:
	if OS.has_feature("web"): return JavaScriptBridge.get_interface("location").origin
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(ARGUMENT) and (not OS.has_feature("steam") or is_here(argument.trim_prefix(ARGUMENT))): return argument.trim_prefix(ARGUMENT)
	return LIVE if OS.has_feature("template_release") else TRYING

static func is_here(address: String) -> bool: return RegEx.create_from_string(HERE).search(address) != null

# For the game's connection
static func socket_of(from := origin) -> String: return from.replace("http", "ws") + "/ws"
