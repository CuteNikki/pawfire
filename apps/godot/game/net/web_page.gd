class_name WebPage
# Opens pages of the website outside of the game

# Shows a page some other way and says whether it could: with Steam, its own browser on top of the game, where there may be no other to be
# seen. main.gd's part for Steam sets it.
static var shows: Callable

static func open(address: String) -> void: if not shows.is_valid() or not shows.call(address): OS.shell_open(address)
