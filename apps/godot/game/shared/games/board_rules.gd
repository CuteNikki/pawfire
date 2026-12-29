@abstract
class_name BoardRules
extends RefCounted
# packages/shared/src/games/board.ts: what makes a game. Cells are counted row by row, from the left of the one who begins.
#
# A position is
#   cells: a letter for every cell, row by row from the one who begins, whose pieces are capital letters
#   turn: whose it is, where the one who begins is 0 and the other one 1
#   chain: the piece that has to go on, in the middle of a turn, or null
#   castles: which castling is still possible, as letters: to the king's or the queen's side
#   skipped: the cell a pawn has just skipped, or null
#   quiet: how many moves nothing has happened that can't be undone
# where the last four are only in the games that need them. A move is { from: null for a new piece, to, into: what a pawn turns
# into, if it does }.

# What a pawn can turn into
const PROMOTIONS: Array[String] = ["q", "r", "b", "n"]
const EMPTY := "."
const FREE := 46
# Between a capital letter and the small one
const SMALL := 32
# How a game stands, if nobody has won: it goes on, or it's a draw. Otherwise it's the side that has won.
const GOES_ON := -1
const DRAW := 2
const NOBODY := -1

var columns: int
var rows: int
var start: Dictionary

# All that whoever's turn it is can do
@abstract func moves(position: Dictionary) -> Array[Dictionary]

# What it's like after one of those
@abstract func play(position: Dictionary, move: Dictionary) -> Dictionary

# The side that has won, DRAW or GOES_ON
@abstract func result(position: Dictionary) -> int

# The cells to look at: those that won, or a king in danger
func marked(_position: Dictionary) -> Array[int]: return []

static func other_side(side: int) -> int: return 1 - side

# Whose piece that is, or NOBODY's
static func side_of(piece: String) -> int:
	if piece == EMPTY or piece == "": return NOBODY
	return 0 if piece == piece.to_upper() else 1

# The same for a letter's number
static func side_at(piece: int) -> int:
	if piece == FREE: return NOBODY
	return 1 if piece >= SMALL * 3 else 0

# A piece as the letter for one side
static func lettered(piece: String, side: int) -> String: return piece.to_lower() if side == 1 else piece.to_upper()
