class_name NewYear
extends RefCounted
# Notices when a new year begins on the player's own clock, once, and only if the game was open before midnight

const EVERY := 1000.0
const MINUTE := 60000.0
var _year := 0
var _looks_at := 0.0

# `now` is in ms, on any clock that goes on, and `today` is the real moment
func begins(now: float, today := CampTime.calendar()) -> bool:
	if now < _looks_at: return false
	_looks_at = now + EVERY
	var date := CampTime.local_date(today)
	var is_new: bool = _year > 0 and date.year > _year and date.month == 1 and date.day == 1
	# A clock that's set back doesn't bring it twice
	_year = maxi(_year, date.year)
	return is_new

# How long ago midnight was, in ms, right after it: a whole minute in every time zone
static func since_midnight(today := CampTime.calendar()) -> float: return fposmod(today, MINUTE)
