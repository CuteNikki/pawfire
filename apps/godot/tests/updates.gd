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
	_gives_up()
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
	is_true(updates.loaded == _game.size(), "and it says how much of it is there")
	var kept := updates.kept()
	is_true(kept != null and kept.build == 101, "the next start finds it")
	updates.own_build = 101
	is_true(updates.kept() == null, "unless the program itself is as new")
	updates.own_build = OWN
	updates.needs = "engine-2"
	is_true(updates.kept() == null, "or another one")
	server.queue_free()

func _gives_up() -> void:
	var updates := _make()
	var version := updates.kept()
	for i in Updates.TRIES:
		is_true(updates.kept() != null, "it's tried %d times" % Updates.TRIES)
		# It's no real one, so that much fails, but what counts is noted before that
		updates.use(version)
	is_true(updates.kept() == null, "and then no more")
	DirAccess.remove_absolute(FOLDER.path_join(Updates.TRIED))
	is_true(updates.kept() != null, "one that got to the menu is never given up on")
	is_equal(FOLDER.path_join(Updates.TRIED).replace("-test", ""), ProgramStart.TRIED, "the game takes away the same note")
	FileAccess.open(FOLDER.path_join("99-old.pck"), FileAccess.WRITE).close()
	updates.tidy(version)
	is_true(updates.kept() != null and not FileAccess.file_exists(FOLDER.path_join("99-old.pck")), "older ones go")
	updates.tidy(null)
	is_true(updates.kept() == null, "and all of them once none is used")
