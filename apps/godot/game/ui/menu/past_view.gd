class_name PastView
extends UiView
# What was done, the last things first, a part at a time: see CampHistory and StaffHistory for the two there are

# How often it looks for something new, in seconds
const REFRESH := 10.0
const PICTURE := 40.0

# { events, next: what to ask for the older ones with, or "" }, or empty until that's known
var _past := {}
var _has_failed := false
var _is_busy := false
# Which question the answers are for, as another one may be asked by the time they come
var _question := 0
# Whether nothing of what's there answers it
var _is_new_question := true

func mounted() -> void:
	watch(&"phase")
	watch_screen()

# --- What each of them has to say

# From the newest on, or on before what `next` was. Empty if that didn't work.
func _read(_before: String) -> Dictionary: return {}
# What an event looks like: see `entry`
func _entry(_event: Dictionary) -> Dictionary: return {}
func _about() -> Variant: return null
func _nothing() -> String: return ""
# On top of it
func _above() -> Variant: return null

# --- Reading it

func _ask_anew() -> void:
	_question += 1
	_is_new_question = true
	_look()

# What was read, with the newest again. Whatever is older than those stays.
static func with_newest(old: Dictionary, newest: Dictionary) -> Dictionary:
	if not old or not newest.events: return newest
	var last: String = newest.events[-1].id
	var at: int = old.events.find_custom(func(event: Dictionary) -> bool: return event.id == last)
	if at < 0 or at == old.events.size() - 1: return newest
	return { events = newest.events + old.events.slice(at + 1), next = old.next }

func _look() -> void:
	var question := _question
	var newest := await _read("")
	if question != _question: return
	var now := _past if not newest else newest if _is_new_question else with_newest(_past, newest)
	if newest: _is_new_question = false
	# Mostly there's nothing new, and there may be a lot of it
	if now == _past and _has_failed == newest.is_empty(): return
	_past = now
	_has_failed = newest.is_empty()
	rerender()

func _go_on() -> void:
	var question := _question
	_is_busy = true
	rerender()
	var older := await _read(_past.next)
	_is_busy = false
	_has_failed = older.is_empty()
	if older and question == _question: _past = { events = _past.events + older.events, next = older.next }
	rerender()

# --- Showing it

# Someone did something. `look` is null where nobody has a picture, `more` what's to know about it, and `edits` are as in CampTeam.
static func entry(by: String, look: Variant, at: float, what: String, edits: Array, more := "") -> Dictionary:
	var when := H.label(ModerationCalls.moment_of(at), &"Small")
	var lines := "\n".join(edits.map(func(one: Dictionary) -> String:
		var said := HistoryWords.edit(one).map(ChatLinesView.escaped)
		return "[b]%s:[/b] [color=#%s]%s >[/color] %s" % [said[0], Ui.color(&"muted-foreground").to_html(false), said[1], said[2]]))
	return Rows.inset(H.row([
		H.column(LookPicture.of(look, PICTURE)) if look != null else null,
		H.column([
			H.box(Rows.is_wide(), [People.name_of(by), when], 8 if Rows.is_wide() else 0),
			H.text(what),
			H.text(more, &"Muted") if more else null,
			H.of(RichTextLabel, { &"bbcode_enabled": true, &"fit_content": true, &"scroll_active": false, &"text": lines, &"mouse_filter": MOUSE_FILTER_IGNORE }) if lines else null,
		], 2, { &"size_flags_horizontal": H.FILL }),
	], 12))

func render() -> Variant:
	var rows: Array = [Rows.inset(H.panel(&"MutedBox", null, { &"custom_minimum_size": Vector2(0, PICTURE) }))]
	if _past: rows = _past.events.map(_entry) if _past.events else [People.nobody(_nothing())]
	return [H.column([
		_above(),
		_about(),
		H.text(OwnCamp.PROBLEM, &"Problem") if _has_failed and not UiState.the.is_lost() else null,
		Rows.group("", rows),
		H.button("Show older ones", &"Outline", _go_on, { &"icon": &"chevron-down", &"is_off": _is_busy, &"size_flags_horizontal": H.FILL }) if _past.get("next") else null,
	], 16), H.every(REFRESH, _look)]
