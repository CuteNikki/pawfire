extends "res://tests/checks.gd"
# Whole board games, move by move, against Pawfire's (tools/compare/games.ts)

func run() -> void:
	var wanted: Dictionary = expected("games")
	for played: Dictionary in wanted.matches: replay(played)
	for one: Dictionary in wanted.counts: is_equal(count(one.position, one.depth), one.count, "ways from %s" % one.position.cells)
	is_equal(BoardMatch.new("chess").play({ from = 0, to = 63 }), false, "a move that isn't allowed")
	var slowest := 0
	for played: Dictionary in wanted.matches:
		var began := Time.get_ticks_usec()
		BoardMatch.new(played.game, played.steps.map(func(step: Dictionary) -> Dictionary: return step.move))
		slowest = maxi(slowest, Time.get_ticks_usec() - began)
	print("catching up with the longest match takes %.1f ms" % (slowest / 1000.0))

func replay(played: Dictionary) -> void:
	var game := BoardMatch.new(played.game)
	for step: Dictionary in played.steps:
		is_equal(game.options.map(func(move: Dictionary) -> Array: return [move.from, move.to, move.get("into")]), step.options, "%s: what can be done in %s" % [played.game, game.position])
		is_true(game.play(step.move), "%s: %s" % [played.game, step.move])
		var position: Dictionary = step.position
		is_equal(game.position, position, "%s after %s" % [played.game, step.move])
		is_equal(game.rules.marked(game.position), step.marked, "%s: marked in %s" % [played.game, position.cells])
		var result: Variant = step.result
		is_equal(game.result, BoardRules.GOES_ON if result == null else (BoardRules.DRAW if result is String else result), "%s: result of %s" % [played.game, position])

func count(position: Dictionary, depth: int) -> int:
	if depth == 0: return 1
	var sum := 0
	var rules := BoardGames.rules_of("chess")
	for move in rules.moves(position): sum += count(rules.play(position, move), depth - 1)
	return sum
