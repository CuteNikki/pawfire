class_name WayToTable
extends PlayerPart
# To a free seat at a table with a game on it, and what the player does there instead of walking. The rest is up to `AtTable`.

# A free seat to play at, for those who have nothing else to do
func find_seat() -> Dictionary:
	var is_occupied: bool = me.angler.phase or me.skewer.phase or player.has_plans() or player.water.is_out_of_depth() or player.flight.phase
	if not player.is_playing or is_occupied or not body.grounded or player.is_touching(): return {}
	return table.find_seat(body.place())

# Plays that at the table close by, or next at the one where they sit
func play_game(game: String) -> void:
	if table.sits:
		table.want(game)
		return
	var seat := find_seat()
	if seat: sit_down(seat, game)

# Walks to a seat and sits down there
func sit_down(free: Dictionary, game: String) -> void:
	if player.is_hidden:
		me.warn("Nobody can see me", Resting.NO_SEAT)
		return
	if Animal.is_lasting(player.emote_now()): player.stop_emote()
	player.stop_walking()
	player.leave_plans(false, false, true, true)
	me.thrower.stop()
	_go_on(table.way_to(free, body.place()), 0, free, game)

func _go_on(spots: Array, i: int, free: Dictionary, game: String) -> void:
	if i >= spots.size():
		player.resting.seat = {}
		player.halt()
		player.tell()
		session.sit_down(free.at, free.seat, game)
		return
	var spot: Vector2 = spots[i]
	var way: float = free.yaw
	if i + 1 < spots.size(): way = atan2(spots[i + 1].x - spot.x, spots[i + 1].y - spot.y)
	player.resting.seat = { x = spot.x, z = spot.y, yaw = way, left = Player.ERRAND_SECONDS, arrive = _go_on.bind(spots, i + 1, free, game) }

# On a bench at a table, or on the way onto it or off it
func stay(seconds: float) -> void:
	player.crouch.low = 0
	controls.take_sink()
	player.leave_plans()
	player.speed = 0.0
	var on_board := Pad.way_on_board()
	var kept := table.keep(body, player.yaw, seconds, controls.take_jump(), on_board if on_board else player.direction())
	player.yaw = kept.yaw
	if not body.grounded: me.animal.stop_looping()
	# The camera is behind them when they look up from the board
	if kept.arrived: orbit.yaw += angle_difference(orbit.yaw, player.yaw + PI)
	if table.is_settled and not player.emote_now(): player.act(&"sit")
