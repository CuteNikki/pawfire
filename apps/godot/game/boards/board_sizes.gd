class_name BoardSizes
# How big boards are and what they are played with (table.ts and pieces.ts of Pawfire), in metres

# How thick a board is that lies on a table, and how high pieces stand on it
const THICK := 0.022
const TOP: float = 0.5 + THICK
# How wide a cell of each game is
const CELLS := { ticTacToe = 0.18, connectFour = 0.092, checkers = 0.088, chess = 0.088 }
# What discs fall into: how thick it is, and how high its feet are
const RACK := { thick = 0.045, feet = 0.05 }
# Those of whoever begins, and those of the other one
const COLORS := {
	ticTacToe = [Color("#e2674a"), Color("#4f93a8")],
	connectFour = [Color("#e2674a"), Color("#f4c04a")],
	checkers = [Color("#f7e8c8"), Color("#6d3b45")],
	chess = [Color("#f7e8c8"), Color("#6d3b45")],
}

# Whether it's one that stands between the two
static func stands(game: String) -> bool: return game == "connectFour"

# The middle of a cell, where pieces stand, as whoever begins sees it
@warning_ignore("integer_division")
static func spot_of(game: String, cell: int) -> Vector3:
	var rules := BoardGames.rules_of(game)
	var size: float = CELLS[game]
	var row := cell / rules.columns
	var x := (cell % rules.columns - (rules.columns - 1) / 2.0) * size
	if stands(game): return Vector3(x, TableRules.TABLE.height + RACK.feet + (row + 0.5) * size, 0)
	return Vector3(x, TOP, ((rules.rows - 1) / 2.0 - row) * size)

# Which shape a piece has, by its letter: see BoardShapes
static func shape_of(game: String, letter: String) -> String:
	if game == "ticTacToe": return "ring" if BoardRules.side_of(letter) == 1 else "cross"
	return letter.to_lower()

static func color_of(game: String, letter: String) -> Color: return COLORS[game][BoardRules.side_of(letter)].srgb_to_linear()
