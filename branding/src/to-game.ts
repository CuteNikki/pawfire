import { CREAM, INK } from './marks';

// Copies what the game shows of the branding to where it serves it from. make.ts does this at its end.
const from = (file: string) => Bun.file(new URL(`../${file}`, import.meta.url));
const to = (file: string) => new URL(`../../apps/game/public/${file}`, import.meta.url).pathname;

/** The outline for the name on dark menus, which are as dark as the ink. */
const PLUM = '#75608a';

/** The same drawing with other colors for the ink and the cream, saved next to the others and in the game. */
async function recolor(file: string, name: string, ink: string, cream: string) {
  const colors: Record<string, string> = { [INK]: ink, [CREAM]: cream };
  const drawn = (await from(file).text()).replace(
    new RegExp(`${INK}|${CREAM}`, 'g'),
    (color) => colors[color] ?? color,
  );
  await Promise.all([Bun.write(new URL(`../dark/${name}`, import.meta.url), drawn), Bun.write(to(name), drawn)]);
}

export async function toGame() {
  await Promise.all([
    Bun.write(to('favicon.svg'), from('favicon.svg')),
    Bun.write(to('icon.png'), from('icon.png')),
    Bun.write(to('logo.svg'), from('logo.svg')),
    Bun.write(to('paw.svg'), from('paw.svg')),
    Bun.write(to('paw-lit.svg'), from('lit/paw.svg')),
    recolor('logo.svg', 'logo-dark.svg', PLUM, CREAM),
    // Dark inside, for the light to rise in
    recolor('paw.svg', 'paw-dark.svg', CREAM, INK),
    recolor('lit/paw.svg', 'paw-lit-dark.svg', CREAM, INK),
  ]);
  // Some chats don't show pictures as large as the PNG
  const picture = new URL('../share-picture.png', import.meta.url).pathname;
  const { stderr } = Bun.spawnSync(['ffmpeg', '-y', '-loglevel', 'error', '-i', picture, '-q:v', '3', to('share.jpg')]);
  if (stderr.length) console.log(stderr.toString());
}
if (import.meta.main) await toGame();
