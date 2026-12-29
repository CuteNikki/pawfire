class_name LookNames
# What the options for a character are called, with those colors that are only there to be picked

const COATS := {
	"snow": "Snow", "cream": "Cream", "honey": "Honey", "ginger": "Ginger", "rose": "Rose", "cinnamon": "Cinnamon", "cocoa": "Cocoa", "smoke": "Smoke", "slate": "Slate", "midnight": "Midnight",
	"#f4b183": "Apricot", "#99472f": "Rust", "#5b3a30": "Chestnut", "#25222c": "Raven", "#9cc3e0": "Sky", "#a9d8b8": "Mint", "#c3aede": "Lilac", "#f08bb4": "Bubblegum", "#f5e08a": "Lemon",
}
const EYES := {
	"ink": "Ink", "amber": "Amber", "leaf": "Leaf", "sea": "Sea", "violet": "Violet", "berry": "Berry",
	"#e9b93c": "Gold", "#b55a34": "Copper", "#8c7a3a": "Hazel", "#2f8f6b": "Emerald", "#62c2a4": "Mint", "#6db7ea": "Sky", "#35508f": "Navy", "#b49be8": "Lavender", "#ec7fa5": "Rose", "#c23b3f": "Ruby", "#7b4a35": "Cocoa", "#8f9bab": "Silver", "#26222b": "Night",
}
const NOSES := {
	"pink": "Pink", "coral": "Coral", "mauve": "Mauve", "cocoa": "Cocoa", "ink": "Ink",
	"#f0a987": "Peach", "#c4517a": "Berry", "#6b7183": "Slate", "#1f1a22": "Raven",
}
const CLOTHS := {
	"cherry": "Cherry", "pumpkin": "Pumpkin", "sun": "Sun", "pine": "Pine", "lagoon": "Lagoon", "denim": "Denim", "plum": "Plum", "petal": "Petal", "chalk": "Chalk", "coal": "Coal",
	"#7d2f3d": "Wine", "#a8553a": "Brick", "#a5c14a": "Lime", "#a6dcc0": "Mint", "#8fc3ea": "Sky", "#2e3f69": "Navy", "#b9a2dc": "Lavender", "#c8447c": "Berry", "#7a523f": "Cocoa",
}
const BLUSHES := {
	"pink": "Pink", "peach": "Peach", "berry": "Berry", "lilac": "Lilac",
	"#f7a3b5": "Rose", "#e0483f": "Red", "#f0b23c": "Gold", "#6cc5a1": "Mint", "#6bb3e6": "Sky",
}
const LIGHTS := { &"lantern": "Lantern", &"torch": "Torch" }
const SPECIES := {
	&"cat": "Cat", &"dog": "Dog", &"fox": "Fox", &"bunny": "Bunny", &"bear": "Bear", &"redPanda": "Red panda", &"raccoon": "Raccoon",
	&"monkey": "Monkey", &"mouse": "Mouse", &"otter": "Otter", &"deer": "Deer", &"sheep": "Sheep", &"axolotl": "Axolotl",
}
const PATTERNS := {
	&"plain": "Plain", &"socks": "Socks", &"tabby": "Tabby", &"flame": "Flame", &"patches": "Patches", &"points": "Points",
	&"mittens": "Mittens", &"mask": "Mask",
}
const CHEEKS := { &"none": "None", &"blush": "Blush", &"rosy": "Rosy", &"freckles": "Freckles", &"hearts": "Hearts", &"lines": "Lines" }
const WHISKERS := {
	&"none": "None", &"short": "Short", &"long": "Long", &"curly": "Curly", &"droopy": "Droopy", &"dots": "Dots", &"wide": "Wide", &"wavy": "Wavy",
	&"bent": "Bent", &"single": "Single", &"bushy": "Bushy", &"moustache": "Moustache", &"walrus": "Walrus",
}
const EYE_SHAPES := {
	&"round": "Round", &"almond": "Almond", &"dreamy": "Dreamy", &"button": "Button", &"slit": "Kitty", &"sparkly": "Sparkly",
	&"shiny": "Shiny", &"tilted": "Tilted", &"droopy": "Droopy", &"tired": "Tired", &"fierce": "Fierce", &"cartoon": "Cartoon",
	&"tiny": "Tiny", &"heart": "Hearts", &"star": "Stars", &"swirl": "Dizzy",
}
const LASHES := {
	&"none": "None", &"short": "Short", &"long": "Long", &"winged": "Winged", &"curled": "Curled", &"full": "Full", &"lower": "Lower", &"doll": "Doll",
}
const BROWS := {
	&"none": "None", &"dots": "Dots", &"lines": "Lines", &"thick": "Thick", &"bushy": "Bushy", &"arched": "Arched",
	&"worried": "Worried", &"cross": "Stern", &"raised": "Raised", &"notched": "Notched", &"wavy": "Wavy",
}
const MOUTHS := {
	&"cat": "Cat", &"smile": "Smile", &"fang": "Fang", &"smirk": "Smirk", &"tiny": "Tiny", &"tongue": "Tongue",
	&"fangs": "Fangs", &"grin": "Grin", &"underbite": "Underbite", &"blep": "Blep", &"wobbly": "Wobbly", &"pout": "Pout",
}
const NECKS := { &"none": "None", &"collar": "Collar", &"bandana": "Bandana", &"scarf": "Scarf", &"bow": "Bow tie" }
const HATS := {
	&"none": "None", &"beanie": "Beanie", &"santa": "Santa hat", &"straw": "Straw hat", &"flowers": "Flowers", &"frog": "Frog",
	&"mushroom": "Mushroom", &"party": "Party hat", &"crown": "Crown", &"witch": "Witch hat", &"antennae": "Antennae", &"sprout": "Sprout",
	&"ribbon": "Hair bow", &"tiara": "Tiara",
	&"bucket": "Bucket hat", &"headphones": "Headphones", &"earmuffs": "Earmuffs", &"chef": "Chef's hat",
}
# Those with fabric to print on
const PRINTED_HATS := [&"beanie", &"frog", &"bucket"]
const GLASSES := { &"none": "None", &"round": "Round", &"square": "Square", &"hearts": "Hearts", &"stars": "Stars", &"shades": "Shades" }
const FACES := {
	&"none": "None", &"sleepmask": "Sleep mask", &"foxmask": "Fox mask", &"eyepatch": "Eye patch", &"snorkel": "Snorkel", &"plaster": "Plaster", &"blossom": "Flower", &"bandit": "Hero mask",
}
const CLOTHES := {
	&"none": "None", &"shirt": "T-shirt", &"sweater": "Sweater", &"raincoat": "Raincoat", &"overalls": "Overalls",
	&"pinafore": "Dress", &"hoodie": "Hoodie", &"pyjamas": "Pajamas", &"vest": "Puffer vest", &"robe": "Festival robe", &"dragon": "Dragon onesie", &"sailor": "Sailor top", &"coat": "Winter coat",
}
const BACKS := { &"none": "None", &"backpack": "Backpack", &"wings": "Wings", &"cape": "Cape" }
# Those with something in the color of the print, whatever is printed on them
const MARKED := [&"beanie", &"santa", &"flowers", &"mushroom", &"party", &"crown", &"witch", &"antennae", &"ribbon", &"tiara", &"shirt", &"raincoat", &"overalls",
	&"bucket", &"headphones", &"earmuffs", &"pinafore", &"hoodie", &"pyjamas", &"vest", &"robe", &"dragon", &"sailor", &"coat", &"backpack", &"wings", &"cape",
]
const CLOTH_PATTERNS := { &"plain": "Plain", &"stripes": "Stripes", &"dots": "Dots" }
