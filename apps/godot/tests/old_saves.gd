extends "res://tests/checks.gd"
# What browsers have kept from the first Pawfire: whoever played there finds their characters, catches and name here.
# `saved` is what it wrote into localStorage, and `reads` what it read out of that itself.

const FOLDER := "user://test-old-saves"
const NOBODY := "http://127.0.0.1:1"

func run() -> void:
	for one: Dictionary in kept("first-pawfire").guests:
		var item := func(key: String) -> Variant: return one.saved.get(key)
		var storage := _storage_with(one.saved)
		if one.reads: _finds_all(one, storage, item)
		else: _begins_anew(storage, item)
	_storage_with({})
	DirAccess.remove_absolute(FOLDER)

# The same text under the same name as in a browser, only in files
func _storage_with(saved: Dictionary) -> Storage:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	for file in DirAccess.get_files_at(FOLDER): DirAccess.remove_absolute(FOLDER.path_join(file))
	var storage := Storage.new(FOLDER)
	for key: String in saved:
		var file := FileAccess.open(storage.path_of(key), FileAccess.WRITE)
		file.store_string(saved[key])
		file.close()
	return storage

func _finds_all(one: Dictionary, storage: Storage, item: Callable) -> void:
	var was: Dictionary = one.reads
	# Whoever comes for the first time gets any character
	if was.guest.look == null: was.guest.look = storage.stranger
	var guest := storage.read_guest()
	for part: String in was.guest: is_equal(guest[part], was.guest[part], "%s: %s" % [one.about, part])
	is_equal(storage.read_account(), was.account if was.account else {}, "%s: account" % one.about)
	if was.counter: is_equal(storage.read_counter(), was.counter, "%s: what catches are counted under" % one.about)
	if was.browser: is_equal(storage.read_browser(), was.browser, "%s: the id of a guest" % one.about)
	is_equal(storage.read_island(), was.island if was.island else {}, "%s: island" % one.about)
	is_equal(VoiceCalls.parse_volumes(storage.read(Storage.VOLUMES)), was.volumes, "%s: how loud friends are" % one.about)
	is_equal(OldSettings.has_thrown(item), one.saved.has(OldSettings.LEARNED), "%s: has thrown a snowball" % one.about)
	var written := OldSettings.written(item)
	is_equal(written.size(), was.layout.size(), "%s: keys" % one.about)
	for code: String in was.layout: is_equal(written.get(OldSettings.key_of(code)), was.layout[code], "%s: what's on %s" % [one.about, code])
	_plays_on(one, storage)

# As the game itself begins with them
func _plays_on(one: Dictionary, storage: Storage) -> void:
	var was: Dictionary = one.reads
	var session := Session.new(storage, NOBODY)
	var mine: Dictionary = was.account.mine if was.account else was.guest
	is_equal(session.accounts.current(), mine, "%s: begins as them" % one.about)
	is_equal(session.volumes, was.volumes, "%s: hears friends as before" % one.about)
	if was.island: is_equal(session.island, was.island, "%s: sees the same island" % one.about)
	var camp: Dictionary = was.camp if was.camp else {}
	is_equal(session.camp_calls.read_target(), { code = camp.code, name = camp.name if camp.name else "" } if camp else {}, "%s: camp" % one.about)
	session.free()

func _begins_anew(storage: Storage, item: Callable) -> void:
	is_equal(storage.read_guest(), { name = "", look = storage.stranger, kept = [], catches = {} }, "someone new")
	is_equal(storage.read_account(), {}, "without an account")
	is_equal(storage.read_island(), {}, "or an island")
	is_equal(storage.read_counter().length(), Collection.COUNTER_LENGTH, "counts anew")
	is_true(Protocol.is_browser(storage.read_browser()), "with an id")
	is_equal(OldSettings.written(item), {}, "and an unknown keyboard")
