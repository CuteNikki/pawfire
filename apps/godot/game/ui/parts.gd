class_name Parts
# The pieces that all pages are made of: what shadcn's components are for Pawfire

const BUTTON := "flex width-fit shrink-0 items-center justify-center gap-2 rounded-md text-sm font-medium whitespace-nowrap transition focus-visible:ring-[3px] focus-visible:ring-ring/50 disabled:pointer-events-none disabled:opacity-50 icon-4"
const VARIANTS: Dictionary[StringName, String] = {
	&"default": "bg-primary text-primary-foreground hover:bg-primary/90",
	&"destructive": "bg-destructive-fill text-white hover:bg-destructive-fill/90 focus-visible:ring-destructive/20",
	&"outline": "border bg-background shadow-xs hover:bg-accent hover:text-accent-foreground focus-visible:border-ring",
	&"secondary": "bg-secondary text-secondary-foreground hover:bg-secondary/80",
	&"ghost": "hover:bg-accent hover:text-accent-foreground",
	&"link": "text-primary hover:underline",
}
# Without an icon in it, and with one
const SIZES: Dictionary[StringName, Array] = {
	&"default": ["h-9 px-4", "h-9 px-3"],
	&"xs": ["h-6 gap-1 px-2 text-xs icon-3", "h-6 gap-1 px-1.5 text-xs icon-3"],
	&"sm": ["h-8 gap-1.5 px-3", "h-8 gap-1.5 px-2.5"],
	&"lg": ["h-10 px-6", "h-10 px-4"],
	&"icon": ["size-9", "size-9"],
	&"icon-xs": ["size-6 icon-3", "size-6 icon-3"],
	&"icon-sm": ["size-8", "size-8"],
	&"icon-lg": ["size-10", "size-10"],
}

# A button. `set_on` may have `variant`, `size`, `classes`, `is_disabled`, `label` and whatever else a box has.
static func button(children: Variant, on_press: Callable, set_on := {}) -> Dictionary:
	var all := set_on.duplicate()
	var variant: StringName = all.get(&"variant", &"default")
	var size: StringName = all.get(&"size", &"default")
	var classes: String = all.get(&"classes", "")
	for own: StringName in [&"variant", &"size", &"classes"]: all.erase(own)
	all[&"on_press"] = on_press
	var has_icon := has_icon_in(children)
	return H.box(" ".join([BUTTON, VARIANTS[variant], SIZES[size][int(has_icon)], classes]), children, all)

static func has_icon_in(children: Variant) -> bool:
	if children is Dictionary: return children.type == UiIcon
	return children is Array and children.any(has_icon_in)

const SWITCH := "flex width-fit h-[1.15rem] w-8 shrink-0 items-center rounded-full border border-transparent shadow-xs transition focus-visible:border-ring focus-visible:ring-[3px] focus-visible:ring-ring/50 disabled:cursor-not-allowed disabled:opacity-50 on:bg-primary off:bg-input dark:off:bg-input/80"
const THUMB := "size-4 rounded-full bg-background transition-transform dark:on:bg-primary-foreground dark:off:bg-foreground on:translate-x-[14px]"

# On or off. `on_change` gets what it's turned to.
static func switch(is_on: bool, on_change: Callable, set_on := {}) -> Dictionary:
	var all := set_on.merged({ &"is_on": is_on, &"on_press": func() -> void: on_change.call(not is_on) })
	var classes: String = all.get(&"classes", "")
	all.erase(&"classes")
	return H.box(SWITCH + " " + classes, [H.box(THUMB, null, { &"is_on": is_on })], all)
