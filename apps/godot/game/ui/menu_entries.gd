class_name MenuEntries
# What there is to open in a menu, and what there is to know about it already

# For icons and titles to be in line, whatever kind of row they're in
const ROW := "group relative width-natural w-full min-w-0 justify-start gap-3 rounded-lg px-3 small:gap-1.5 small:px-2.5 small:max-[22rem]:gap-1 small:max-[22rem]:px-2"
# Around an icon, which stands out from a hovered row. Small menus have no room for a circle.
const ICON := "grid shrink-0 place-items-center overflow-hidden rounded-full bg-accent text-accent-foreground transition-colors group-hover:bg-card small:size-6 small:bg-transparent small:group-hover:bg-transparent"

# What most open the menu for
static func main(title: String, status: String, on_press: Callable, set_on := {}) -> Dictionary:
	return Parts.button([
		H.text("font-display text-xl leading-tight font-bold", title),
		H.text("max-w-full truncate leading-tight", status),
	], on_press, { &"classes": "h-16 w-full flex-col gap-0 rounded-lg px-4 small:h-13" }.merged(set_on, true))

# Something to open. `more` may have `asks`, for what waits for an answer, and the `action` whose key opens it too.
static func entry(icon: Dictionary, title: String, status: Variant, on_press: Callable, more := {}) -> Dictionary:
	return Parts.button([
		H.box(ICON + " size-10", icon),
		H.box("min-w-0 flex-1 leading-snug", [
			H.text("truncate text-base font-bold small:text-sm", title),
			H.text("h-5 truncate text-sm font-normal text-muted-foreground small:hidden", status if status != null else ""),
		]),
		H.box("size-2.5 rounded-full bg-primary small:absolute small:top-1.5 small:right-1.5") if more.get(&"asks", false) else null,
		KeyCap.menu(more.action) if more.has(&"action") else null,
		H.icon(&"chevron-right", "text-muted-foreground small:hidden"),
	], on_press, { &"variant": &"ghost", &"classes": ROW + " h-14 bg-muted text-left short:h-12 short:@lg:h-14 small:h-11 small:@lg:h-11 low:@lg:last:odd:col-span-full small:last:odd:col-span-full", &"mark": more.get(&"mark", &"") })

# Below the rest, for what isn't about the game
static func footer(children: Variant) -> Dictionary:
	return H.box("mt-auto grid gap-1 border-t pt-4 small:pt-2 sm:small:flex", children)

static func footer_entry(icon: Dictionary, title: String, on_press: Callable, more := {}) -> Dictionary:
	return Parts.button([
		H.box(ICON + " mx-1 size-8 small:mx-0", icon),
		H.text("min-w-0 flex-1 truncate text-left", title),
	], on_press, { &"variant": &"ghost", &"classes": ROW + " h-11 font-bold sm:small:w-auto", &"mark": more.get(&"mark", &"") })

static func count(number: int, one: String, many := "") -> String:
	return "%d %s" % [number, one if number == 1 else many if many else one + "s"]
