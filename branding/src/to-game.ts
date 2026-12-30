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
};

export async function toGame() {
  await Promise.all(Object.entries(COPIES).map(([there, here]) => Bun.write(there, Bun.file(file(here)))));
  // Some chats don't show pictures as large as the PNG
  const share = ['-i', file('share-picture.png'), '-q:v', '3', page('share.jpg')];
  const { stderr } = Bun.spawnSync(['ffmpeg', '-y', '-loglevel', 'error', ...share]);
  if (stderr.length) console.log(stderr.toString());
}
if (import.meta.main) await toGame();
