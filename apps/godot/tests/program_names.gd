extends "res://tests/checks.gd"
# What other programs are called

func run() -> void:
	var installed: Array[Dictionary] = [
		ProgramNames.read("firefox", ["[Desktop Entry]", "Name=Firefox", "Name[de]=Firefox-Browser", "Exec=/usr/lib/firefox/firefox %u", "[Desktop Action new]", "Name=New window", "Exec=other"]),
		ProgramNames.read("google-chrome", ["[Desktop Entry]", "Exec=/usr/bin/google-chrome-stable %U", "Name=Google Chrome"]),
		ProgramNames.read("discord", ["[Desktop Entry]", "Name=Discord", "Exec=\"/usr/bin/discord\" --url -- %u"]),
		ProgramNames.read("some game", ["[Desktop Entry]", "Name=Some game", "Exec=steam steam://rungameid/1"]),
		ProgramNames.read("steam", ["[Desktop Entry]", "Name=Steam", "Exec=/usr/bin/steam %U"]),
		ProgramNames.read("ab", ["[Desktop Entry]", "Name=Something", "Exec=something"]),
	]
	is_equal(ProgramNames.read("folder", ["[Desktop Entry]", "Name=Only a link"]), {}, "not a program")
	is_equal(ProgramNames.find("/usr/lib/firefox/firefox", installed), "Firefox", "by its command, without other things it can do")
	is_equal(ProgramNames.find("/opt/google/chrome/chrome", installed), "Google Chrome", "by its folder")
	is_equal(ProgramNames.find("/home/someone/.config/discord/app-1.0/Discord", installed), "Discord", "however it's written")
	is_equal(ProgramNames.find("/home/someone/.local/share/Steam/ubuntu12_32/steam", installed), "Steam", "not as one of the games it starts")
	is_equal(ProgramNames.read("links", ["[Desktop Entry]", "Name=For links", "Exec=firefox %u", "NoDisplay=true"]), {}, "one that nobody sees")
	is_equal(ProgramNames.find("Z:/games/ab/Racer-Win64-Shipping.exe", installed), "Racer-Win64-Shipping.exe", "a game that isn't installed like that")
	is_equal(ProgramNames.file_of(OS.get_process_id()).get_file(), OS.get_executable_path().get_file(), "a running program, with all of its name")
	is_equal(ProgramNames.file_of(9991862), "", "one that's gone")
