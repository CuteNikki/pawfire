// bun tools/shot/pixel.ts build/shots/name.png 640,600 200,100: the colors at these spots, to compare them in numbers
import { chromium } from 'playwright';

const [path = '', ...spots] = process.argv.slice(2);
const browser = await chromium.launch({ channel: 'chrome', headless: true });
const page = await browser.newPage();
const data = `data:image/png;base64,${Buffer.from(await Bun.file(path).bytes()).toString('base64')}`;
for (const [spot, color] of Object.entries(
  await page.evaluate(
    async ({ data, spots }) => {
      const image = new Image();
      image.src = data;
      await image.decode();
      const context = new OffscreenCanvas(image.width, image.height).getContext('2d')!;
      context.drawImage(image, 0, 0);
      return Object.fromEntries(
        spots.map((spot) => [
          spot,
          [...context.getImageData(...(spot.split(',').map(Number) as [number, number]), 1, 1).data]
            .slice(0, 3)
            .join(' '),
        ]),
      );
    },
    { data, spots },
  ),
))
  console.log(spot, color);
await browser.close();
