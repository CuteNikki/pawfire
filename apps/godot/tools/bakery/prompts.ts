// bun tools/bakery/prompts.ts [folder of the unpacked pack]: what to press, as icons: the buttons of controllers, the mouse, the arrow
// keys and a finger from Kenney's Input Prompts (kenney.nl/assets/input-prompts, CC0), and what's drawn on keys from lucide. Written to
// made/ui/prompts.gd for the game, and to the website's lib/prompts.json.
//
// Only the pictures that are named below are in tools/bakery/prompts. For another controller, add it to `CONTROLLERS` and give the
// folder of the pack once, which copies what's missing.
import { mkdirSync, readdirSync, rmSync } from 'node:fs';
import { basename, dirname } from 'node:path';

const HERE = `${import.meta.dir}/prompts`;
const WEB = `${import.meta.dir}/../../../web/src/lib/prompts.json`;
const LUCIDE = `${import.meta.dir}/../node_modules/lucide-react/dist/esm/icons`;
/** Which controller has which numbers: SDL's list, as it is in the game's Godot. It's Valve's, and the one that Steam goes by. */
const KNOWN =
  'https://raw.githubusercontent.com/godotengine/godot/4.8-stable/thirdparty/sdl/joystick/controller_list.h';

const BUTTONS = [
  'left_stick',
  'right_stick',
  'south',
  'east',
  'west',
  'north',
  'l1',
  'r1',
  'l2',
  'r2',
  'left',
  'right',
  'up_down',
  'view',
  'menu',
] as const;
/** Its picture in the pack, `folder/file`, and what it's called. */
type Picture = readonly [file: string, name: string];
interface Controller {
  name: string;
  buttons: Record<(typeof BUTTONS)[number], Picture>;
  /** What it's called in SDL's list. */
  known?: string[];
  /** Vendor and product of those that aren't in there, or that it doesn't tell apart. The first controller with one gets it. */
  numbers?: string[];
  /** Everything else from who makes it. */
  vendor?: string;
  /** What's in its name, which goes by the order of the controllers, and is all in small letters. */
  names?: string;
  /** Steam's numbers for it: ESteamInputType. */
  steam?: number[];
}

const sticks = (file: string) =>
  ({ left_stick: [`${file}_l`, 'Left stick'], right_stick: [`${file}_r`, 'Right stick'] }) as const;
const directions = (file: string) =>
  ({
    left: [`${file}_left`, 'D-pad left'],
    right: [`${file}_right`, 'D-pad right'],
    up_down: [`${file}_vertical`, 'D-pad up and down'],
  }) as const;
const letters = (file: string, [south, east, west, north]: readonly string[] = ['A', 'B', 'X', 'Y']) => {
  const of = (letter = ''): Picture => [`${file}_${letter.toLowerCase()}`, letter];
  return { south: of(south), east: of(east), west: of(west), north: of(north) };
};
const shoulders = (file: string, [l1, r1, l2, r2] = ['L1', 'R1', 'L2', 'R2']) => {
  const of = (name = ''): Picture => [`${file}_${name.toLowerCase()}`, name];
  return { l1: of(l1), r1: of(r1), l2: of(l2), r2: of(r2) };
};

const XBOX = {
  ...sticks('Xbox Series/xbox_stick'),
  ...directions('Xbox Series/xbox_dpad'),
  ...letters('Xbox Series/xbox_button'),
  ...shoulders('Xbox Series/xbox', ['LB', 'RB', 'LT', 'RT']),
  view: ['Xbox Series/xbox_button_view', 'View'],
  menu: ['Xbox Series/xbox_button_menu', 'Menu'],
} as const;
const PLAYSTATION = {
  ...sticks('PlayStation Series/playstation_stick'),
  ...directions('PlayStation Series/playstation_dpad'),
  ...letters('PlayStation Series/playstation_button', ['Cross', 'Circle', 'Square', 'Triangle']),
  ...shoulders('PlayStation Series/playstation_trigger'),
} as const;
const nintendo = (folder: string, file: string) =>
  ({
    ...sticks(`${folder}/${file}_stick`),
    ...directions(`${folder}/${file}_dpad`),
    ...letters(`${folder}/${file}_button`, ['B', 'A', 'Y', 'X']),
    ...shoulders(`${folder}/${file}_button`, ['L', 'R', 'ZL', 'ZR']),
    view: [`${folder}/${file}_button_minus`, 'Minus'],
    menu: [`${folder}/${file}_button_plus`, 'Plus'],
  }) as const;
