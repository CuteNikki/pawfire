class_name BoardMatch
extends RefCounted
# packages/shared/src/games/match.ts: one game from its beginning. The server and everyone who watches have the same one, by
# playing the same moves.

# The same position for the third time is a draw
const AGAIN := 3

var game: String
var rules: BoardRules
var position: Dictionary
var moves: Array[Dictionary] = []
# The side that has won, BoardRules.DRAW, or BoardRules.GOES_ON
var result := BoardRules.GOES_ON
# What can be done now
var options: Array[Dictionary] = []
var seen := {}

func _init(its_game: String, played: Array = []) -> void:
	game = its_game
	rules = BoardGames.rules_of(game)
	position = rules.start
	options = rules.moves(position)
	count()
	for move: Dictionary in played: play(move)

# Whether that was possible
func play(move: Dictionary) -> bool:
	if result != BoardRules.GOES_ON: return false
	for option in options:
		if not BoardGames.is_same_move(option, move): continue
		position = rules.play(position, option)
		moves.append(option)
		result = rules.result(position)
		if count() >= AGAIN and result == BoardRules.GOES_ON: result = BoardRules.DRAW
		options = rules.moves(position) if result == BoardRules.GOES_ON else ([] as Array[Dictionary])
		return true
	return false

func is_over() -> bool: return result != BoardRules.GOES_ON

# How often it has been like this
func count() -> int:
	# Where pieces only ever get more, nothing comes back
	if not position.has("quiet"): return 0
	var key := "%s %s %s %s %s" % [position.cells, position.turn, position.get("castles"), position.get("skipped"), position.get("chain")]
	seen[key] = seen.get(key, 0) + 1
	return seen[key]
