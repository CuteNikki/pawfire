// Draws everything in the folder above: bun make.ts
import { png, svg } from './draw';
import { C, CREAM, flame, INK, mallow, paw, PAW } from './marks';
import { logo } from './names';
import { toGame } from './to-game';

const out = new URL('../', import.meta.url).pathname;
const save = async (name: string, w: number, h: number, inside: string, width = w, vector = true) => {
  const source = svg(w, h, inside);
  if (vector) await Bun.write(`${out}${name}.svg`, source);
  await Bun.write(`${out}${name}.png`, png(source, width));
};
const put = (x: number, y: number, s: number, inside: string) =>
  `<g transform="translate(${x} ${y}) scale(${s})">${inside}</g>`;
/** The paw with its middle at x, y. */
const pawAt = (x: number, y: number, s: number, edge: number, deep = 0, lit = false) =>
  put(x - PAW.x * s, y - PAW.y * s, s, paw({ edge, deep, lit }));

const FIELD = 512;
const rings = `<rect width="512" height="512" fill="${C.night}"/><circle cx="256" cy="256" r="236" fill="${C.dusk}"/><circle cx="256" cy="256" r="170" fill="${C.plum}"/>`;
const icon = rings + pawAt(256, 249, 0.72, 28, 19);
const litIcon = rings + pawAt(256, 249, 0.72, 28, 19, true);
const favicon = pawAt(256, 256, 1.18, 24);

/** Just enough for soft edges. Whoever shows it knows how much room it needs. */
const EDGE = 2;
const framed = (one: ReturnType<typeof logo>) => ({
  w: one.width + EDGE * 2,
  h: one.height + EDGE * 2,
  inside: put(EDGE, EDGE, 1, one.inside),
});
const logos = {
  any: framed(logo()),
  lit: framed(logo({ lit: true })),
  stacked: framed(logo({ stacked: true })),
  night: framed(logo({ plain: true })),
};

const scene = async (file: string) =>
  `data:image/png;base64,${Buffer.from(await Bun.file(`${import.meta.dir}/${file}`).arrayBuffer()).toString('base64')}`;
const [aurora, night] = await Promise.all(['scene-aurora.png', 'scene-night.png'].map(scene));
const over = logos.any;
const share = `<image href="${aurora}" width="1200" height="630"/>` + put(600 - over.w * 0.36, 52, 0.72, over.inside);
const banner = `<image href="${night}" width="1360" height="480"/>` + put(43, 49, 0.62, over.inside);

await Promise.all([
  save('icon', FIELD, FIELD, icon, 1024),
  save('lit/icon', FIELD, FIELD, litIcon, 1024),
  save('lit/paw', FIELD, FIELD, pawAt(256, 247, 1.1, 28, 19, true), 1024),
  save('lit/logo', logos.lit.w, logos.lit.h, logos.lit.inside, 2000),
  save('favicon', FIELD, FIELD, favicon, 64),
  save('paw', FIELD, FIELD, pawAt(256, 247, 1.1, 28, 19), 1024),
  save('logo', over.w, over.h, over.inside, 2000),
  save('logo-stacked', logos.stacked.w, logos.stacked.h, logos.stacked.inside, 1200),
  save('logo-plain-on-dark', logos.night.w, logos.night.h, logos.night.inside, 2000),
  save('mascots/flame', FIELD, FIELD, flame(), 1024),
  save('mascots/marshmallow', FIELD, FIELD, mallow(), 1024),
  save('share-picture', 1200, 630, share, 1200, false),
  save('discord-banner', 1360, 480, banner, 1360, false),
]);

// Everything on one sheet
const cut = (id: string, x: number, y: number, size: number, corner: number, inside = icon) =>
  `<g transform="translate(${x} ${y}) scale(${size / FIELD})"><clipPath id="${id}"><rect width="512" height="512" rx="${corner}"/></clipPath><g clip-path="url(#${id})">${inside}</g></g>`;
const middle = (one: { w: number; h: number; inside: string }, x: number, y: number, s: number) =>
  put(x - (one.w * s) / 2, y - (one.h * s) / 2, s, one.inside);
const colors = [INK, C.night, C.plum, C.fire, C.glow, C.light, CREAM];
await save(
  'overview',
  2000,
  1330,
  [
    `<rect width="2000" height="1330" fill="#fbeedd"/><rect x="1000" width="1000" height="400" fill="${C.night}"/>`,
    middle(over, 500, 200, 0.72),
    middle(logos.night, 1500, 200, 0.72),
    cut('a', 60, 460, 260, 116),
    cut('b', 360, 490, 200, 256),
    cut('c', 600, 542, 96, 256),
    put(744, 558, 64 / FIELD, favicon),
    put(850, 574, 32 / FIELD, favicon),
    put(924, 582, 16 / FIELD, favicon),
    middle(over, 1160, 590, 0.32),
    cut('d', 1390, 490, 200, 256, litIcon),
    middle(logos.lit, 1780, 590, 0.32),
    put(60, 780, 0.78, share),
    put(1040, 780, 900 / 1360, banner),
    ...colors.map(
      (color, i) =>
        `<rect x="${1040 + i * 131}" y="1150" width="114" height="114" rx="28" fill="${color}" stroke="${INK}" stroke-width="5"/>`,
    ),
  ].join(''),
  2000,
  false,
);

await toGame();
