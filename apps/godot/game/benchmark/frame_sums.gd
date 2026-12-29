class_name FrameSums
# What a list of frames from FrameProbe adds up to (benchmark/frames.ts). Times are in ms.

# A frame is a hitch if it takes this many times as long as usual, and at least so many ms longer
const HITCH_TIMES := 2.0
const HITCH_LONGER := 6.0
# Up to this share of a hitch, the game is not what it's from
const OWN := 0.5
# How many hitches are told about, and how many parts of each
const TOLD := 6
const TOLD_PARTS := 3
# Parts that take less than this aren't worth a word
const SMALL := 0.02
# Into how many parts a while is divided to see how it went over time
const PIECES := 60
const SECOND := 1000.0
const MEGABYTE := 1048576.0

static func sum(numbers: Array) -> float: return numbers.reduce(func(all: float, one: float) -> float: return all + one, 0.0)
static func mean(numbers: Array) -> float: return sum(numbers) / maxi(1, numbers.size())
static func middle(numbers: Array) -> float:
	var sorted := numbers.duplicate()
	sorted.sort()
	return sorted[sorted.size() >> 1] if sorted else 0.0

static func _all(frames: Array, part: String) -> Array: return frames.map(func(frame: Dictionary) -> float: return frame[part])

# How long a screen shows each picture for, going by frames that had nothing to do. Some browsers only tell whole ms.
static func refresh_of(gaps: Array) -> float:
	var usual := middle(gaps)
	return mean(gaps.filter(func(gap: float) -> bool: return gap > usual / 2 and gap < usual * 1.5))

# { name: microseconds } as [name, ms], the longest first
static func _largest(spent: Dictionary, frames := 1) -> Array:
	var parts := spent.keys().map(func(part: StringName) -> Array: return [String(part), spent[part] / SECOND / frames])
	parts = parts.filter(func(part: Array) -> bool: return part[1] >= SMALL)
	parts.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return parts

static func _describe_hitch(frame: Dictionary, before: Dictionary) -> Dictionary:
	return {
		at = frame.at, gap = frame.gap, scripts = frame.scripts, drawing = frame.drawing, most = _largest(frame.parts).slice(0, TOLD_PARTS),
		shaders = frame.get("shaders", false), sent = maxf(0.0, (frame.memory - before.memory) / MEGABYTE), made = maxi(0, int(frame.nodes - before.nodes)),
	}

# How long the slowest frame took in each part of the time, in ms. Where a frame goes on for longer than that, it's in all of them.
static func over_time(frames: Array[Dictionary], pieces := PIECES) -> PackedFloat32Array:
	var worst := PackedFloat32Array()
	if not frames: return worst
	worst.resize(pieces)
	var from: float = frames[0].at
	var each := maxf(0.001, (frames[-1].at + frames[-1].gap - from) / pieces)
	for frame in frames:
		var at: float = frame.at - from
		for piece in range(clampi(floori(at / each), 0, pieces - 1), clampi(ceili((at + frame.gap) / each), 1, pieces)): worst[piece] = maxf(worst[piece], frame.gap)
	return worst

# How a while went:
#   frames, fps, low: the frames a second if all took as long as the slowest hundredth
#   middle, slowest: how long the one in the middle and the worst one took
#   stays: [for how many pictures of the screen frames stayed, their share], which tells an even 45 from 60 and 30 mixed
#   scripts, drawing, card: what a frame takes on average, and parts: what the scripts do in it, the longest first
#   hitches: the worst ones in the order they came in, and hitch_count: how many there were in all
#   foreign: how many of those came from something else than the game, which was done long before, and away: how long the longest took
#   making: how many came while the graphics card had to make new shaders, as many can't draw anything meanwhile
#   calls, triangles, shadow_triangles, interface_calls, memory in MB
#   line: how it went over time, see `over_time`, and seconds: how long all of it was
# `refresh` is how long the screen shows each picture for.
static func of(frames: Array[Dictionary], refresh: float) -> Dictionary:
	var gaps := _all(frames, "gap")
	gaps.sort()
	gaps.reverse()
	var slow := gaps.slice(0, ceili(gaps.size() / 100.0))
	var usual := middle(gaps)
	var counts := {}
	for gap: float in gaps:
		var stays := maxi(1, roundi(gap / refresh))
		counts[stays] = counts.get(stays, 0) + 1
	var stays := counts.keys()
	stays.sort()
	var spent := {}
	var hitches: Array[Dictionary] = []
	var foreign := 0
	var making := 0
	var away := 0.0
	for i in frames.size():
		var frame := frames[i]
		for part: StringName in frame.parts: spent[part] = spent.get(part, 0) + frame.parts[part]
		if frame.gap <= usual * HITCH_TIMES or frame.gap <= usual + HITCH_LONGER: continue
		if frame.scripts + frame.drawing < frame.gap * OWN:
			if frame.get("shaders", false): making += 1
			else:
				foreign += 1
				away = maxf(away, frame.gap)
		hitches.append(_describe_hitch(frame, frames[maxi(0, i - 1)]))
	var worst := hitches.duplicate()
	worst.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.gap > b.gap)
	worst = worst.slice(0, TOLD)
	worst.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	var found := {
		frames = frames.size(), fps = SECOND / mean(gaps) if gaps else 0.0, low = SECOND / mean(slow) if slow else 0.0,
		middle = usual, slowest = gaps[0] if gaps else 0.0,
		stays = stays.map(func(one: int) -> Array: return [one, float(counts[one]) / gaps.size()]),
		parts = _largest(spent, maxi(1, frames.size())), hitches = worst, hitch_count = hitches.size(), foreign = foreign, making = making, away = away,
		line = over_time(frames), seconds = (frames[-1].at + frames[-1].gap - frames[0].at) / SECOND if frames else 0.0,
	}
	for part: String in ["scripts", "drawing", "card", "calls", "triangles", "shadow_triangles", "interface_calls", "memory"]: found[part] = mean(_all(frames, part))
	found.memory /= MEGABYTE
	return found