/** Half of a Switch's controllers, held sideways. What it doesn't have looks as it does on both together. */
const joyCon = (file: string, on: readonly string[], [view, menu]: readonly [Picture, Picture]) =>
  ({
    ...nintendo('Nintendo Switch', 'switch'),
    ...letters(file, on),
    // Without a letter, as it's the only one
    left_stick: ['Nintendo Gamecube/gamecube_stick', 'Stick'],
    l1: ['Nintendo Switch/switch_button_sl', 'SL'],
    r1: ['Nintendo Switch/switch_button_sr', 'SR'],
    view,
    menu,
  }) as const;
const MINUS = ['Nintendo Switch/switch_button_minus', 'Minus'] as const;
const PLUS = ['Nintendo Switch/switch_button_plus', 'Plus'] as const;
const DECK = {
  ...sticks('Steam Deck/steamdeck_stick'),
  ...directions('Steam Deck/steamdeck_dpad'),
  ...letters('Steam Deck/steamdeck_button'),
  ...shoulders('Steam Deck/steamdeck_button'),
  view: ['Steam Deck/steamdeck_button_view', 'View'],
  menu: ['Steam Deck/steamdeck_button_options', 'Menu'],
} as const;

/** What has buttons of its own among Nintendo's, by its name. */
const LEFT = 'left joy-con|joy-con.{0,3}\\(l\\)';
const RIGHT = 'right joy-con|joy-con.{0,3}\\(r\\)';
const OWN = `gamecube|${LEFT}|${RIGHT}`;

