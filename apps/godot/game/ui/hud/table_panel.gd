class_name TablePanel
extends UiView
# What goes on at the table the player sits at, and what they can do besides playing. Props: open(wheel)

const PIECES := { q = "Queen", r = "Rook", b = "Bishop", n = "Knight" }
# From when on it shows how much time is left for a move, in seconds
const HURRY := 30
# How long it asks whether they really want to give up, in seconds
const ASKED_FOR := 4.0
const TICK := 0.25
# How wide what's in it is, unless the screen has less room
const WIDTH := 440.0
const AROUND := 56.0
# What a button takes besides its words, with a key on it
const BUTTON := 64.0
# Between what goes on and the seconds next to it
const GAP := 4

var _is_asked := false
var _asked_at := 0
# Whom they play against, which still counts once that one has got up after a game
var _against := ""

func mounted() -> void:
	watch(&"board", &"players")
	watch_screen()
	watch_settings(&"keys")
	_follow(UiState.the.changed, func(name: StringName) -> void: if name == &"board" and not is_on(): _is_asked = false)

static func is_on() -> bool: return UiState.the.board.get("turn", "") != ""
static func is_between() -> bool: return not UiState.the.board.is_empty() and not is_on()

func give_up() -> void:
	if _is_asked: Ui.game.give_up()
	else: _forget_soon()
	_is_asked = not _is_asked
	rerender()

# Whoever doesn't answer goes on
func _forget_soon() -> void:
	var mine := Time.get_ticks_msec()
	_asked_at = mine
	await get_tree().create_timer(ASKED_FOR).timeout
	if _asked_at != mine: return
	_is_asked = false
	rerender()

# How many seconds are left for the move, once there aren't many, or below 0
static func _left() -> int:
	var until: Variant = UiState.the.board.get("until")
	if not is_on() or until == null: return -1
	var seconds := ceili((float(until) - Ui.game.now()) / 1000)
	return maxi(0, seconds) if seconds <= HURRY else -1

# What's going on, in a few words
static func describe(board: Dictionary, name: String, against := name) -> String:
	var game: String = BoardGames.GAME_NAMES[board.game]
	var who := against if against else "The other one"
	if board.outcome:
		var how: String = board.outcome.how
		if board.wants.theirs: return "%s wants to play %s" % [name if name else "The other one", "again" if board.wants.theirs == board.game else BoardGames.GAME_NAMES[board.wants.theirs].to_lower()]
		if board.outcome.result == "draw": return "It's a draw"
		if board.outcome.result == "won": return { played = "You won!", gaveUp = who + " gave up, you won", left = who + " left, you won", slow = who + " took too long, you won" }[how]
		return "You gave up" if how == "gaveUp" else who + " won"
	if not board.turn: return game + ": waiting for someone to join"
	# Short enough for the longest name on a narrow phone
	if board.other != null and not name: return who + " may come back"
	var danger := ", check!" if board.check else ""
	return ("Your turn" if board.turn == "mine" else name + "'s turn") + danger

static func _wide(words: String) -> float: return UiFonts.of(&"sans", 700).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.TEXT).x

static func _cut(name: String, most: int) -> String: return name if name.length() <= most else name.left(most).strip_edges() + "..."

# What `says` makes of as many letters of a name as fit into the room, so that the panel stays as wide as it is
static func fitting(says: Callable, room: float) -> String:
	for most in range(Protocol.MAX_NAME_LENGTH, 1, -1):
		var words: String = says.call(most)
		if _wide(words) <= room: return words
	return says.call(1)

# The key for it, or an icon where there is none
func _button(icon: StringName, words: String, does: Callable, action: StringName, which: StringName, kind := &"Soft", is_off := false) -> Dictionary:
	var on := StringName(kind.trim_prefix("Soft"))
	var key: Variant = KeyCap.action(action, which, on) if action else null
	return H.of(UiButton, { &"theme_type_variation": StringName(kind + "Key") if key else kind, &"focus_mode": FOCUS_NONE, &"least": Vector2(0, 32), &"is_off": is_off, &"accessibility_name": words },
		H.row([key if key else H.icon(icon, 16, KeyCap.COLORS[on][0]) if icon else null, H.label(words, &"Bold", { &"theme_override_colors/font_color": Ui.color(KeyCap.COLORS[on][0]) })], 6), { &"pressed": does })

func render() -> Variant:
	var board := UiState.the.board
	if not board: return null
	var other: Variant = board.other
	var name: String = UiState.the.players.get(other, {}).get("name", "") if other else ""
	if name and not board.outcome: _against = name
	var left := _left()
	var mine: Variant = board.wants.mine
	# What they'd play next, and whether they have said so already
	var next: String = board.wants.theirs if board.wants.theirs else mine if mine else board.game
	var is_waiting: bool = mine == next
	var room := minf(Ui.size.x - AROUND, WIDTH)
	# The seconds come later, and nothing should change for them
	var beside := _wide("%ds" % HURRY) + GAP if is_on() and board.get("until") != null else 0.0
	var buttons := []
	if board.get("promotes"): buttons = PIECES.keys().map(func(piece: String) -> Dictionary: return _button(&"", PIECES[piece], Ui.game.promote_pawn.bind(piece), &"", &"", &"SoftOn" if piece == board.promotes else &"Soft"))
	elif is_on(): buttons = [
		_button(&"eye" if board.get("looks", "board") == "board" else &"arrow-left", "Look around" if board.get("looks", "board") == "board" else "Back to the board", Ui.game.next_at_table, &"offer", &"west"),
		_button(&"flag", "Sure?" if _is_asked else "Give up", give_up, &"interact", &"north", &"SoftDanger" if _is_asked else &"Soft"),
	]
	else: buttons = [
		_button(Wheels.GAME_ICONS[next], fitting(func(most: int) -> String: return "Waiting for " + (_cut(name, most) if name else "them"), room - BUTTON) if is_waiting else "Play again" if next == board.game else "Play " + BoardGames.GAME_NAMES[next].to_lower(), Ui.game.next_at_table, &"offer", &"west", &"SoftOn", is_waiting) if board.outcome and other != null else null,
		_button(&"dices", "Other games", props.open.bind(&"games"), &"interact", &"north"),
		_button(&"person-standing", "Get up", Ui.game.jump if Ui.device == &"pad" else Ui.game.get_up, &"jump", &"south"),
	]
	return [H.panel(&"Table", H.column([
		H.row([
			H.label("What does your pawn become?" if board.get("promotes") else fitting(func(most: int) -> String: return describe(board, _cut(name, most), _cut(_against, most)), room - beside), &"Bold"),
			H.label("%ds" % left, &"Problem") if left >= 0 else null,
		], GAP, { &"alignment": BoxContainer.ALIGNMENT_CENTER }),
		H.of(HFlowContainer, { &"alignment": FlowContainer.ALIGNMENT_CENTER, &"theme_override_constants/h_separation": 8, &"theme_override_constants/v_separation": 8, &"custom_minimum_size": Vector2(room, 0) }, buttons),
	])), H.every(TICK, rerender) if is_on() and board.get("until") != null else null]
