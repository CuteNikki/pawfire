class_name Computer
extends Node
# How busy the computer is, for whoever wants to know how well the game runs. Only programs can tell, and most of it only on Linux:
# browsers don't let anyone see it, and Godot doesn't ask Windows. As long as one of these is there, `now` has the last second:
#   main: how much of one thread the game's own takes, from 0 to 1, threads: how many threads' work all of the game is
#   all: how busy the whole computer is, from 0 to 1, heat: how hot the processor is, in degrees
#   memory: how much RAM the game has, in MB, and with all programs: used, of `room`
#   card: what NVIDIA's driver says about the graphics card, whoever uses it: { busy, heat, clock in MHz, power in W, and memory
#     in MB, of `room` }
#   own: what the game has of it: { busy, memory }, on Linux
#   others: which other programs use it, and how much of it: { file: busy }, on Linux. See ProgramNames for what they are called.
# Whatever nobody can say is left out.

const EVERY := 1000
# What Linux counts work in, for each second
const TICKS := 100.0
const KILOBYTE := 1024.0
# Chips that say how hot a processor is: AMD's and Intel's
const CHIPS: Array[String] = ["k10temp", "zenpower", "coretemp"]
const CHIP_FOLDER := "/sys/class/hwmon"
const NVIDIA: Dictionary[String, String] = { "Linux": "/usr/bin/nvidia-smi", "Windows": "C:/Windows/System32/nvidia-smi.exe" }
const ASKS: Array[String] = ["utilization.gpu", "temperature.gpu", "clocks.gr", "power.draw", "memory.used", "memory.total"]
const TELLS: Array[String] = ["busy", "heat", "clock", "power", "memory", "room"]
# Where these are in a line about who uses it
const PLACES := { pid = 1, busy = 3, memory = 9 }

static var now := {}

var _read_at := 0
var _before := {}
var _chip := ""
# Programs that go on telling about the card, and about who uses it: { pid, stdio, said }, see OS.execute_with_pipe
var _driver := {}
var _users := {}

static func can_tell() -> bool: return OS.get_name() in NVIDIA

func _init() -> void: process_mode = PROCESS_MODE_ALWAYS

func _enter_tree() -> void:
	now = {}
	if not can_tell(): return
	_before = work()
	_read_at = Time.get_ticks_msec()
	_chip = _find_chip()
	var program := NVIDIA[OS.get_name()]
	if not FileAccess.file_exists(program): return
	# They stay and say it again every second, as starting them takes long
	_driver = OS.execute_with_pipe(program, ["--query-gpu=" + ",".join(ASKS), "--format=csv,noheader,nounits", "--id=0", "--loop-ms=%d" % EVERY], false)
	if OS.get_name() == "Linux": _users = OS.execute_with_pipe(program, ["pmon", "--select", "um", "--id", "0", "--delay", "1"], false)

func _exit_tree() -> void:
	for one: Dictionary in [_driver, _users]: if one: OS.kill(one.pid)
	_driver = {}
	_users = {}
	now = {}

func _process(_seconds: float) -> void:
	if Time.get_ticks_msec() - _read_at < EVERY or not can_tell(): return
	_read_at = Time.get_ticks_msec()
	var next := work()
	var found := between(_before, next)
	_before = next
	if _chip: found.heat = _first_line(_chip).to_float() / 1000
	var memory := memory_used()
	if memory: found.memory = memory
	found.merge(memory_of(_lines("/proc/meminfo")))
	var said := _news_of(_driver)
	var card: Dictionary = card_of(said[-1]) if said else now.get("card", {})
	if card: found.card = card
	var users := _news_of(_users)
	var own := own_of(users, OS.get_process_id())
	if not own: own = now.get("own", {})
	if own: found.own = own
	if _users: found.others = others_of(users, OS.get_process_id())
	now = found

# How much memory is built in, in GB, for as much as can be used, in MB: the system and the driver keep a bit of it for themselves
static func built_in(room: float) -> int:
	const GIGABYTE := 1024.0
	# There are no others than these from here on
	const EVEN := 12
	var whole := ceili(room / GIGABYTE)
	return whole if whole <= EVEN else ceili(whole / 4.0) * 4

# Without what's in the name of every one
static func short_name(name: String) -> String:
	var rest := RegEx.create_from_string("\\((R|TM)\\)| CPU\\b.*| @.*| \\S+-Core Processor.*| Processor$| with Radeon.*")
	return rest.sub(name, "", true).strip_edges()

# How much was worked since the computer was started: `main` and `game` in seconds, `busy` and `all` in what Linux counts them in
static func work() -> Dictionary:
	if OS.get_name() != "Linux": return {}
	var parts := _first_line("/proc/stat").split(" ", false).slice(1)
	var all := 0
	# The last two are in the first ones already
	for part in parts.slice(0, 8): all += part.to_int()
	return {
		at = Time.get_ticks_usec() / 1000000.0, main = _seconds_of("/proc/self/task/%d/stat" % OS.get_process_id()), game = _seconds_of("/proc/self/stat"),
		# But for doing nothing, and waiting for files
		busy = all - parts[3].to_int() - parts[4].to_int(), all = all,
	}

