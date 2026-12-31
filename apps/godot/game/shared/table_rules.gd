class_name TableRules
# packages/shared/src/play/tables.ts. What's going on at a table is
#   game: the one that's played, or was played there last
#   seats: the ids of those who sit there, or null
#   first: which seat began
#   moves: what was played by now, or null while someone waits for another one
#   ended: { winner: a seat or null, how: "played", "gaveUp", "left" or "slow" }, or null while it goes on. Those who were slow
#       or left have lost.
#   until: until when whoever's turn it is has to move, on the server's clock in ms
#   wants: what each of them wants to play next, once it's over, or null

# The two sides of a table that people sit on
const SEATS: Array[int] = [0, 1]
# A table with a bench on two sides of it, in metres: half its width and depth, and how high it is, and where the benches are
const TABLE := { half = 0.46, depth = 0.42, height = 0.5, bench = { from = 0.58, to = 0.86, height = 0.24 } }
# How much room one needs all around, in metres
const TABLE_ROOM := 1.4
# Where they are around the fire on everyone's island: how far around it and how far away from it. Any game can be played at any
# of them, but there's a different one on each at first, to see what there is.
const TABLES: Array[Dictionary] = [
	{ game = "chess", turn = -0.66, away = 9.6 },
	{ game = "checkers", turn = 0.7, away = 9.6 },
	{ game = "connectFour", turn = 2.45, away = 9.6 },
	{ game = "ticTacToe", turn = -2.05, away = 9.6 },
]
# How far from a seat someone can be to sit down there, or before they have left it, in metres
const SEAT_REACH := 3.0
# How long someone can think about a move, in ms
const THINK_TIME := 180000.0

static func other_seat(seat: int) -> int: return 1 - seat

# Where someone sits on a table that stands at a spot and is turned by `rotation`, and which way they look, as
# { place: Vector3, yaw }
static func seat_at(table: Vector3, rotation: float, seat: int) -> Dictionary:
	var bench: Dictionary = TABLE.bench
	var across: float = (-1 if seat == 1 else 1) * (bench.from + bench.to) / 2
	return {
		place = table + Vector3(across * sin(rotation), bench.height, across * cos(rotation)),
		yaw = rotation + (0.0 if seat == 1 else PI),
	}

# A table with nobody at it
static func empty_table(game: String) -> Dictionary:
	return { game = game, seats = [null, null], first = 0, moves = null, ended = null, until = 0.0, wants = [null, null] }

# Which game is on a table before anyone has played there, by its prop's shape
static func first_game(shape: int) -> String: return BoardGames.GAMES[shape] if shape >= 0 and shape < BoardGames.GAMES.size() else BoardGames.GAMES[0]
