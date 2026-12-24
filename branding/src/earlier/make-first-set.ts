// Draws everything in the folder above: bun make.ts
import { png, svg } from '../draw';
import { C, CREAM, flame, INK, mallow } from '../marks';
import { word } from './words';

const out = new URL('../../earlier/', import.meta.url).pathname;
const src = `${import.meta.dir}/..`;
const save = async (name: string, w: number, h: number, inside: string, width = w, vector = true) => {
  const source = svg(w, h, inside);
  if (vector) await Bun.write(`${out}${name}.svg`, source);
  await Bun.write(`${out}${name}.png`, png(source, width));
};
const put = (x: number, y: number, s: number, inside: string) =>
  `<g transform="translate(${x} ${y}) scale(${s})">${inside}</g>`;
const FIELD = 512;

const name = word('Pawfire', { fire: 4 });
/** The name with its top left corner at x, y. */
const named = (x: number, y: number, s: number) =>
  put(x, y, s, `<g transform="translate(${-name.left} ${-name.top})">${name.inside}</g>`);

/** Rings of light on a night or by the fire, that fill a square of 512. */
const glow = ([far, mid, near]: readonly [string, string, string]) =>
  `<rect width="512" height="512" fill="${far}"/><circle cx="256" cy="262" r="236" fill="${mid}"/><circle cx="256" cy="262" r="168" fill="${near}"/>`;
const NIGHT = [C.night, C.dusk, C.plum] as const;
const WARM = ['#f0785a', '#f58d5f', '#f9a569'] as const;
const icon = {
  flame: glow(NIGHT) + put(256 - 256 * 0.76, 256 - 250 * 0.76, 0.76, flame()),
  mallow: glow(WARM) + put(256 - 256 * 0.8, 256 - 262 * 0.8, 0.8, mallow()),
};

/** A mark with the name right of it, and how big that is. */
const PAD = 20;
const beside = (mark: string, size: number, gap: number) => ({
  w: size + gap + name.width + PAD * 2,
  h: size + PAD * 2,
  inside: put(PAD, PAD, size / FIELD, mark) + named(PAD + size + gap, PAD + (size - name.height) / 2 + 4, 1),
});
const wide = beside(flame(), 330, 6);
const sweet = beside(mallow(), 340, -18);
const both = {
  w: name.width + PAD * 2,
  h: 268 + name.height + PAD * 2,
  inside:
    put(PAD + name.width / 2 - 292, PAD + 16, 0.66, flame()) +
    put(PAD + name.width / 2 + 66, PAD + 30, 0.66, mallow()) +
    // Both of them look out from behind it
    named(PAD, PAD + 268, 1),
};

await Promise.all([
  save('icon', FIELD, FIELD, icon.flame, 1024),
  save('icon-marshmallow', FIELD, FIELD, icon.mallow, 1024),
  save('flame', FIELD, FIELD, flame(), 1024),
  save('marshmallow', FIELD, FIELD, mallow(), 1024),
  save('favicon', FIELD, FIELD, flame({ tiny: true }), 64),
  save('logo', wide.w, wide.h, wide.inside, 2000),
  save('logo-marshmallow', sweet.w, sweet.h, sweet.inside, 2000),
  save('logo-both', both.w, both.h, both.inside, 1600),
]);

const picture = async (file: string) =>
  `data:image/png;base64,${Buffer.from(await Bun.file(`${src}/${file}`).arrayBuffer()).toString('base64')}`;
const [aurora, night] = await Promise.all(['scene-aurora.png', 'scene-night.png'].map(picture));
const shared = ({ w, inside }: typeof wide) =>
  `<image href="${aurora}" width="1200" height="630"/>` + put(600 - (w * 0.62) / 2, 26, 0.62, inside);
const share = shared(wide);
const banner = `<image href="${night}" width="1360" height="480"/>` + put(36, 40, 0.6, wide.inside);
await Promise.all([
  save('share-picture', 1200, 630, share, 1200, false),
  save('share-picture-marshmallow', 1200, 630, shared(sweet), 1200, false),
  save('discord-banner', 1360, 480, banner, 1360, false),
]);

// Everything on one sheet
const rounded = (id: string, x: number, y: number, size: number, inside: string, corner: number) =>
  `<g transform="translate(${x} ${y}) scale(${size / FIELD})"><clipPath id="${id}"><rect width="512" height="512" rx="${corner}"/></clipPath><g clip-path="url(#${id})">${inside}</g></g>`;
const sizes = (mark: 'flame' | 'mallow', y: number, small: string) =>
  rounded(`${mark}1`, 60, y, 260, icon[mark], 116) +
  rounded(`${mark}2`, 360, y + 30, 200, icon[mark], 256) +
  rounded(`${mark}3`, 600, y + 82, 96, icon[mark], 256) +
  put(736, y + 98, 64 / FIELD, { flame, mallow }[mark]()) +
  put(836, y + 114, 32 / FIELD, small) +
  put(904, y + 122, 16 / FIELD, small);
const colors = [INK, C.night, C.plum, C.ember, C.fire, C.glow, C.light, CREAM];
const sheet = [
  `<rect width="2000" height="1740" fill="#fbeedd"/><rect width="1000" height="420" fill="${C.night}"/><rect x="1000" width="1000" height="420" fill="#f7d3b2"/>`,
  put(500 - wide.w * 0.36, 210 - wide.h * 0.36, 0.72, wide.inside),
  put(1500 - sweet.w * 0.36, 210 - sweet.h * 0.36, 0.72, sweet.inside),
  sizes('flame', 480, flame({ tiny: true })),
  put(1000, 0, 1, sizes('mallow', 480, mallow())),
  put(60, 800, 0.78, share),
  put(1040, 800, 900 / 1360, banner),
  put(1490 - both.w * 0.29, 1140, 0.58, both.inside),
  ...colors.map(
    (color, i) =>
      `<rect x="${60 + i * 118}" y="1370" width="106" height="106" rx="26" fill="${color}" stroke="${INK}" stroke-width="5"/>`,
  ),
].join('');
await save('overview', 2000, 1540, sheet, 2000, false);
