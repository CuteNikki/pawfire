class_name SentLines
# What the player sent before, to bring back into the field. Only in here for as long as the game runs: messages are nobody else's
# business, so none of it is saved or told to anyone.
#
# A line has its `text` and all that says whom it's for, see ChatTalk.sent, as whoever brings a whisper back would tell it to everyone
# otherwise.

const MOST := 50

# The newest one last
var _lines: Array[Dictionary] = []
# The same with what's being typed at its end, while the player goes through them. What they change stays changed until they are done.
var _walk: Array[Dictionary] = []
var _at := 0

func add(line: Dictionary) -> void:
	if _lines and _is_same(_lines[-1], line): _lines.pop_back()
	_lines.append(line)
	if _lines.size() > MOST: _lines.pop_front()
	if not is_walking(): return
	# If something is wrong with it, it's still in the field, and they go on from there
	if _at == _walk.size() - 1:
		end()
		return
	_walk = _lines + ([draft()] as Array[Dictionary])
	_at = _walk.size() - 2

# The last few different commands that did something about the camp or someone, the newest one first. Those that write to someone aren't
# among them, nor what `can_go` says no to.
func commands(most: int, can_go: Callable) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for i in range(_lines.size() - 1, -1, -1):
		if found.size() == most: break
		var line := _lines[i]
		var is_same := func(one: Dictionary) -> bool: return one.text.strip_edges().to_lower() == line.text.strip_edges().to_lower()
		if not line.has("to") and not found.any(is_same) and can_go.call(line): found.append(line)
	return found

func clear() -> void:
	_lines.clear()
	end()

func is_walking() -> bool: return not _walk.is_empty()

func end() -> void: _walk.clear()

# What was being typed before they went through the others
func draft() -> Dictionary: return _walk[-1]

# The line before or after the one in the field, which is `now`, or nothing if there's no other one. Those that can't go to whom they
# were for are left out.
func go(way: int, now: Dictionary, can_go: Callable) -> Dictionary:
	var is_new := not is_walking()
	if is_new:
		if way > 0: return {}
		_walk = _lines.duplicate()
		# One that went wrong is in the field already
		if _walk and _walk[-1].text == now.text: _walk.pop_back()
		_walk.append(now)
		_at = _walk.size() - 1
	elif _walk[_at].has("typed") or _walk[_at].text != now.text: _walk[_at] = now
	now.typed = true
	var next := _at + way
	while next >= 0 and next < _walk.size() and not _walk[next].has("typed") and not can_go.call(_walk[next]): next += way
	if next < 0 or next >= _walk.size():
		if is_new: end()
		return {}
	_at = next
	return _walk[_at]

# Everyone goes by another id at another camp
func keep_up(find: Callable) -> void:
	var found := {}
	for line in _lines + _walk:
		for part: String in ["to", "answers", "meant"]:
			var one: Variant = line.get(part)
			if not one or not one.has("id"): continue
			if not found.has(one): found[one] = find.call(one)
			# The line says their name as it was. Somebody else may have that by now.
			line[part] = found[one].merged({ name = one.name }, true) if part == "meant" else found[one]

static func _is_same(one: Dictionary, other: Dictionary) -> bool:
	if one.text != other.text or one.has("to") != other.has("to"): return false
	return not one.has("to") or one.is_party == other.is_party and (not one.to and not other.to or Circle.same_person(one.to, other.to))
