extends "res://tests/checks.gd"
# Whether the program only takes updates that are newer, fit, are signed and arrived whole, and gives up on those that don't work

const Updates := preload("res://boot/updates.gd")
const FOLDER := "user://updates-test"
const NEEDS := "engine-1"
const FILE := "game.pck"
const BITS := 2048
const OWN := 100

var _key: CryptoKey
var _wrong_key: CryptoKey
var _game := PackedByteArray()
var _host := Node.new()

# Answers what's asked for by its path, as a server would
class Server extends Node:
	var files: Dictionary[String, PackedByteArray] = {}
	# How much of each it sends, as a share
	var share := 1.0
	var port := 0
	var _tcp := TCPServer.new()
	var _talks: Array[StreamPeerTCP] = []
	func _init() -> void:
		_tcp.listen(0, "127.0.0.1")
		port = _tcp.get_local_port()
	func _process(_seconds: float) -> void:
		if _tcp.is_connection_available(): _talks.append(_tcp.take_connection())
		for talk in _talks:
			talk.poll()
			if talk.get_status() != StreamPeerTCP.STATUS_CONNECTED or talk.get_available_bytes() <= 0: continue
			var file := files.get(talk.get_utf8_string(talk.get_available_bytes()).get_slice(" ", 1).trim_prefix("/"), PackedByteArray()) as PackedByteArray
			talk.put_data(("HTTP/1.1 %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % ["200 OK" if file else "404 Not Found", file.size()]).to_ascii_buffer())
			if file: talk.put_data(file.slice(0, int(file.size() * share)))

func run() -> void:
	root.add_child(_host)
	var crypto := Crypto.new()
	_key = crypto.generate_rsa(BITS)
	_wrong_key = crypto.generate_rsa(BITS)
	_game = crypto.generate_random_bytes(300000)
	_clean()
	_reads()
	await _brings()
	await _gives_up()
	await _counts_on_a_full_disk()
	await _repairs()
	await _leaves_others_alone()
	_clean()

func _clean() -> void:
	if not DirAccess.dir_exists_absolute(FOLDER): return
	for file in DirAccess.get_files_at(FOLDER): DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)

func _make() -> Updates:
	var updates := Updates.new(_key.save_to_string(true))
	updates.folder = FOLDER
	updates.system = "linux"
	updates.own_build = OWN
	updates.needs = NEEDS
	return updates

static func _hash(of: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(of)
	return context.finish()

func _list(build: int, needs := NEEDS, key := _key, system := "linux") -> PackedByteArray:
	var said := JSON.stringify({ build = build, needs = needs, files = { system: { file = FILE, size = _game.size(), hash = _hash(_game).hex_encode() } } }).to_utf8_buffer()
	return (Marshalls.raw_to_base64(Crypto.new().sign(HashingContext.HASH_SHA256, _hash(said), key)) + "\n").to_ascii_buffer() + said

func _reads() -> void:
	var updates := _make()
	var version := updates.read(_list(101))
	is_true(version != null and version.build == 101 and version.file == FILE and version.size == _game.size(), "a signed list says what there is")
	is_true(updates.read(_list(101, NEEDS, _wrong_key)) == null, "nobody else can sign one")
	var changed := _list(101)
	changed[changed.size() - 3] ^= 1
	is_true(updates.read(changed) == null, "a list that was changed is no good")
	is_true(updates.read("nonsense".to_utf8_buffer()) == null and updates.read(PackedByteArray()) == null and updates.read("\n{}".to_utf8_buffer()) == null, "neither is anything else")
	is_true(updates.read(_list(101, NEEDS, _key, "windows")) == null, "nor one without this system")
	is_true(not updates.fits(updates.read(_list(101, "engine-2"))), "one for another engine doesn't fit")
	is_true(Updates.new().read(_list(101)) == null, "the real key isn't this one")

func _brings() -> void:
	var server := Server.new()
	_host.add_child(server)
	var updates := _make()
	updates.from = "http://127.0.0.1:%d/" % server.port
	is_true(await updates.newest(_host) == null, "without a list there's nothing new")
	server.files[Updates.LIST] = _list(101)
	var version := await updates.newest(_host)
	is_true(version != null and version.build == 101, "the list is read")
	is_true(updates.kept() == null, "nothing is here yet")
	is_true(not await updates.fetch(_host, version), "what isn't there can't be had")
	server.files[FILE] = _game.slice(1)
	is_true(not await updates.fetch(_host, version), "one that's too short is no good")
	server.files[FILE] = _game.duplicate()
	server.files[FILE][1000] ^= 1
	is_true(not await updates.fetch(_host, version), "neither is one that's something else")
	is_true(updates.kept() == null and DirAccess.get_files_at(FOLDER).is_empty(), "and nothing of them stays")
	server.files[FILE] = _game
	server.share = 0.5
	var stops := func() -> void: updates.is_stopped = true
	create_timer(0.3).timeout.connect(stops)
	is_true(not await updates.fetch(_host, version), "who doesn't want to wait doesn't have to")
	server.share = 1.0
	is_true(await updates.fetch(_host, version), "a right one arrives")
	is_equal(_open_files(), [], "and nobody has it open anymore, as Windows couldn't have renamed it")
	is_true(updates.loaded == _game.size(), "and it says how much of it is there")
	is_true(FileAccess.file_exists(updates.path_of(version) + Updates.STARTS + "0"), "with what its starts will be counted in")
	var kept := updates.kept()
	is_true(kept != null and kept.build == 101, "the next start finds it")
	updates.own_build = 101
	is_true(updates.kept() == null, "unless the program itself is as new")
	updates.own_build = OWN
	updates.needs = "engine-2"
	is_true(updates.kept() == null, "or another one")
	updates.needs = NEEDS
	server.files[Updates.LIST] = "x".repeat(Updates.LIST_MOST + 1).to_utf8_buffer()
	is_true(await updates.newest(_host) == null, "a list that never ends isn't read")
	server.queue_free()

# Which of the folder's files this process has open, as far as the system says
static func _open_files() -> Array[String]:
	const OPEN := "/proc/self/fd"
	var folder := DirAccess.open(OPEN)
	var all: Array[String] = []
	if folder: for name in folder.get_files():
		var path := folder.read_link(OPEN.path_join(name))
		if FOLDER.get_file() in path: all.append(path)
	return all

# As if it had come just now
func _put(updates: Updates, build: int) -> Updates.Version:
	var version := updates.read(_list(build))
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_write(updates.path_of(version), _game)
	_write(updates.path_of(version) + Updates.SIGNED, version.list)
	return version

static func _write(path: String, what: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(what)
	file.close()

# Puts back when that was last written, by days
static func _age(path: String, days: float) -> void:
	OS.execute("touch", ["-d", "%d seconds ago" % int(days * 86400), ProjectSettings.globalize_path(path)])

func _gives_up() -> void:
	_clean()
	var updates := _make()
	var older := _put(updates, 101)
	var version := _put(updates, 102)
	for i in Updates.TRIES:
		is_equal(updates.kept().build, 102, "it's tried %d times" % Updates.TRIES)
		# It's no real one, so that much fails, but what counts is noted before that
		await updates.use(_host, version)
	is_equal(updates.kept().build, 101, "and then no more, but the one before it is still there")
	await updates.use(_host, older)
	is_equal(updates.tries_of(version), Updates.TRIES, "which doesn't make it forget the other")
	updates.tidy(older)
	is_equal(updates.tries_of(version), Updates.TRIES, "and neither does tidying up, or it would come again and again")
	Engine.set_meta(ProgramStart.PACK, ProjectSettings.globalize_path(updates.path_of(older)))
	ProgramStart.works()
	Engine.remove_meta(ProgramStart.PACK)
	is_equal([updates.tries_of(older), updates.tries_of(version)], [0, Updates.TRIES], "the game takes back only its own count")
	is_equal(FileAccess.get_file_as_string(updates.path_of(older) + Updates.TRIED), "0", "and the note, which older programs go by")
	updates.own_build = 102
	is_true(updates.kept() == null, "a program that's as new as they are uses none")
	updates.own_build = OWN

# Nothing that's written to keeps what it had there, but files can still be renamed
func _counts_on_a_full_disk() -> void:
	_clean()
	var updates := _make()
	var version := _put(updates, 101)
	for i in Updates.TRIES:
		await updates.use(_host, version)
		_write(updates.path_of(version) + Updates.TRIED, PackedByteArray())
	is_true(updates.kept() == null, "it's given up even if the note about it was lost")
	# Older programs only have the note
	_clean()
	version = _put(updates, 101)
	_write(updates.path_of(version) + Updates.TRIED, "2".to_utf8_buffer())
	is_equal(updates.tries_of(version), 2, "what an older program has counted still counts")
	await updates.use(_host, version)
	is_equal(updates.tries_of(version), 3, "and goes on from there")
	if OS.get_name() == "Windows": return
	_clean()
	version = _put(updates, 101)
	OS.execute("chmod", ["555", ProjectSettings.globalize_path(FOLDER)])
	is_true(not await updates.use(_host, version), "one whose starts can't be counted isn't started")
	is_equal([Array(DirAccess.get_files_at(FOLDER)).size(), updates.kept().build], [2, 101], "and stays for when they can be")
	OS.execute("chmod", ["755", ProjectSettings.globalize_path(FOLDER)])
	await _starts_without_the_note(updates)

# What counts as a start has to be one
func _starts_without_the_note(updates: Updates) -> void:
	_clean()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var whole := _game
	_game = _empty_pack()
	var version := _put(updates, 101)
	var note := updates.path_of(version) + Updates.TRIED
	_write(note, "0".to_utf8_buffer())
	OS.execute("chmod", ["444", ProjectSettings.globalize_path(note)])
	is_true(await updates.use(_host, version), "one that works is started even if its note can't be written")
	_game = whole

static func _empty_pack() -> PackedByteArray:
	var path := FOLDER.path_join("made")
	var packer := PCKPacker.new()
	packer.pck_start(path)
	packer.flush()
	var pack := FileAccess.get_file_as_bytes(path)
	DirAccess.remove_absolute(path)
	return pack

func _repairs() -> void:
	_clean()
	var updates := _make()
	var version := _put(updates, 101)
	await updates.use(_host, version)
	is_true(updates.kept() != null, "one that didn't get to the menu once may again")
	var broken := _game.duplicate()
	broken[5000] ^= 1
	_write(updates.path_of(version), broken)
	is_true(not await updates.use(_host, version), "unless it isn't what came anymore")
	is_true(updates.kept() == null and updates.tries_of(version) == 0 and DirAccess.get_files_at(FOLDER).is_empty(), "then it goes, and may come again")

func _leaves_others_alone() -> void:
	_clean()
	var updates := _make()
	var versions: Array[Updates.Version] = []
	for build in [101, 102, 103, 104]: versions.append(_put(updates, build))
	for version in versions: await updates.use(_host, version)
	var theirs := FOLDER.path_join("105-%s.12.part" % FILE)
	_write(theirs, _game)
	updates.tidy(versions[3])
	var is_here := func(version: Updates.Version) -> bool: return FileAccess.file_exists(updates.path_of(version))
	is_true(versions.all(is_here) and FileAccess.file_exists(theirs), "what was started or came lately stays, as someone may still play with it")
	for version in versions: _age(updates.path_of(version) + Updates.TRIED, 2)
	_age(theirs, 2)
	updates.tidy(versions[3])
	is_equal(versions.map(is_here), [false, false, true, true], "after that, only the one before is kept")
	is_true(not FileAccess.file_exists(theirs), "and nothing that stopped halfway")
	updates.own_build = 104
	updates.tidy(null)
	is_equal(DirAccess.get_files_at(FOLDER).size(), 0, "all go once the program itself is as new")
