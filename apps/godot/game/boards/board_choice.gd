class_name BoardChoice
extends RefCounted
# What someone at a table points at and has picked up there, with a mouse, a finger, keys or a stick (boards.ts of Pawfire). It
# only ever finds moves that are allowed.

var boards: Boards
# The id of whoever it is
var who: String
# The cells, or -1 for none
var cursor := -1
var picked := -1
# A pawn that got to the end, before it's clear what it becomes, or empty, and what that would be
var promoting := {}
var into := BoardRules.PROMOTIONS[0]
# Whether the last pick was somewhere they can't do anything, while the game goes on
var is_refused := false

func _init(its_boards: Boards, its_who := "") -> void:
	boards = its_boards
	who = its_who

# Whether pieces go from one cell to another in their game, rather than come from beside the board
func moves() -> bool:
	var view := _view()
	if not view or not view.play: return false
	for move in view.play.options: if move.from != null: return true
	return false

func holds() -> bool: return picked >= 0

# They point along a ray from the camera
func point(from: Vector3, way: Vector3) -> void:
	var view := _view()
	if view: _set_cursor(view.cell_at(from, way))

func point_at_nothing() -> void: _set_cursor(-1)

# The same with keys or a stick: one cell further, as seen from their seat
func steer(x: int, y: int) -> void:
	var found := boards.seat_of(who)
	var view := _view()
	if not found or not view.play: return
	if promoting:
		var next := BoardRules.PROMOTIONS.find(into) + x
		into = BoardRules.PROMOTIONS[clampi(next, 0, BoardRules.PROMOTIONS.size() - 1)]
		return
	var columns := view.play.rules.columns
	var rows := view.play.rules.rows
	var way := 1 if found.seat == int(view.state.first) else -1
	@warning_ignore("integer_division")
	if view.stands():
		var start := columns / 2 if cursor < 0 else cursor % columns + x * way
		var next := -1
		for move in view.play.options:
			var column := int(move.to) % columns
			if cursor >= 0 and (column - cursor % columns) * x * way <= 0: continue
			if next < 0 or absi(column - start) < absi(next % columns - start): next = move.to
		if next >= 0: _set_cursor(next)
		return
	@warning_ignore("integer_division")
	var from := cursor if cursor >= 0 else rows / 2 * columns + columns / 2 - x * way - y * way * columns
	var column := clampi(from % columns + x * way, 0, columns - 1)
	@warning_ignore("integer_division")
	var row := clampi(from / columns + y * way, 0, rows - 1)
	_set_cursor(row * columns + column)

# Picks up what's under the cursor, or puts it there. Returns the move once it's clear which one, or else nothing.
func pick(with_keys: bool) -> Dictionary:
	is_refused = false
	# Clicking somewhere else means neither of them
	if promoting and with_keys: return promote(into, true)
	var view := _view()
	if not _is_on() or cursor < 0:
		is_refused = cursor >= 0 and view and view.play and not view.is_over() and view.state.ended == null
		return {}
	var options := view.play.options.filter(func(move: Dictionary) -> bool: return move.to == cursor and _from(move) == picked)
	if options:
		picked = -1
		promoting = options[0] if options.size() > 1 else {}
		into = BoardRules.PROMOTIONS[0]
		# With keys, the next move starts where this one ended
		if not promoting and not with_keys: cursor = -1
		_show()
		return {} if promoting else options[0]
	var can_go := view.play.options.any(func(move: Dictionary) -> bool: return _from(move) == cursor)
	is_refused = not can_go and promoting.is_empty()
	promoting = {}
	picked = cursor if can_go and cursor != picked else -1
	_show()
	return {}

# What a pawn becomes, or "" to leave it where it was. Returns the move.
func promote(what: String, with_keys := false) -> Dictionary:
	var move := promoting
	promoting = {}
	if not with_keys: cursor = -1
	_show()
	return { from = move.from, to = move.to, into = what } if move and what else {}

# After something has changed at their table
func refresh() -> void:
	promoting = {}
	if not _is_on(): picked = -1
	var own := _view()
	if not own: cursor = -1
	elif own.stands() and cursor >= 0: _go_up(own)
	for view in boards.views: if view != own: view.show()
	_show()

# Where pieces fall into a column, the next one goes on top of the last
func _go_up(view: BoardView) -> void:
	if not _is_on(): return
	var column := cursor % int(view.play.rules.columns)
	cursor = -1
	for move in view.play.options: if int(move.to) % int(view.play.rules.columns) == column: cursor = move.to

func _view() -> BoardView:
	var found := boards.seat_of(who)
	return boards.views[found.table] if found else null

func _is_on() -> bool:
	var found := boards.seat_of(who)
	return found and boards.views[found.table].is_turn_of(found.seat)

static func _from(move: Dictionary) -> int: return -1 if move.from == null else int(move.from)

func _set_cursor(cell: int) -> void:
	if cell == cursor: return
	cursor = cell
	_show()

func _show() -> void:
	var view := _view()
	if not view: return
	if not _is_on():
		view.show()
		return
	var targets: Array[int] = []
	if promoting: targets.append(int(promoting.to))
	elif picked >= 0:
		for move in view.play.options: if _from(move) == picked and not int(move.to) in targets: targets.append(int(move.to))
	view.show(cursor, _from(promoting) if promoting else picked, targets)
