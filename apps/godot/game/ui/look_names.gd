class_name LookNames
# What the options for a character are called, and their colors

const COATS := {
	&"snow": ["Snow", "#fbf6ee"], &"cream": ["Cream", "#f3dcb8"], &"honey": ["Honey", "#e5b36c"], &"ginger": ["Ginger", "#ea8f48"],
	&"rose": ["Rose", "#eeb0b4"], &"cinnamon": ["Cinnamon", "#b8693f"], &"cocoa": ["Cocoa", "#7b5142"], &"smoke": ["Smoke", "#a9adb8"],
	&"slate": ["Slate", "#6b7183"], &"midnight": ["Midnight", "#413d50"],
}
const EYES := {
	&"ink": ["Ink", "#4a3540"], &"amber": ["Amber", "#d98a2b"], &"leaf": ["Leaf", "#6a9f45"], &"sea": ["Sea", "#3f8fc4"],
	&"violet": ["Violet", "#8d6bc9"], &"berry": ["Berry", "#c4517a"],
}
const NOSES := {
	&"pink": ["Pink", "#e58a94"], &"coral": ["Coral", "#d9635c"], &"mauve": ["Mauve", "#a8708c"], &"cocoa": ["Cocoa", "#7a4a3c"],
	&"ink": ["Ink", "#3a2a33"],
}
const CLOTHS := {
	&"cherry": ["Cherry", "#d14b4b"], &"pumpkin": ["Pumpkin", "#e8833a"], &"sun": ["Sun", "#f2c14e"], &"pine": ["Pine", "#4f8a5b"],
	&"lagoon": ["Lagoon", "#4aa3a0"], &"denim": ["Denim", "#4d75b3"], &"plum": ["Plum", "#8a5a9e"], &"petal": ["Petal", "#ee9dae"],
	&"chalk": ["Chalk", "#f5efe4"], &"coal": ["Coal", "#46414b"],
}
const BLUSHES := { &"pink": ["Pink", "#f0696e"], &"peach": ["Peach", "#f58a4e"], &"berry": ["Berry", "#d14b86"], &"lilac": ["Lilac", "#a06fd0"] }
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
const WHISKERS := { &"none": "None", &"short": "Short", &"long": "Long", &"curly": "Curly", &"droopy": "Droopy", &"dots": "Dots" }
const EYE_SHAPES := { &"round": "Round", &"almond": "Almond", &"dreamy": "Dreamy", &"button": "Button", &"slit": "Kitty", &"sparkly": "Sparkly" }
const LASHES := { &"none": "None", &"short": "Short", &"long": "Long" }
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
