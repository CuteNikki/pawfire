class_name Storage
extends RefCounted
# What stays on this device. In the browser it's where Pawfire has always kept it, by the same names, so
# that nobody loses their character. The program has a file for each.

# What whoever plays without an account made theirs
const GUEST := "campfire:look"
# The account's save as this device last had it
const ACCOUNT := "campfire:account"
# What this device counts catches under
const COUNTER := "campfire:counter"
# What the server knows this device by
const BROWSER := "campfire:browser"
# The island that was last seen, for it to be there right away the next time
const ISLAND := "campfire:island"
# The camp to join next
const CAMP := "campfire:camp"
# How loud friends are
const VOLUMES := "campfire:volumes"
# The cookies of whoever is signed in, by the server they are for. Browsers have their own.
const COOKIES := "campfire:cookies"
# Nobody else on this computer gets to read what's saved: the cookies would let them in. On Windows, the folder is like that.
const ONLY_ME := FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER
const LETTERS := "0123456789abcdefghijklmnopqrstuvwxyz"
# The folder, where it's no other
const USUAL := "user://saved"

var folder: String
var local: JavaScriptObject
# What couldn't be written is only for this visit
var unwritten := {}
# Someone new gets a character that stays the same while the game is open: any of those to pick from, as they all look good
var stranger := _anyone()
var counter := new_counter()
var browser := Protocol.new_browser()

# Another folder is for tests, where two players are on the same device
func _init(its_folder := USUAL) -> void:
	folder = its_folder
	if OS.has_feature("web"): local = JavaScriptBridge.get_interface("localStorage")

static func _anyone() -> Dictionary:
	var of_one: Array = Presets.ALL[Presets.ALL.keys().pick_random()]
	return (of_one.pick_random().look as Dictionary).duplicate(true)

# Null if there's nothing, or something that can't be read
func read(key: String) -> Variant:
	if unwritten.has(key): return unwritten[key]
	var text := ""
	if local: text = str(local.getItem(key))
	elif FileAccess.file_exists(path_of(key)): text = FileAccess.get_file_as_string(path_of(key))
	if text in ["", "null", "<null>"]: return null
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null

func write(key: String, value: Variant) -> void:
	var text := JSON.stringify(value)
	if local:
		local.setItem(key, text)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	# A crash in the middle of it must not take the last save along
	var file := FileAccess.open(path_of(key) + ".new", FileAccess.WRITE)
	if file == null:
		unwritten[key] = value
		return
	FileAccess.set_unix_permissions(path_of(key) + ".new", ONLY_ME)
	file.store_string(text)
	file.close()
	DirAccess.rename_absolute(path_of(key) + ".new", path_of(key))

func erase(key: String) -> void:
	unwritten.erase(key)
	if local: local.removeItem(key)
	elif FileAccess.file_exists(path_of(key)): DirAccess.remove_absolute(path_of(key))

func path_of(key: String) -> String: return folder.path_join(key.get_slice(":", 1) + ".json")

func read_part(key: String) -> Dictionary:
	var saved: Variant = read(key)
	return saved if saved is Dictionary else {}

# A save, see Saves
func read_guest() -> Dictionary:
	var saved := read_part(GUEST)
	var look := Looks.parse_saved_look(saved.get("look"))
	var kept := []
	if saved.get("kept") is Array:
		for one: Variant in saved.kept: kept.append(Looks.parse_saved_look(one))
	# Whoever made a character before they could save any doesn't lose it to the first other one they try
	else: kept.append(look)
	return {
		name = saved.name if saved.get("name") is String else "",
		look = look if look else stranger,
		kept = kept.filter(func(one: Dictionary) -> bool: return not one.is_empty()).slice(0, Saves.KEPT_LOOKS),
		catches = Collection.parse_collection(saved.get("catches")),
	}

func write_guest(save: Dictionary) -> void: write(GUEST, save)

# { id, revision, base: the server's save this goes on from or null right after signing in for the first time, mine: what it is
# now, where whatever is different hasn't reached the server yet }. Empty without an account.
func read_account() -> Dictionary:
	var saved := read_part(ACCOUNT)
	var base := Saves.parse_save(saved.get("base"))
	var mine := Saves.parse_save(saved.get("mine"))
	if not saved.get("id") is String or not Checked.is_number(saved.get("revision")) or mine.is_empty(): return {}
	return { id = saved.id, revision = saved.revision, base = base if base else null, mine = mine }

func write_account(copy: Dictionary) -> void:
	if copy: write(ACCOUNT, copy)
	else: erase(ACCOUNT)

static func new_counter() -> String:
	var letters := ""
	for byte in Crypto.new().generate_random_bytes(Collection.COUNTER_LENGTH): letters += LETTERS[byte % LETTERS.length()]
	return letters

# Starts counting anew, as what was counted so far now belongs to someone else
func renew_counter() -> void:
	counter = new_counter()
	write(COUNTER, { counter = counter })

func read_counter() -> String:
	var saved: Variant = read_part(COUNTER).get("counter")
	if saved is String and saved.length() == Collection.COUNTER_LENGTH: counter = saved
	else: write(COUNTER, { counter = counter })
	return counter

# A random id that stays the same for this device. It's only good for keeping blocked guests out.
func read_browser() -> String:
	var saved: Variant = read_part(BROWSER).get("id")
	if Protocol.is_browser(saved): return saved
	write(BROWSER, { id = browser })
	return browser

# { size, seed }, or empty
func read_island() -> Dictionary:
	var saved := read_part(ISLAND)
	return { size = saved.size, seed = int(saved.seed) } if Camps.is_island_size(saved.get("size")) and Camps.is_land_seed(saved.get("seed")) else {}

func write_island(size: String, its_seed: int) -> void: write(ISLAND, { size = size, seed = its_seed })
