// bun tools/bakery/signs.ts: writes the names that signs have on them, and their arrow, into one picture, in a browser. It's the
// share of ink of every pixel. tools/bakery/things.gd puts it into made/things/signs.res, along with how long each name is.
import { chromium } from 'playwright';

import { GOAL_NAMES } from '../../../../packages/shared/src/index';

const OUT = `${import.meta.dir}/../../build/bake/things`;
const FONT = `${import.meta.dir}/../node_modules/@fontsource-variable/fredoka/files/fredoka-latin-wght-normal.woff2`;
const names = [...new Set(Object.values(GOAL_NAMES))] as string[];
const browser = await chromium.launch({ channel: 'chrome', headless: true });
const page = await browser.newPage();
const made = await page.evaluate(
  async ({ names, font }) => {
    const face = new FontFace('Fredoka Variable', `url(data:font/woff2;base64,${font})`, { weight: '300 700' });
    await face.load();
    document.fonts.add(face);
    // As in sign.ts: pixels of its canvas, of which a metre has 400
    const [letters, high, edge] = [104, 152, 8];
    const SMALLER = 0.82;
    const canvas = new OffscreenCanvas(1024, 1024);
    const context = canvas.getContext('2d')!;
    context.fillStyle = '#000';
    context.fillRect(0, 0, 1024, 1024);
    context.fillStyle = '#fff';
    context.font = `600 ${letters}px "Fredoka Variable"`;
    context.textBaseline = 'middle';
    const cells: Record<string, { x: number; y: number; wide: number; high: number; letters: number }> = {};
    const place = (i: number) => ({ x: (i % 2) * 512 + 2, y: Math.floor(i / 2) * 128 + 2 });
    names.forEach((name, i) => {
      const at = place(i);
      const wide = context.measureText(name).width;
      context.setTransform(SMALLER, 0, 0, SMALLER, at.x, at.y);
      context.fillText(name, edge, high / 2 + 6);
      cells[name] = {
        x: at.x / 1024,
        y: at.y / 1024,
        wide: ((wide + edge * 2) * SMALLER) / 1024,
        high: (high * SMALLER) / 1024,
        letters: wide,
      };
    });
    // The arrow, ahead
    const at = place(15);
    context.setTransform(SMALLER, 0, 0, SMALLER, at.x + (high / 2) * SMALLER, at.y + (high / 2) * SMALLER);
    context.beginPath();
    for (const [x, y] of [
      [0, -53],
      [44, -1],
      [14, -1],
      [14, 53],
      [-14, 53],
      [-14, -1],
      [-44, -1],
    ])
      context.lineTo(x!, y!);
    context.fill();
    cells['arrow'] = {
      x: at.x / 1024,
      y: at.y / 1024,
      wide: (high * SMALLER) / 1024,
      high: (high * SMALLER) / 1024,
      letters: 88,
    };
    const { data } = context.getImageData(0, 0, 1024, 1024);
    return { cells, ink: Array.from({ length: 1024 * 1024 }, (_, i) => data[i * 4]!) };
  },
  { names, font: Buffer.from(await Bun.file(FONT).arrayBuffer()).toString('base64') },
);
await Bun.write(`${OUT}/signs.r8`, Uint8Array.from(made.ink));
await Bun.write(`${OUT}/signs.cells.json`, JSON.stringify(made.cells));
await browser.close();
if (names.length > 15) throw new Error('There is no room for so many names');
console.log(made.cells);
process.exit();
