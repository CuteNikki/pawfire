// bun tools/bakery/pictures.ts: draws what tools/bakery/things.ts wrote down of Pawfire's canvases, in a browser, once.
// Writes build/bake/things/<season>-<layer>.png, which tools/bakery/things.gd puts on top of each other.
import { Glob } from 'bun';
import { chromium } from 'playwright';

const OUT = `${import.meta.dir}/../../build/bake/things`;
/** How many pixels wide and high each layer is. */
const SIZES: Record<string, [number, number]> = { easter: [1024, 512], halloween: [1024, 512], grin: [256, 256] };
const browser = await chromium.launch({ channel: 'chrome', headless: true });
const page = await browser.newPage();
for await (const name of new Glob('*.pictures.json').scan(OUT)) {
  const season = name.split('.')[0]!;
  const [width, height] = SIZES[season]!;
  for (const [layer, both] of (await Bun.file(`${OUT}/${name}`).json()).entries()) {
    const data = await page.evaluate(
      ({ both, width, height, isBare }) => {
        const drawn = (picture: any) => {
          const canvas = new OffscreenCanvas(picture.width, picture.height);
          const context: any = canvas.getContext('2d');
          const gradients: any[] = [];
          const known = (value: any) =>
            value && typeof value === 'object' && 'gradient' in value ? gradients[value.gradient] : value;
          for (const [kind, name, ...values] of picture.steps) {
            if (kind === 'set') context[name] = known(values[0]);
            else if (kind === 'call') context[name](...values.map(known));
            else if (kind === 'gradient') gradients[values[0]] = context[name](...values.slice(1));
            else gradients[Number(name)].addColorStop(...values);
          }
          const small = new OffscreenCanvas(width, height).getContext('2d')!;
          small.imageSmoothingQuality = 'high';
          small.drawImage(canvas, 0, 0, width, height);
          return small.getImageData(0, 0, width, height);
        };
        const picture = drawn(both.map);
        // Nothing shines without that, but for what is nothing else
        if (!both.shines && !isBare) for (let i = 0; i < picture.data.length; i += 4) picture.data[i + 3] = 0;
        if (both.shines) {
          // How much light gets through the skin, up to 0.6, and 1 for the holes themselves
          const { data } = drawn(both.shines);
          const isHole = drawn({
            ...both.shines,
            steps: both.shines.steps.map((step: any) => (step[1] === 'shadowBlur' ? ['set', 'shadowBlur', 0] : step)),
          }).data;
          for (let i = 0; i < data.length; i += 4) {
            const hole = isHole[i]! / 255;
            picture.data[i + 3] = Math.round(((data[i]! / 255) * 0.6 * (1 - hole) + hole) * 255);
          }
        }
        return [...picture.data];
      },
      { both, width, height, isBare: season === 'grin' },
    );
    await Bun.write(`${OUT}/${season}-${layer}.rgba`, Uint8Array.from(data));
    // To look at
    const url = await page.evaluate(
      ({ data, width, height }) => {
        const canvas = document.createElement('canvas');
        Object.assign(canvas, { width, height });
        canvas.getContext('2d')!.putImageData(new ImageData(Uint8ClampedArray.from(data), width, height), 0, 0);
        return canvas.toDataURL();
      },
      { data, width, height },
    );
    await Bun.write(`${OUT}/${season}-${layer}.png`, Buffer.from(url.split(',')[1]!, 'base64'));
    console.log(season, layer);
  }
}
await browser.close();
process.exit();
