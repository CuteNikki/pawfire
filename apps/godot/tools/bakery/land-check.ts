// bun tools/bakery/land-check.ts [size seed]: an island's numbers as Pawfire works them out, into raw/land.json and raw/land.bin,
// for tests/standin_land.gd to stand in for the real thing and for tests to compare with
import { mkdirSync } from 'node:fs';
const S = `${import.meta.dir}/../../../pawfire/packages/shared/src`;
const { landOf, EVERYONES_CAMP } = await import(`${S}/index.ts`);
const { Land } = await import(`${S}/land.ts`);
const { isUnderRoof } = await import(`${S}/surfaces.ts`);
const { Extras } = await import(`${S}/extras.ts`);
const { SEASONS } = await import(`${S}/season.ts`);
const [size, seed] = process.argv.slice(2);
const land = new Land(size ? { size, seed: Number(seed) } : landOf(EVERYONES_CAMP)) as any;
const parts: Uint8Array[] = [];
const FIELDS = ['coast', 'beach', 'terrain', 'trodden', 'bare'];
for (const name of FIELDS) {
  const field = land[name];
  for (let row = 0; row < field.side; row++) for (let column = 0; column < field.side; column++) field.corner(column, row);
  parts.push(new Uint8Array(field.values.buffer));
}
// Where there's a roof, a square metre each
const RAW = `${import.meta.dir}/../../raw`;
mkdirSync(RAW, { recursive: true });
const { river } = land;
const extras = new Extras(land);
await Bun.write(`${RAW}/land.bin`, new Blob(parts as BlobPart[]));
await Bun.write(`${RAW}/land.json`, JSON.stringify({
  size: land.size, seed: land.seed, half: land.half, side: land.terrain.side, clearing: land.clearing, heading: land.heading, strand: land.strand, shift: land.shift, woods: land.character.woods,
  props: land.props, ways: land.ways, hangouts: land.hangouts, spots: land.spots, springs: land.springs, fires: land.fires, decks: land.decks, squares: land.squares.flatMap(({ x, z }: any) => [x, z]),
  river: river && { bends: river.bends, pond: river.pond, length: river.length }, extras: Object.fromEntries(SEASONS.map((season: string) => [season, extras.in(season as any)])),
}));
// A few spots to compare what is worked out by the way
const spots = Array.from({ length: 200 }, (_, i) => ({ x: Math.sin(i * 1.7) * i * 0.6, z: Math.cos(i * 1.7) * i * 0.6 }));
await Bun.write(`${RAW}/land-spots.json`, JSON.stringify(spots.map(({ x, z }) => ({ x, z, woods: land.woods(x, z), strand: land.onStrand(x, z), roof: isUnderRoof(land, x, z), bank: river?.bank(x, z, []).away, near: river?.near(x, z) }))));
console.log(land.size, land.seed, land.props.length, 'props', land.squares.length, 'squares', Math.round(land.area), 'm2');
