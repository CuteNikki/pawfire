class_name Texts
# packages/shared/src/text.ts

# Control characters, and the marks that turn text around or can't be seen. An emoji's joiner is kept.
static var invisible := RegEx.create_from_string("(?!\\x{200d})[\\p{Cc}\\p{Cf}\\p{Zl}\\p{Zp}]")
static var gaps := RegEx.create_from_string("[\\s\\p{Zs}]+")

# One line of plain text, cut to `length` characters. Families of emojis stay together.
static func clean_text(text: String, length: int) -> String:
	var plain := gaps.sub(invisible.sub(text, " ", true), " ", true).strip_edges()
	return plain.left(length).strip_edges()

# A number the way JavaScript writes it: 40 and not 40.0, as all numbers from the server are floats
static func of_number(value: float) -> String: return str(int(value)) if floorf(value) == value else str(value)
