class_name Choreography
extends RefCounted
## Which moves a dance is made of, and when: the same for everyone who dances it, on every screen. Whoever dances anywhere has the same beat,
## as all phrases begin at the same moments on the server's clock.

var seed_: int
## When it began, on the server's clock in ms.
var since: float
var style := 0
var side := 1
## How far it is on the beat, in seconds, which is what moves go by.
var time := 0.0
## The same for the moment in which it began.
var _began := 0.0
var _takes := Takes.new()


func _init(dance_seed: int, dance_since: float) -> void:
	seed_ = dance_seed
	since = dance_since
	_began = beat_at(dance_since / 1000.0)


## How far a moment on the server's clock is into its phrase, both in seconds.
static func beat_at(moment: float) -> float: return fposmod(moment, Dances.PHRASE)


## The move that many seconds into the dance.
func at(seconds: float) -> void:
	time = _began + seconds
	# Another one only comes with a new phrase, when both feet are where they always are
	_takes.update(&"dance", seed_, floorf(time / Dances.PHRASE) * Dances.PHRASE, 0)
	# A dance whose number is that of a move has no others
	style = seed_ if seed_ < Dances.MOVES.size() else _takes.style
	# Nobody gets into the middle of a turn, which would have to be caught up with
	if time < Dances.PHRASE and _began > 0.0 and style in Dances.TURNS: style = Dances.INSTEAD
	side = _takes.side
