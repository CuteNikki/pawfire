extends Node
# The interface with example data, for pictures of its pages: -- --page=home --theme=dark

func _ready() -> void:
	var given := {}
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--") and "=" in argument: given[argument.get_slice("=", 0).trim_prefix("--")] = argument.substr(argument.find("=") + 1)
	Settings.change({ &"theme": StringName(given.get("theme", "light")) })
	var back := ColorRect.new()
	back.color = Color("#8fb08a")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var root := UiRoot.new()
	add_child(root)
	H.fill(root, [H.box(Place.PANEL + " " + Place.AROUND, [
		H.box("max-md:hidden", H.logo("mx-auto h-16 short:h-12 small:h-9")),
		H.box("@container flex flex-1 flex-col gap-4 small:gap-3", [
			MenuEntries.main("Play now", "Everyone's camp, 3 there now", func() -> void: print("play")),
			H.box("grid gap-2 low:@lg:grid-cols-2 small:grid-cols-2 small:max-[22rem]:gap-1.5 small:@lg:grid-cols-3", [
				MenuEntries.entry(H.icon(&"signpost"), "Camps", "3 camps to visit", func() -> void: print("camps")),
				MenuEntries.entry(H.icon(&"tent"), "Your camp", "Make one of your own", func() -> void: print("camps")),
				MenuEntries.entry(H.icon(&"users"), "Friends", "Play together", func() -> void: print("camps"), { &"asks": true }),
				MenuEntries.entry(H.icon(&"headset"), "Party", "Create or join one", func() -> void: print("camps")),
				MenuEntries.entry(H.icon(&"cat"), "Character", "Shot, Cat", func() -> void: print("camps")),
				MenuEntries.entry(H.icon(&"fish"), "Catches", "0 of 30 found", func() -> void: print("camps")),
				MenuEntries.entry(H.icon(&"settings"), "Settings", "Graphics and controls", func() -> void: print("camps")),
			]),
			MenuEntries.footer([MenuEntries.footer_entry(H.icon(&"log-in"), "Sign in with Discord", func() -> void: print("x"))]),
		]),
	])])
	await get_tree().create_timer(0.5).timeout
	print("SHOT")