/** In the order of the setting, the first one for all that nobody knows. */
const CONTROLLERS: Record<string, Controller> = {
  xbox: { name: 'Xbox One, Series', buttons: XBOX, steam: [3, 15] },
  xbox_360: {
    name: 'Xbox 360',
    buttons: {
      ...XBOX,
      view: ['Xbox Series/xbox_button_back', 'Back'],
      menu: ['Xbox Series/xbox_button_start', 'Start'],
    },
    known: ['XBox360Controller'],
    // Chrome on Windows says that of every one that works like an Xbox one, whichever it is
    names: '^(?!.*xinput).*x-?box ?360',
    steam: [2],
  },
  playstation_5: {
    name: 'PlayStation 5',
    buttons: {
      ...PLAYSTATION,
      view: ['PlayStation Series/playstation5_button_create', 'Create'],
      menu: ['PlayStation Series/playstation5_button_options', 'Options'],
    },
    known: ['PS5Controller', 'PS5EdgeController'],
    vendor: '054c',
    names: 'dualsense|ps5|playstation(?!.{0,5}[34])',
    steam: [13],
  },
  playstation_4: {
    name: 'PlayStation 4',
    buttons: {
      ...PLAYSTATION,
      view: ['PlayStation Series/playstation4_button_share', 'Share'],
      menu: ['PlayStation Series/playstation4_button_options', 'Options'],
    },
    known: ['PS4Controller', 'XInputPS4Controller'],
    // The one for the PlayStation 4 calls itself nothing else
    names: 'ps4|playstation.{0,5}4|dualshock(?! ?3)|^wireless controller|sony interactive',
    steam: [5],
  },
  playstation_3: {
    name: 'PlayStation 3',
    buttons: {
      ...PLAYSTATION,
      view: ['PlayStation Series/playstation3_button_select', 'Select'],
      menu: ['PlayStation Series/playstation3_button_start', 'Start'],
    },
    known: ['PS3Controller'],
    names: 'ps3|playstation.{0,5}3|dualshock ?3|sixaxis',
    steam: [12],
  },
  switch_2: {
    name: 'Nintendo Switch 2',
    buttons: nintendo('Nintendo Switch 2', 'switch'),
    // Joy-Cons, both together, and the Pro Controller
    numbers: ['057e2068', '057e2069'],
    names: `^(?!.*(${OWN})).*(switch ?2|joy-con ?2)`,
    steam: [16],
  },
  switch: {
    name: 'Nintendo Switch',
    buttons: nintendo('Nintendo Switch', 'switch'),
    known: ['SwitchProController', 'SwitchJoyConPair', 'SwitchInputOnlyController', 'XInputSwitchController'],
    vendor: '057e',
    names: `^(?!.*(wii|${OWN})).*(nintendo|switch|joy-con)|^pro controller`,
    // Nor is it 9, a single Joy-Con, as that doesn't say which of the two
    steam: [8, 10],
  },
  joy_con_left: {
    name: 'Left Joy-Con, sideways',
    // Its arrows, as they point then
    buttons: joyCon('Nintendo Switch/switch', ['Down', 'Right', 'Left', 'Up'], [PLUS, MINUS]),
    known: ['SwitchJoyConLeft'],
    names: LEFT,
  },
  joy_con_right: {
    name: 'Right Joy-Con, sideways',
    buttons: joyCon('Nintendo Switch/switch_button', ['A', 'X', 'B', 'Y'], [MINUS, PLUS]),
    known: ['SwitchJoyConRight'],
    names: RIGHT,
  },
  gamecube: {
    name: 'Nintendo GameCube',
    buttons: {
      // Only the one for Switch 2 has a ZL, and none has a Minus
      ...nintendo('Nintendo Switch', 'switch'),
      ...directions('Nintendo Gamecube/gamecube_dpad'),
      ...letters('Nintendo Switch/switch_button', ['A', 'X', 'B', 'Y']),
      left_stick: ['Nintendo Gamecube/gamecube_stick', 'Stick'],
      right_stick: ['Nintendo Gamecube/gamecube_stick_c', 'C stick'],
      l1: ['Nintendo Switch/switch_button_zl', 'ZL'],
      r1: ['Nintendo Gamecube/gamecube_button_z', 'Z'],
      l2: ['Nintendo Gamecube/gamecube_trigger_l', 'L'],
      r2: ['Nintendo Gamecube/gamecube_trigger_r', 'R'],
      menu: ['Nintendo Gamecube/gamecube_button_start', 'Start'],
    },
    // SDL's list of them: adapters, the one for Switch 2, one by PDP, and one by PowerA. That shares its numbers with their controller for
    // Switch, but SDL goes by the letters of both.
    numbers: [
      '057e0337',
      '00791843',
      '00791844',
      '00791846',
      '05e30681',
      '09268888',
      '1a34f705',
      '057e2073',
      '0e6f0185',
      '20d6a711',
    ],
    names: 'gamecube',
  },
  wii_u: {
    name: 'Wii U',
    buttons: nintendo('Nintendo WiiU', 'wiiu'),
    // Linux calls it a remote, as it's one inside
    names: 'wii ?u|wii remote pro controller',
  },
  steam_deck: {
    name: 'Steam Deck',
    buttons: DECK,
    known: ['SteamControllerNeptune'],
    names: 'steam deck',
    steam: [14],
  },
  steam_controller: {
    name: 'Steam Controller',
    buttons: {
      // The sticks and the d-pad are those of a Steam Deck
      ...DECK,
      ...letters('Steam Controller/steam_button'),
      ...shoulders('Steam Controller/controller_button'),
      view: ['Steam Controller/controller_button_view', 'View'],
      menu: ['Steam Controller/controller_button_options', 'Menu'],
    },
    known: ['SteamControllerV2', 'SteamControllerTriton'],
    names: 'steam controller',
    steam: [17],
  },
  steam_controller_2015: {
    name: 'Steam Controller 2015',
    buttons: {
      // It has one stick, and round pads for the rest
      left_stick: ['Steam Controller/steam_stick', 'Stick'],
      right_stick: ['Steam Controller/steam_button_rp', 'Right pad'],
      left: ['Steam Controller/steam_dpad_left', 'Left pad, left'],
      right: ['Steam Controller/steam_dpad_right', 'Left pad, right'],
      up_down: ['Steam Controller/steam_dpad_vertical', 'Left pad, up and down'],
      ...letters('Steam Controller/steam_button'),
      ...shoulders('Steam Controller/steam', ['LB', 'RB', 'LT', 'RT']),
      view: ['Steam Controller/steam_button_back_icon', 'Back'],
      menu: ['Steam Controller/steam_button_start_icon', 'Start'],
    },
    known: ['SteamController'],
    steam: [1],
  },
  steam_frame: {
    name: 'Steam Frame',
    buttons: {
      ...sticks('Steam Frame/frame_stick'),
      ...directions('Steam Frame/frame_dpad'),
      ...letters('Steam Frame/frame_button'),
      ...shoulders('Steam Frame/frame_button'),
      view: ['Steam Frame/frame_button_view', 'View'],
      menu: ['Steam Frame/frame_button_options', 'Menu'],
    },
    names: 'steam frame',
    steam: [18],
  },
};
/** The ones on the website, by what they're called there. */
const ON_WEBSITE = { Xbox: 'xbox', PlayStation: 'playstation_5' };

