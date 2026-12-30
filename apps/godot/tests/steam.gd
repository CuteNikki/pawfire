extends "res://tests/checks.gd"
# What Steam's version does with Steam, with one that's made up: tests/steam/made_up_steam.gd. Signing in needs a server: tests/steam_accounts.gd

const MadeUp := preload("res://tests/steam/made_up_steam.gd")
const Program := preload("res://game/net/steam/steam_program.gd")
const FOLDER := "user://test-steam"

func run() -> void:
	clear(FOLDER)
	without_steam()
	folders()
	await tickets()

func clear(folder: String) -> void:
	for inside in DirAccess.get_directories_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray(): clear(folder.path_join(inside))
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray(): DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)

func without_steam() -> void:
	is_equal([OS.has_feature("steam"), ClassDB.class_exists("Steam")], [false, false], "only Steam's version has any of it")
	var steam := MadeUp.new()
	steam.is_there = false
	var program := Program.new(steam)
	is_equal([program.line.is_open(), program.folder(FOLDER)], [false, Storage.USUAL], "without Steam, the game goes on with the usual folder")
	program.line.step()
	program.line.tell({ "status": "?" })
	is_equal([program.line.player(), program.line.is_big(), program.line.show_page("https://pawfire.xyz"), steam.tellings], ["", false, false, 0], "and nothing is asked or told")
	program.free()
	steam.free()

func folders() -> void:
	var usual := Storage.new(FOLDER.path_join("usual"))
	usual.write(Storage.GUEST, { name = "Ada" })
	usual.write(Storage.COOKIES, { a = "secret" })
	usual.write(Storage.COUNTER, { id = "one" })
	var ids: Array[int] = [76561190000000001, 76561190000000002]
	for i in 2:
		var steam := MadeUp.new()
		steam.id = ids[i]
		var program := Program.new(steam)
		is_equal(steam.app, JSON.parse_string(FileAccess.get_file_as_string("res://tools/steam/app.json")).app, "says which app it is")
		var own := program.folder(FOLDER.path_join("all"), usual.folder)
		is_equal(own, FOLDER.path_join("all").path_join(str(ids[i])), "a folder for each player")
		var saved := Storage.new(own)
		is_equal([saved.read_part(Storage.GUEST).get("name"), saved.read_part(Storage.COOKIES).get("a"), saved.read_part(Storage.COUNTER).is_empty()], ["Ada", "secret", true] if i == 0 else [null, null, true], "the first one goes on with what was there, player %d" % (i + 1))
		if i == 0 and OS.get_name() == "Linux": is_equal(FileAccess.get_unix_permissions(saved.path_of(Storage.COOKIES)), Storage.ONLY_ME, "readable by nobody else")
		saved.write(Storage.GUEST, { name = "Player %d" % i })
		is_equal([program.folder(FOLDER.path_join("all"), usual.folder), Storage.new(own).read_part(Storage.GUEST).name], [own, "Player %d" % i], "which is only copied once")
		program.free()
		steam.free()
	is_equal(usual.read_part(Storage.GUEST).name, "Ada", "and the usual one stays as it was")
	clear(FOLDER)

func tickets() -> void:
	var steam := MadeUp.new()
	var program := Program.new(steam)
	root.add_child(program)
	var ticket: Dictionary = await program.line.ticket()
	is_equal(ticket.words, str(steam.id).to_utf8_buffer().hex_encode(), "a ticket, without what's only room in it")
	is_equal(steam.open_tickets.size(), 1, "good until the server has seen it")
	program.line.cancel_ticket(ticket.number)
	is_equal(steam.open_tickets.size(), 0, "and not after that")
	steam.gives_tickets = false
	is_equal([await program.line.ticket(), steam.open_tickets.size()], [{}, 0], "Steam gives out none")
	steam.steam_shutdown.emit()
	is_equal([program.line.is_open(), await program.line.ticket()], [false, {}], "Steam was closed, and the game goes on")
	program.free()
	steam.free()
