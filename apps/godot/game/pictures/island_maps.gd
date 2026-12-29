class_name IslandMaps
extends Node
# Maps of islands, each drawn once somebody wants to see it. The last ones are kept, for going back and forth between them.

const KEPT := 8

var _kept: Dictionary[String, IslandMap] = {}
var _waiting := {}
var _is_busy := false
# The season they were last drawn in: how much of each there was
var _drawn := SeasonLook.now
# What the island around the player is drawn with, by its land: { land, maps }
var around := {}

func picture_of(size: String, seed_number: int, then: Callable) -> Texture2D:
	var name := "%s %d" % [size, seed_number]
	if _kept.has(name): return _kept[name].get_texture()
	var waiting: Array = _waiting.get_or_add(name, [size, seed_number, []])[2]
	if not then in waiting: waiting.append(then)
	if not _is_busy: _work()
	return null

# While a season turns into the next, the one that somebody looks at turns along. All others are drawn again once it's there.
func _process(_seconds: float) -> void:
	if SeasonLook.now == _drawn: return
	if SeasonLook.now[SeasonLook.now.max_axis_index()] < 1.0:
		for name in _kept: _kept[name].turn_along()
		return
	_drawn = SeasonLook.now
	for name in _kept: _kept[name].draw_again()

# Whether someone looks at one so closely that it should be sharper. Those take a lot of memory.
func sharpen(size: String, seed_number: int, on: bool) -> void:
	var map: IslandMap = _kept.get("%s %d" % [size, seed_number])
	if map: map.sharpen(on)

func _work() -> void:
	_is_busy = true
	while _waiting:
		# The last one that was asked for, as nobody may be waiting for those before it anymore
		var name: String = _waiting.keys()[-1]
		var wanted: Array = _waiting[name]
		var land := Here.land
		if not land or String(land.size) != wanted[0] or land.seed != wanted[1]: land = await Land.found(StringName(wanted[0]), wanted[1])
		var map := IslandMap.new(land, around.maps if around.get("land") == land else null)
		add_child(map)
		await map.make()
		if _kept.size() >= KEPT:
			var oldest: String = _kept.keys()[0]
			_kept[oldest].queue_free()
			_kept.erase(oldest)
		_kept[name] = map
		for then: Callable in wanted[2]: if then.is_valid(): then.call()
		_waiting.erase(name)
	_is_busy = false
