@abstract
class_name PlayerPart
extends RefCounted
# One of the things that the player's own character does, see `Player`, which has all of them

var world: World
# By way of the world, as two that keep each other would never be freed
var player: Player:
	get: return world.player
var session: Session:
	get: return world.session
var me: Avatar:
	get: return world.me
var orbit: OrbitCamera:
	get: return world.orbit
var controls: Controls:
	get: return world.controls
var table: AtTable:
	get: return world.table
var body: Body:
	get: return world.player.body

func _init(its_world: World) -> void: world = its_world
