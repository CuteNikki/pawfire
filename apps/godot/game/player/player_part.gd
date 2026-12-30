@abstract
class_name PlayerPart
extends WorldPart
# One of the things that the player's own character does, see `Player`, which has all of them. They get at each other by way of the
# world, as two that keep each other would never be freed.

var controls: Controls:
	get: return world.controls
var body: Body:
	get: return world.player.body
