class_name Boards
extends Node3D
# The boards and pieces on all tables of the island (boards.ts of Pawfire). The tables themselves, and their lanterns, are among
# everything else that stands there. Nothing is asked for here: `Session.tables` says what's going on.
#
# To use: `make(land)`, then `set_table` whenever something is different, and `update` once the camera is where it will be.
# `AtTable` has what the player does at one.

# A piece was put down: &"put", &"takes" or &"falls", as in Noises.piece
signal piece_moved(at: Vector3, how: StringName)

# From where on pieces are simpler, and can't be told apart at all, in metres, and how much closer someone has to be again
const FINE := 6.0
const SEEN := 34.0
const BACK := 0.5
# How far everything on a table is from its middle, in metres
const ROOM := 1.5

var land: Land
var views: Array[BoardView] = []
# What gives light here: nothing, as the lanterns of the tables are among the island's own
var lights: Array = []
var pieces := PieceSet.new()
var marks := BoardMarks.new()
var ghost := MeshInstance3D.new()

func make(its_land: Land) -> void:
	land = its_land
	pieces.reach = AABB()
	for prop in land.props:
		if prop.kind != &"table": continue
		var room := AABB(Vector3(prop.x, prop.y, prop.z), Vector3.ZERO).grow(ROOM)
		pieces.reach = pieces.reach.merge(room) if views else room
		var view := BoardView.new(prop, self, pieces)
		view.piece_moved.connect(piece_moved.emit)
		views.append(view)
	marks.custom_aabb = pieces.reach
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://game/boards/ghost.gdshader")
	ghost.material_override = glass
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.layers = Lamps.ONE_ROUND
	ghost.visible = false
	# Over what cells are marked with
	glass.render_priority = 1
	add_child(pieces)
	add_child(marks)
	add_child(ghost)

# What's going on at a table, as an entry of `Session.tables`: { state, match }. If there's one more move than before, the piece
# goes there from where it was, so this is all there is to call.
func set_table(at: int, table: Dictionary) -> void:
	if at < views.size(): views[at].set_table(table)

# Someone has moved a piece at that table, which `Session.tables` knows by then
func played(at: int, table: Dictionary) -> void: set_table(at, table)

# Whether the game there was over already, as far as `set_table` has heard
func has_ended(at: int) -> bool: return at < views.size() and views[at].is_known() and views[at].state.ended != null

# What someone hears of a game that ends there with the next `set_table`: &"won", &"over", or nothing if they don't play or got up
# themselves. Whoever stays when the other one gets up hasn't won much, and whoever was too slow has lost their seat by then.
func end_for(who: String, at: int, state: Dictionary) -> StringName:
	if not state.ended or at >= views.size() or has_ended(at): return &""
	var seat := views[at].seat_of(who)
	if seat < 0: return &""
	var has_won: bool = state.ended.winner != null and int(state.ended.winner) == seat
	if state.ended.how == "left": return &"over" if has_won else &""
	return &"won" if has_won else &"over"

# Calls it once the piece of the last move there is on the board, which may be right now
func once_landed(at: int, run: Callable) -> void:
	if views[at].is_landing(): views[at].landed.connect(run, CONNECT_ONE_SHOT)
	else: run.call()

# Where someone sits: { table, seat }, or empty
func seat_of(id: String) -> Dictionary:
	if not id: return {}
	for at in views.size():
		var seat := views[at].seat_of(id)
		if seat >= 0: return { table = at, seat = seat }
	return {}

# What someone who sits at a table looks at while they play, or null
func watched_by(id: String) -> Variant:
	for view in views: if view.play and id and view.seat_of(id) >= 0: return view.middle()
	return null

# `_dark` is there for lights
func update(seconds: float, camera: Camera3D, _dark := 0.0) -> void:
	var eyes := camera.global_position
	var has_new_marks := false
	for view in views:
		var far := view.root.origin.distance_to(eyes)
		var before := view.level()
		var level := BoardView.COARSE
		if far > SEEN - (BACK if before == BoardView.NOTHING else 0.0): level = BoardView.NOTHING
		elif far < FINE + (BACK if before == BoardView.FINE else 0.0): level = BoardView.FINE
		view.set_level(level)
		view.update(seconds)
		has_new_marks = has_new_marks or view.has_new_marks
	if has_new_marks: _show_marks()

func _show_marks() -> void:
	var all: Array[BoardMarks.Mark] = []
	ghost.visible = false
	for view in views:
		view.has_new_marks = false
		if view.level() == BoardView.NOTHING: continue
		all.append_array(view.marks)
		if view.would_put(): _show_ghost(view)
	marks.show_all(all)

# Where nothing is moved, but put there, that's what is seen under the cursor
func _show_ghost(view: BoardView) -> void:
	var letter := BoardRules.lettered("o", view.play.position.turn)
	ghost.mesh = pieces.shapes.shape(view.game, BoardSizes.shape_of(view.game, letter), true)
	ghost.material_override.set_shader_parameter("own", Paints.plain(BoardSizes.color_of(view.game, letter)))
	ghost.transform = view.board.translated_local(BoardSizes.spot_of(view.game, view.cursor))
	ghost.visible = true
