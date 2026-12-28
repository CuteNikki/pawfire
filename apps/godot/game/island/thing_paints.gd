class_name ThingPaints
extends RefCounted
# What everything made by hand is painted with: a material for where nobody is behind it, and one that has holes for the player

const FOLDER := "res://game/island/%s.gdshader"

class Pair:
	extends RefCounted
	var whole := ShaderMaterial.new()
	var clear := ShaderMaterial.new()

	func give(name: StringName, value: Variant) -> void:
		whole.set_shader_parameter(name, value)
		clear.set_shader_parameter(name, value)


var things := _pair("thing")
var tents := _pair("tent")
var signs := _pair("sign")
# How much each fire burns
var burning := PackedFloat32Array()
# Every shader so far, by its name. They stay, as one that comes back with its season would have to be made ready again.
static var _shaders: Dictionary[String, Shader] = {}


func _init() -> void:
	burning.resize(8)
	signs.give(&"letters", Signs.names().picture)


# On phones, how many real pixels there are in one that people can make out
func set_fineness(fineness: float) -> void:
	for pair: Pair in [things, tents, signs]: pair.give(&"fineness", fineness)


func set_burning(fire: int, burns: float) -> void:
	if fire >= burning.size() or burning[fire] == burns: return
	burning[fire] = burns
	things.whole.set_shader_parameter(&"burning", burning)


# One for what only stands there in a season, with its pictures
static func festive(shelf: ThingShelf) -> Pair:
	var pair := _pair("festive")
	if shelf.layers or shelf.pictures: pair.give(&"pictures", shelf.pictures)
	return pair


# One of the shaders in this folder
static func shader(name: String) -> Shader:
	if name not in _shaders: _shaders[name] = load(FOLDER % name)
	return _shaders[name]


static func _pair(name: String) -> Pair:
	var pair := Pair.new()
	pair.whole.shader = shader(name)
	pair.clear.shader = shader(name + "_clear")
	return pair
