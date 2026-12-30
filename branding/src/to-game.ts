// Copies what the game's page, the server's pages and the website show of the branding to where it is. make.ts does this at its end.
// The game's menus read the logo from here themselves: apps/godot/tools/bakery/icons.ts.
const file = (name: string) => new URL(`../${name}`, import.meta.url).pathname;
const app = (name: string) => new URL(`../../apps/${name}`, import.meta.url).pathname;
const page = (name: string) => app(`godot/tools/page/${name}`);

/** What goes where. It's the same on light and dark: the line disappears in the dark, and what's inside stays. */
const COPIES = {
  [page('favicon.svg')]: 'favicon.svg',
  [page('icon.png')]: 'icon.png',
  [page('paw.svg')]: 'paw.svg',
  [page('paw-lit.svg')]: 'lit/paw.svg',
  [app('server/src/program/logo.svg')]: 'logo.svg',
  [app('web/public/logo.svg')]: 'logo.svg',
  [app('web/src/app/icon.svg')]: 'favicon.svg',
};
/** Those that have to be pictures, and how large. */
const PICTURES: [there: string, here: string, size: number][] = [
  [app('godot/made/ui/paw.png'), 'paw.svg', 256],
  [app('godot/made/ui/paw-lit.png'), 'lit/paw.svg', 256],
  [app('godot/made/ui/icon.png'), 'favicon.svg', 256],
  [app('web/src/app/apple-icon.png'), 'icon.svg', 180],
];

export async function toGame() {
  await Promise.all(Object.entries(COPIES).map(([there, here]) => Bun.write(there, Bun.file(file(here)))));
  for (const [there, here, size] of PICTURES) await Bun.$`rsvg-convert -w ${size} ${file(here)} -o ${there}`;
  await Bun.$`sh ${app('godot/tools/mac/icon.sh')}`;
  // Some chats don't show pictures as large as the PNG
  const share = ['-i', file('share-picture.png'), '-q:v', '3', page('share.jpg')];
  const { stderr } = Bun.spawnSync(['ffmpeg', '-y', '-loglevel', 'error', ...share]);
  if (stderr.length) console.log(stderr.toString());
}
if (import.meta.main) await toGame();