# { main, threads, all } between two of them
static func between(before: Dictionary, after: Dictionary) -> Dictionary:
	if not before or not after or after.at <= before.at: return {}
	var seconds: float = after.at - before.at
	return {
		main = clampf((after.main - before.main) / seconds, 0, 1), threads = (after.game - before.game) / seconds,
		all = float(after.busy - before.busy) / maxi(1, after.all - before.all),
	}

# In MB
static func memory_used() -> float:
	for line in _lines("/proc/self/status"): if line.begins_with("VmRSS:"): return line.trim_prefix("VmRSS:").strip_edges().to_float() / KILOBYTE
	return 0.0

# { used, room } in MB, from what Linux says about it
static func memory_of(lines: PackedStringArray) -> Dictionary:
	var says := {}
	for line in lines: says[line.get_slice(":", 0)] = line.get_slice(":", 1).strip_edges().to_float() / KILOBYTE
	# What's only kept in case someone needs it again is free, too
	return { used = says.MemTotal - says.MemAvailable, room = says.MemTotal } if says.has("MemTotal") and says.has("MemAvailable") else {}

# For how long something worked, in seconds. Its name comes first and may have spaces.
static func _seconds_of(file: String) -> float:
	var parts := _first_line(file).get_slice(")", 1).split(" ", false)
	return (parts[11].to_int() + parts[12].to_int()) / TICKS if parts.size() > 12 else 0.0

# These files have no length, so they can only be read line by line
static func _lines(name: String) -> PackedStringArray:
	var lines := PackedStringArray()
	if not FileAccess.file_exists(name): return lines
	var file := FileAccess.open(name, FileAccess.READ)
	while file and not file.eof_reached(): lines.append(file.get_line())
	return lines
static func _first_line(name: String) -> String:
	var file := FileAccess.open(name, FileAccess.READ) if FileAccess.file_exists(name) else null
	return file.get_line() if file else ""

static func _find_chip() -> String:
	if not DirAccess.dir_exists_absolute(CHIP_FOLDER): return ""
	for folder in DirAccess.get_directories_at(CHIP_FOLDER):
		var place := CHIP_FOLDER.path_join(folder)
		if _first_line(place.path_join("name")) in CHIPS: return place.path_join("temp1_input")
	return ""

# The lines that one of the programs has said since it was last asked
static func _news_of(teller: Dictionary) -> PackedStringArray:
	if not teller: return []
	var bytes: PackedByteArray = teller.stdio.get_buffer(16384)
	var lines := (teller.get("said", "") + bytes.get_string_from_ascii() as String).split("\n")
	# Whatever comes after the last end of a line isn't all there yet
	teller.said = lines[-1]
	return lines.slice(0, -1)

# What a program has of the card, from the newest of these lines about it. Above them, the names of what they tell.
static func own_of(lines: PackedStringArray, pid: int) -> Dictionary:
	var found := {}
	for line in lines:
		var parts := line.split(" ", false)
		if parts.size() <= PLACES.memory or parts[PLACES.pid] != str(pid) or not parts[PLACES.memory].is_valid_float(): continue
		# It says nothing about those that had nothing to do
		found = { busy = parts[PLACES.busy].to_float() / 100 if parts[PLACES.busy].is_valid_float() else 0.0, memory = parts[PLACES.memory].to_float() }
	return found

# The other programs that had it do something, by where they are
static func others_of(lines: PackedStringArray, pid: int) -> Dictionary:
	# There may be several lines about each, and some programs are several of these
	var each := {}
	var names := {}
	for line in lines:
		var parts := line.split(" ", false)
		if parts.size() <= PLACES.memory or parts[PLACES.pid] == str(pid) or not parts[PLACES.busy].is_valid_float() or not parts[PLACES.pid].is_valid_int(): continue
		var busy := parts[PLACES.busy].to_float() / 100
		if not busy: continue
		var other := parts[PLACES.pid].to_int()
		each[other] = maxf(each.get(other, 0.0), busy)
		# The driver only has the end of it
		names[other] = parts[-1]
	var found := {}
	for other: int in each:
		var file := ProgramNames.file_of(other)
		if not file: file = names[other]
		found[file] = found.get(file, 0.0) + each[other]
	return found

# All of several of these together, each number the average of those who know it. `is_whole` is for lists of all there are, where
# whatever is missing had nothing to do.
static func average(all: Array, is_whole := false) -> Dictionary:
	var found := {}
	for one: Dictionary in all: for part: String in one: if not part in found:
		var known := all.filter(func(other: Dictionary) -> bool: return part in other).map(func(other: Dictionary) -> Variant: return other[part])
		found[part] = average(known, part == "others") if known[0] is Dictionary else FrameSums.sum(known) / (all if is_whole else known).size()
	return found

# What one line of it says. Some cards don't know all of it.
static func card_of(line: String) -> Dictionary:
	var found := {}
	var parts := line.split(",")
	if parts.size() != TELLS.size(): return found
	for i in TELLS.size(): if parts[i].strip_edges().is_valid_float(): found[TELLS[i]] = parts[i].to_float()
	if found.has("busy"): found.busy /= 100
	return found
