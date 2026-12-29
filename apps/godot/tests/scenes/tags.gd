extends Node2D
# Names and what floats above them, for pictures of all kinds of bubbles

const SAID := "I found a very good spot for fishing over at the pier, do you want to come along? There is even a lantern."

func _ready() -> void:
	var back := ColorRect.new()
	back.color = Color("#5a4034")
	back.size = get_viewport_rect().size
	add_child(back)
	var tags: Array[NameTag] = []
	for i in 8:
		var tag := NameTag.new("Player %d" % i)
		tag.position = Vector2(170 + i % 4 * 310, 330 + floori(i / 4.0) * 330)
		add_child(tag)
		tags.append(tag)
	tags[0].tell("No snow here", 99, &"warning")
	tags[1].tell("Pufferfish! 28 cm", 99)
	tags[2].tell("Pufferfish! 28 cm\nYour biggest one so far", 99)
	tags[3].tell("You can't reach this from here, so walk around the table first", 99, &"warning")
	tags[4].say([{ text = "psst", mention = false }], 99, &"whisper")
	tags[5].say([{ text = SAID, mention = false }], 99, &"whisper")
	tags[6].say([{ text = "Hello ", mention = false }, { text = "@Mochi", mention = true }], 99)
	tags[6].say([{ text = "Yes", mention = false }], 99, &"whisper")
	tags[7].say([{ text = SAID, mention = false }], 99)
	tags[7].tell("Marshmallow?", 99)
	tags[0].is_afk = true
	tags[2].say(Mentions.action("Player 2", "looks at the stars", []), 99)
	await get_tree().create_timer(0.5).timeout
	print("SHOT")
