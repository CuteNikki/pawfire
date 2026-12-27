class_name UiInk
extends RefCounted
# How text looks in a box and everything in it, until something in there says otherwise

var size := 16.0
# How high a line is, in pixels
var line := 24.0
var weight := 400
var family := &"sans"
var color := Color.BLACK
var align := HORIZONTAL_ALIGNMENT_LEFT
var is_one_line := false
var breaks_anywhere := false
var is_tabular := false
var is_balanced := false
var tracking := 0.0
# How much larger the player wants it, where they can say so
var scale := 1.0
# How large icons are
var icon := 24.0
# How high lines are, next to the size of the text. Negative for pixels.
var ratio := 1.5

func font() -> FontVariation: return UiFonts.of(family, weight, is_tabular)

func with(style: UiStyle) -> UiInk:
	if not style.is_about_text: return self
	var next := UiInk.new()
	next.scale = Ui.text_scale if style.is_scaled else scale
	next.size = style.text_size * next.scale if style.text_size else size
	next.ratio = style.leading if style.leading else style.text_line if style.text_line else ratio
	next.line = next.size * next.ratio if next.ratio > 0 else -next.ratio
	next.weight = style.weight if style.weight else weight
	next.family = style.family if style.family else family
	next.color = style.ink if style.has_ink else color
	next.align = style.text_align as HorizontalAlignment if style.text_align >= 0 else align
	next.is_one_line = (is_one_line or style.is_one_line) and not style.is_wrapped
	next.breaks_anywhere = breaks_anywhere or style.breaks_anywhere
	next.is_tabular = is_tabular or style.is_tabular
	next.is_balanced = is_balanced or style.is_balanced
	next.tracking = style.tracking if style.tracking else tracking
	next.icon = style.icon if style.icon else icon
	return next
