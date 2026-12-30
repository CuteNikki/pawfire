class_name ServerAddress
# Where the server is. In the browser it's the one the game itself comes from. The program knows its address, and another one can
# be given to it: -- --server=http://127.0.0.1:4000

const LIVE := "https://play.pawfire.xyz"
# The website about it, with the terms and the privacy policy
const SITE := "https://pawfire.xyz"
# For anything that isn't the finished game, so that nobody ends up in the real one while trying something
const TRYING := "http://localhost:3002"
const ARGUMENT := "--server="

# Such as https://play.pawfire.xyz, without anything behind it
static var origin := find()

static func find() -> String:
	if OS.has_feature("web"): return JavaScriptBridge.get_interface("location").origin
	for argument in OS.get_cmdline_user_args(): if argument.begins_with(ARGUMENT): return argument.trim_prefix(ARGUMENT)
	return LIVE if OS.has_feature("template_release") else TRYING

# For the game's connection
static func socket_of(from := origin) -> String: return from.replace("http", "ws") + "/ws"
