extends SceneTree
# No word stands alone on the last line of a text: game/ui/base/even_lines.gd

const TEXTS: Array[String] = [
	"You're getting tired, swim back!", "Someone called a blizzard over the whole camp and it will take a while",
	"Biscuit has joined the camp", "That's as far as you can go here, the sea is too deep from there on",
]
var right := 0
var wrong := 0

func is_true(value: bool, what: String) -> void:
	if value: right += 1
	else:
		wrong += 1
		print("WRONG ", what)

func _initialize() -> void:
	await process_frame
	var font := UiFonts.of(&"sans", 700)
	is_true(font.has_char(EvenLines.UNBROKEN.unicode_at(0)), "the font has the space that keeps words together")
	for text in TEXTS:
		for most in range(90, 320, 10):
			var words := TextParagraph.new()
			words.add_string(text, font, 14)
			words.width = most
			var count := words.get_line_count()
			var lines_at := func(wide: float) -> int:
				words.width = wide
				return words.get_line_count()
			words.width = EvenLines.narrowest(most, lines_at)
			is_true(words.get_line_count() == count and words.width <= most, "as many lines as before: %s in %d" % [text, most])
			var kept := TextParagraph.new()
			kept.add_string(EvenLines.kept(text), font, 14)
			kept.width = most
			var last := kept.get_line_range(kept.get_line_count() - 1)
			is_true(kept.get_line_count() == 1 or last.y - last.x > text.length() - text.rfind(" "), "nothing alone: %s in %d" % [text, most])
	_fits_bubbles()
	for text: String in ["", "Hi", "Hi there", "One two three", "Ends with a space ", "A line\nand Donaudampfschifffahrt"]: is_true(EvenLines.kept(text) == text, "left as it is: " + text)
	print("even_lines.gd: %d right, %d wrong" % [right, wrong])
	quit(int(wrong > 0))

# Bubbles are as wide as their longest line, and that doesn't cost them another one
func _fits_bubbles() -> void:
	var tag := NameTag.new()
	for text: String in TEXTS + [InWater.TIRED_FIRST]:
		for kind: StringName in NameTag.COLORS:
			var bubble := tag._bubble([{ text = text, mention = false }], 1.0, kind)
			var count := bubble.words.get_line_count()
			bubble.words.width = NameTag.widest() - NameTag.BUBBLE_PAD.x * 2
			is_true(bubble.words.get_line_count() == count, "no more lines than there have to be: %s as %s" % [text, kind])
	tag.free()
