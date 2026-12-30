extends SceneTree
# Closes the window of a program that has only begun: -- MOMENT, with what happens as files in FOLDER, where only CLOSES may be at the end

const Updates := preload("res://boot/updates.gd")
const Tests := preload("res://tests/updates.gd")
const FOLDER := "user://ending-test"
const CLOSES := "closes"
const NEEDS := "engine-1"
const MOMENTS: Array[String] = ["at once", "looking", "asking", "downloading", "starting", "loading"]
const SIZE := 1_000_000

class Boot extends "res://boot/boot.gd":
	func _looks() -> bool: return true

# What the game has made but not put into the tree yet, which has to go too
class Part extends Node:
	var number: int
	func _init(its_number: int) -> void:
		number = its_number
		FileAccess.open(FOLDER.path_join("part %d is still there" % number), FileAccess.WRITE).close()
	func _notification(what: int) -> void: if what == NOTIFICATION_PREDELETE: DirAccess.remove_absolute(FOLDER.path_join("part %d is still there" % number))

class Halfway extends Node:
	var part := Part.new(1)
	var more: Array[Part] = [Part.new(2)]

var _key := Crypto.new().generate_rsa(2048)
var _moment := OS.get_cmdline_user_args()[0]
var _works := false

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	auto_accept_quit = false
	await process_frame
	if _moment == "loading": _loads()
	else: _boots()

func _close() -> void:
	_note(CLOSES)
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)

static func _note(what: String) -> void: FileAccess.open(FOLDER.path_join(what), FileAccess.WRITE).close()

func _boots() -> void:
	var game := Crypto.new().generate_random_bytes(SIZE)
	var file := { file = "game.pck", size = SIZE, hash = Tests._hash(game).hex_encode() }
	var said := JSON.stringify({ build = 101, needs = "another" if _moment == "asking" else NEEDS, files = { linux = file } }).to_utf8_buffer()
	var list := (Marshalls.raw_to_base64(Crypto.new().sign(HashingContext.HASH_SHA256, Tests._hash(said), _key)) + "\n").to_ascii_buffer() + said
	var server := Tests.Server.new()
	server.files[Updates.LIST] = list
	server.files["game.pck"] = game
	root.add_child(server)
	# Then it's never answered
	server.set_process(_moment != "looking")
	var boot := Boot.new()
	boot._updates = Updates.new(_key.save_to_string(true))
	boot._updates.folder = FOLDER
	boot._updates.system = "linux"
	boot._updates.needs = NEEDS
	boot._updates.from = "http://127.0.0.1:%d/" % server.port
	root.add_child(boot)
	current_scene = boot
	root.child_entered_tree.connect(func(_scene: Node) -> void: _note("went on"))
	match _moment:
		"looking": await create_timer(0.3).timeout
		"asking": while not boot._more: await process_frame
		"downloading":
			while not boot._buttons.get_child_count(): await process_frame
			# Before it's asked for the rest
			server.share = 0.5
			while boot._updates.loaded < SIZE / 4.0: await process_frame
		"starting": while boot._says != "Starting the game": await process_frame
	_close()

# What isn't in the tree itself, but needs the game with every frame, like the plans of animals
func _plans(scene: Node) -> void:
	while is_instance_valid(scene): await process_frame
	_note("goes on without the game")

# What another thread is at needs what's in the tree until it's done, like start.gd with the game
func _loads() -> void:
	var scene := Halfway.new()
	root.add_child(scene)
	scene.tree_exiting.connect(func() -> void: if _works: _note("was gone too early"))
	_plans(scene)
	Aside.run(func() -> void:
		_works = true
		OS.delay_msec(500)
		_works = false)
	await process_frame
	_note(CLOSES)
	Ending.begin(self)
