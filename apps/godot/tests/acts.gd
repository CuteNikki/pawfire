extends "res://tests/checks.gd"
# What someone does stands above their head in a word, for as long as they do it, and only where that isn't plain to see

const FRAME := 1.0 / 60
const PLAIN: Array[StringName] = [&"dance", &"sit", &"lie", &"sleep", &"pat", &"hug", &"openArms", &"stretch"]

func run() -> void:
	var tag := NameTag.new("someone")
	root.add_child(tag)
	is_true(not tag.has_bubbles(), "there's nothing to begin with")
	tag.act("waves", 0.5)
	is_true(tag.has_bubbles(), "a word for it")
	tag.act("agrees", 1.0)
	for i in 40: tag.update(FRAME)
	is_equal(tag._action.kind if tag._action else &"", &"action", "the next one takes its place, for its own time")
	for i in 40: tag.update(FRAME)
	is_true(not tag.has_bubbles(), "gone once it's over")
	tag.act("waves", 5.0)
	tag.tell("Pufferfish! 28 cm", 5.0)
	tag.act("")
	is_true(tag._action == null and tag._remark != null, "only the word goes when they do something else")
	for slices: Array in [Wheels.SAY, Wheels.FEEL]: for slice: Array in slices:
		is_true(Avatar.ACTS.has(StringName(slice[0])), "a word for %s" % slice[1])
	for what in PLAIN: is_true(not Avatar.ACTS.has(what), "none for %s" % what)
	for what: StringName in Avatar.ACTS: is_true(Animal.EMOTE_SECONDS.has(what), "%s has an end" % what)
	tag.free()