const OTHERS: Record<string, Picture> = {
  mouse: ['Keyboard & Mouse/mouse_move', 'Mouse'],
  mouse_wheel: ['Keyboard & Mouse/mouse_scroll_vertical', 'Mouse wheel'],
  mouse_middle: ['Keyboard & Mouse/mouse_scroll', 'Mouse wheel'],
  mouse_right: ['Keyboard & Mouse/mouse_right', 'Right mouse button'],
  arrows: ['Keyboard & Mouse/keyboard_arrows', 'Arrow keys'],
  tap: ['Touch/touch_tap', 'Tap'],
};
/** Only the website shows them. */
const GESTURES: Record<string, Picture> = {
  drag: ['Touch/touch_swipe_move', 'Drag'],
  pinch: ['Touch/touch_zoom_out', 'Pinch'],
  tap: OTHERS.tap!,
};
const OTHERS_ON_WEBSITE = ['mouse', 'mouse_wheel', 'arrows'];
/** What's drawn on keys, by lucide's names. */
const SIGNS = ['arrow-big-up', 'arrow-right-to-line', 'corner-down-left', 'space', 'delete'];

/** Where a picture is kept: `Xbox Series/xbox_lb` in xbox-series/xbox_lb.svg. */
const kept = (file: string) => `${dirname(file).toLowerCase().replace(/ & | /g, '-')}/${basename(file)}.svg`;

const files = [
  ...Object.values(CONTROLLERS).flatMap(({ buttons }) => Object.values(buttons)),
  ...Object.values(OTHERS),
  ...Object.values(GESTURES),
].map(([file]) => file);
const pack = process.argv[2];
if (pack) {
  rmSync(HERE, { recursive: true, force: true });
  for (const file of new Set(files)) {
    mkdirSync(dirname(`${HERE}/${kept(file)}`), { recursive: true });
    await Bun.write(
      `${HERE}/${kept(file)}`,
      `${(await Bun.file(`${pack}/${dirname(file)}/Vector/${basename(file)}.svg`).text()).replaceAll('\r', '').trim()}\n`,
    );
  }
  await Bun.write(
    `${HERE}/License.txt`,
    `${(await Bun.file(`${pack}/License.txt`).text())
      .replaceAll('\r', '')
      .replace(/[ \t]+$/gm, '')
      .trim()}\n`,
  );
}

/** The part of the pack's 64 pixels that everything is in, but for what sticks out. */
const EDGE = 8;
const SIDE = 48;
/** Which color of the pack is which: what's in the color of the words, and what's meant of it. */
const INK = '#FFFFFF';
const MEANT = '#E73246';

/** Its square of the picture, all in the color of the words, and what's in the one for what's meant. */
type Shape = [window: string, ink: string, meant: string];
async function shapeOf(file: string): Promise<Shape> {
  const parts: Record<string, string> = { [INK]: '', [MEANT]: '' };
  for (const [, color = '', path = ''] of (await Bun.file(`${HERE}/${kept(file)}`).text()).matchAll(
    /<path [^>]*fill="([^"]+)" d="([^"]+)"/g,
  )) {
    if (!(color in parts)) throw new Error(`${file} has another color: ${color}`);
    parts[color] += path;
  }
  const all = `${parts[INK]}${parts[MEANT]}`;
  if (!all || /[^MLQZ\d. -]/.test(all)) throw new Error(`${file} is drawn in another way`);
  const numbers = all.match(/-?[\d.]+/g)?.map(Number) ?? [];
  const [across, down] = [0, 1].map((which) => numbers.filter((_, i) => i % 2 === which));
  const [left, right, top, bottom] = [
    Math.min(...across!),
    Math.max(...across!),
    Math.min(...down!),
    Math.max(...down!),
  ];
  const isInside = left >= EDGE && top >= EDGE && right <= EDGE + SIDE && bottom <= EDGE + SIDE;
  // A hand is small, and in a corner of it
  if (isInside && !file.startsWith('Touch/')) return [`${EDGE} ${EDGE} ${SIDE} ${SIDE}`, parts[INK]!, parts[MEANT]!];
  const side = Math.max(right - left, bottom - top);
  const from = [(left + right - side) / 2, (top + bottom - side) / 2, side].map((one) => +one.toFixed(2));
  return [`${from.join(' ')} ${from[2]}`, parts[INK]!, parts[MEANT]!];
}

// Many of them look the same on several controllers
const shapes: Shape[] = [];
async function numberOf(file: string) {
  const shape = await shapeOf(file);
  const same = shapes.findIndex((one) => one.join() === shape.join());
  return same < 0 ? shapes.push(shape) - 1 : same;
}

