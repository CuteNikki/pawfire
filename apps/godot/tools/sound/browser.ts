// bun tools/sound/browser.ts [--no-export]: plays tests/scenes/sounds.tscn in a browser nobody hears, and tells what came out of it
import { exportGame, heard, launch, open, serve } from './web';

if (!process.argv.includes('--no-export')) exportGame();
const server = serve();
const browser = await launch();
let isDone = false;
await open(browser, server.url.href, 'res://tests/scenes/sounds.tscn', (line, page) => {
  if (line.startsWith('HEAR'))
    void heard(page).then((ears) =>
      console.log(line.slice(5).padEnd(18), ears.map((one) => one.map((ear) => ear.toFixed(4)).join(' ')).join(' | ')),
    );
  else if (line === 'DONE') isDone = true;
  else if (!/^Godot Engine|OpenGL API|^\s*$|^Build config/.test(line)) console.log(line);
});
for (let i = 0; i < 550 && !isDone; i++) await Bun.sleep(100);
if (!isDone) console.log('It never came to its end');
await browser.close();
await server.stop(true);
process.exit(isDone ? 0 : 1);
