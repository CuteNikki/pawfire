import { CREAM, INK } from './marks';

// Draws what's for dark menus, and copies what the game's page shows of the branding to where it is. make.ts does this at its
// end. The game's menus read the logos from here themselves: apps/godot/tools/bakery/icons.ts.
const file = (name: string) => new URL(`../${name}`, import.meta.url).pathname;
const page = (name: string) => new URL(`../../apps/godot/tools/page/${name}`, import.meta.url).pathname;

/** The outline for the name on dark menus, which are as dark as the ink. */
const PLUM = '#75608a';

/** The same drawing with other colors for the ink and the cream. */
async function recolor(from: string, to: string, ink: string, cream: string) {
  const colors: Record<string, string> = { [INK]: ink, [CREAM]: cream };
  const drawn = await Bun.file(file(from)).text();
  await Bun.write(
    file(to),
    drawn.replace(new RegExp(`${INK}|${CREAM}`, 'g'), (color) => colors[color] ?? color),
  );
}

/** What it's called there, and here. */
const ON_THE_PAGE = {
  'favicon.svg': 'favicon.svg',
  'icon.png': 'icon.png',
  'paw.svg': 'paw.svg',
  'paw-lit.svg': 'lit/paw.svg',
  'paw-dark.svg': 'dark/paw-dark.svg',
  'paw-lit-dark.svg': 'dark/paw-lit-dark.svg',
};

export async function toGame() {
  await Promise.all([
    recolor('logo.svg', 'dark/logo-dark.svg', PLUM, CREAM),
    // Dark inside, for the light to rise in
    recolor('paw.svg', 'dark/paw-dark.svg', CREAM, INK),
    recolor('lit/paw.svg', 'dark/paw-lit-dark.svg', CREAM, INK),
  ]);
  await Promise.all(Object.entries(ON_THE_PAGE).map(([there, here]) => Bun.write(page(there), Bun.file(file(here)))));
  // Some chats don't show pictures as large as the PNG
  const share = ['-i', file('share-picture.png'), '-q:v', '3', page('share.jpg')];
  const { stderr } = Bun.spawnSync(['ffmpeg', '-y', '-loglevel', 'error', ...share]);
  if (stderr.length) console.log(stderr.toString());
}
if (import.meta.main) await toGame();
