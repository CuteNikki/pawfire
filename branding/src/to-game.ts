// Copies what the game shows of the branding to where it serves it from. make.ts does this at its end.
const from = (file: string) => Bun.file(new URL(`../${file}`, import.meta.url));
const to = (file: string) => new URL(`../../apps/web/public/${file}`, import.meta.url).pathname;

export async function toGame() {
  await Promise.all([
    Bun.write(to('favicon.svg'), from('favicon.svg')),
    Bun.write(to('icon.png'), from('icon.png')),
    Bun.write(to('logo.svg'), from('logo.svg')),
    Bun.write(to('paw.svg'), from('paw.svg')),
    Bun.write(to('paw-lit.svg'), from('lit/paw.svg')),
  ]);
  // Some chats don't show pictures as large as the PNG
  const picture = new URL('../share-picture.png', import.meta.url).pathname;
  const { stderr } = Bun.spawnSync(['ffmpeg', '-y', '-loglevel', 'error', '-i', picture, '-q:v', '3', to('share.jpg')]);
  if (stderr.length) console.log(stderr.toString());
}
if (import.meta.main) await toGame();