const list = await (await fetch(KNOWN)).text();
const known = [
  ...list.matchAll(/^\s*\{ MAKE_CONTROLLER_ID ?\( ?0x(\w{4}), 0[xX](\w{4}) \), k_eControllerType_(\w+)/gm),
];
if (known.length < 500) throw new Error("SDL's list looks different now");
const given = new Set(Object.values(CONTROLLERS).flatMap(({ numbers = [] }) => numbers));

const quoted = (text: string) => `"${text.replaceAll('\\', '\\\\').replaceAll('"', '\\"')}"`;
const lines: string[] = [];
for (const [id, one] of Object.entries(CONTROLLERS)) {
  const buttons: string[] = [];
  for (const which of BUTTONS) {
    const [file, name] = one.buttons[which];
    buttons.push(`&"${which}": [${quoted(name)}, ${await numberOf(file)}]`);
  }
  const listed = known
    .filter(([, , , type = '']) => one.known?.includes(type))
    .map(([, vendor, product]) => `${vendor}${product}`.toLowerCase());
  if (one.known && !listed.length) throw new Error(`SDL doesn't know ${one.name}`);
  const numbers = new Set([...(one.numbers ?? []), ...listed.filter((number) => !given.has(number))]);
  lines.push(
    `\t&"${id}": {`,
    `\t\t&"name": ${quoted(one.name)}, &"vendor": ${quoted(one.vendor ?? '')}, &"names": ${quoted(one.names ?? '')}, &"steam": ${JSON.stringify(one.steam ?? [])},`,
    `\t\t&"buttons": { ${buttons.join(', ')} },`,
    `\t\t&"numbers": ${quoted([...numbers].join(' '))},`,
    '\t},',
  );
}
const others: string[] = [];
for (const [id, [file, name]] of Object.entries(OTHERS))
  others.push(`\t&"${id}": [${quoted(name)}, ${await numberOf(file)}],`);
const signs: string[] = [];
for (const name of SIGNS) {
  const { __iconData } = await import(`${LUCIDE}/${name}.mjs`);
  const parts = __iconData.node.map(
    ([tag, { key: _, ...attributes }]: [string, Record<string, string>]) =>
      `<${tag} ${Object.entries(attributes)
        .map(([at, value]) => `${at}='${value}'`)
        .join(' ')}/>`,
  );
  signs.push(`\t&"${name}": "${parts.join('')}",`);
}
await Bun.write(
  `${import.meta.dir}/../../made/ui/prompts.gd`,
  `class_name Prompts
# Made by tools/bakery/prompts.ts, which says where all of it is from: Kenney's Input Prompts (CC0) and lucide.dev (ISC License)

# Every controller there are icons for: what it's called, what it's known by, and its buttons: [what each is called, its number in SHAPES]
const CONTROLLERS: Dictionary[StringName, Dictionary] = {
${lines.join('\n')}
}

const OTHERS: Dictionary[StringName, Array] = {
${others.join('\n')}
}

# What's drawn on keys
const SIGNS: Dictionary[StringName, String] = {
${signs.join('\n')}
}

# The square that each is in, what's in the color of the words, and what's meant of it
const SHAPES: Array[Array] = [
${shapes.map((shape) => `\t[${shape.map(quoted).join(', ')}],`).join('\n')}
]
`,
);

const drawn = async ([file, name]: Picture) => {
  const [window, ink, meant] = await shapeOf(file);
  return { name, window, ink, ...(meant && { meant }) };
};
const forWeb: Record<string, Record<string, Awaited<ReturnType<typeof drawn>>>> = {};
for (const [name, id] of Object.entries(ON_WEBSITE)) {
  forWeb[name] = {};
  for (const which of BUTTONS) forWeb[name][which] = await drawn(CONTROLLERS[id]!.buttons[which]);
}
forWeb.others = {};
for (const id of OTHERS_ON_WEBSITE) forWeb.others[id] = await drawn(OTHERS[id]!);
// Their hands are as large as each other
const gestures = Object.fromEntries(
  await Promise.all(Object.entries(GESTURES).map(async ([id, picture]) => [id, await drawn(picture)] as const)),
);
const widest = Math.max(...Object.values(gestures).map(({ window }) => +window.split(' ')[2]!));
for (const one of Object.values(gestures)) {
  const [x, y, side] = one.window.split(' ').map(Number) as [number, number, number];
  one.window = [x - (widest - side) / 2, y - (widest - side) / 2, widest, widest].map((at) => +at.toFixed(2)).join(' ');
}
forWeb.gestures = gestures;
await Bun.write(WEB, `${JSON.stringify(forWeb, null, 2)}\n`);

const unused = [...new Bun.Glob('**/*.svg').scanSync(HERE)].filter((one) => !files.some((file) => kept(file) === one));
if (unused.length) console.log('Not used:', unused.join(', '));
console.log(
  shapes.length,
  'icons for',
  Object.keys(CONTROLLERS).length,
  'controllers, of',
  readdirSync(HERE).length - 1,
  'folders',
);
