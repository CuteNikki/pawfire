class_name Computer
extends Node
# How busy the computer is, for whoever wants to know how well the game runs. Only programs can tell, and most of it only on Linux:
# browsers don't let anyone see it, and Godot doesn't ask Windows. As long as one of these is there, `now` has the last second:
#   main: how much of one thread the game's own takes, from 0 to 1, threads: how many threads' work all of the game is
#   all: how busy the whole computer is, from 0 to 1, heat: how hot the processor is, in degrees
#   memory: what the game has in there, in MB
#   card: what NVIDIA's driver says about the graphics card, whoever uses it: { busy, heat, clock in MHz, power in W, memory in MB }
# Whatever nobody can say is left out.

const EVERY := 1000
# What Linux counts work in, for each second
const TICKS := 100.0
const KILOBYTE := 1024.0
# Chips that say how hot a processor is: AMD's and Intel's
const CHIPS: Array[String] = ["k10temp", "zenpower", "coretemp"]
const CHIP_FOLDER := "/sys/class/hwmon"
const NVIDIA: Dictionary[String, String] = { "Linux": "/usr/bin/nvidia-smi", "Windows": "C:/Windows/System32/nvidia-smi.exe" }
const ASKS: Array[String] = ["utilization.gpu", "temperature.gpu", "clocks.gr", "power.draw", "memory.used"]
const TELLS: Array[String] = ["busy", "heat", "clock", "power", "memory"]

static var now := {}

var _read_at := 0
var _before := {}
var _chip := ""
var _driver := {}
var _said := ""

static func can_tell() -> bool: return OS.get_name() in NVIDIA

func _init() -> void: process_mode = PROCESS_MODE_ALWAYS

func _enter_tree() -> void:
	now = {}
	if not can_tell(): return
	_before = work()
	_read_at = Time.get_ticks_msec()
	_chip = _find_chip()
	var program := NVIDIA[OS.get_name()]
	# One that stays and says it again every second, as starting it takes long
	if FileAccess.file_exists(program): _driver = OS.execute_with_pipe(program, ["--query-gpu=" + ",".join(ASKS), "--format=csv,noheader,nounits", "--id=0", "--loop-ms=%d" % EVERY], false)

func _exit_tree() -> void:
	if _driver: OS.kill(_driver.pid)
	_driver = {}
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
	var card := _ask_card()
	if card: found.card = card
	now = found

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

func _ask_card() -> Dictionary:
	if not _driver: return {}
	var bytes: PackedByteArray = _driver.stdio.get_buffer(4096)
	_said += bytes.get_string_from_ascii()
	var lines := _said.split("\n")
	if lines.size() < 2: return now.get("card", {})
	# Whatever comes after the last end of a line isn't all there yet
	_said = lines[-1]
	return card_of(lines[-2])

# What one line of it says. Some cards don't know all of it.
static func card_of(line: String) -> Dictionary:
	var found := {}
	var parts := line.split(",")
	if parts.size() != TELLS.size(): return found
	for i in TELLS.size(): if parts[i].strip_edges().is_valid_float(): found[TELLS[i]] = parts[i].to_float()
	if found.has("busy"): found.busy /= 100
	return found
