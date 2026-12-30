@abstract
class_name WorldPart
extends RefCounted
# One of the things that go on in the world, see `World`, which has all of them

var world: World
var session: Session:
	get: return world.session
var me: Avatar:
	get: return world.me
var player: Player:
	get: return world.player
var others: Dictionary[String, RemoteAvatar]:
	get: return world.others
var everyone: Dictionary:
	get: return world.everyone
var orbit: OrbitCamera:
	get: return world.orbit
var above: AboveWorld:
	get: return world.above
var table: AtTable:
	get: return world.table
var scene: IslandScene:
	get: return world.scene
var heaven: Heaven:
	get: return world.heaven
var noises: Noises:
	get: return world.noises
var causes: Causes:
	get: return world.causes

func _init(its_world: World) -> void: world = its_world
