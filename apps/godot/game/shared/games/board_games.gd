class_name BoardGames
# packages/shared/src/games/match.ts: the games there are to play at a table

const GAMES: Array[String] = ["ticTacToe", "connectFour", "checkers", "chess"]
const GAME_NAMES := { ticTacToe = "Tic-tac-toe", connectFour = "Connect four", checkers = "Checkers", chess = "Chess" }

static var rules := {
	ticTacToe = InARow.new(3, 3, 3, false),
	connectFour = InARow.new(7, 6, 4, true),
	checkers = Checkers.new(),
	chess = Chess.new(),
}

static func is_game(value: Variant) -> bool: return value is String and value in GAMES

static func rules_of(game: String) -> BoardRules: return rules[game]

# Also if one of them comes from the server, where numbers are floats
static func is_same_move(a: Dictionary, b: Dictionary) -> bool: return a.from == b.from and a.to == b.to and a.get("into") == b.get("into")
