class_name WebPage
# Opens pages of the website outside of the game

# Shows a page some other way and says whether it could: with Steam, its own browser on top of the game, where there may be no other to be
# seen. main.gd's part for Steam sets it.
static var shows: Callable
# The same page isn't opened once more while someone goes on pressing the button for it, until there was none of that for so long, in ms
const PAUSE := 1000
static var _asked := ""
static var _asked_at := -PAUSE

static func open(address: String) -> void:
	var is_again := address == _asked and Time.get_ticks_msec() - _asked_at < PAUSE
	_asked = address
	_asked_at = Time.get_ticks_msec()
	if not is_again and (not shows.is_valid() or not shows.call(address)): OS.shell_open(address)
