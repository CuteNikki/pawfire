/**
 * Writes what the server's rules say about some islands into `tests/expected`, for `tests/land.gd` to compare with:
 * `bun tools/compare/land.ts`. With `size:seed` pairs and `--to=<folder>`, it's done for those islands and in that folder.
 *
 * Every file is one line of JSON that says what's in it, and then numbers with all of their digits, gzipped.
 */
import { join } from 'node:path';

import { Extras } from '../../../../packages/shared/src/land/extras';
import { Land } from '../../../../packages/shared/src/land/land';
import { SEASONAL_KINDS } from '../../../../packages/shared/src/land/props';
import { ROCKS } from '../../../../packages/shared/src/land/rock';
import * as surfaces from '../../../../packages/shared/src/land/surfaces';
import * as exact from '../../../../packages/shared/src/math/exact';
import { createRandom } from '../../../../packages/shared/src/math/random';
import { hasFish } from '../../../../packages/shared/src/play/fish';
import { canFlyTo, isInFlight, isReachable, STANDING, step } from '../../../../packages/shared/src/play/movement';
import { hasSnow, landingOf, SNOWBALL } from '../../../../packages/shared/src/play/snowballs';

type Prop = Land['props'][number];

/** All sizes and shapes, with everyone's camp. */
const USUAL = [
  'small:1',
  'small:7',
  'small:20261227',
  'small:4294967295',
  'medium:2',
  'medium:99',
  'medium:3141592653',
  'large:3',
  'large:77',
  'large:1234567890',
  'huge:153',
  'huge:4',
  'huge:2718281828',
];
/** Fewer of them for the files that stay, as they'd be large, and many with `--whole`. */
const [POINTS, WALKS, STEPS, THROWS] = process.argv.includes('--whole') ? [3000, 21, 1500, 400] : [1000, 14, 300, 60];
const SEASONS = ['winter', 'valentines', 'easter', 'pride', 'halloween', 'christmas', 'newyear'] as const;

const args = process.argv.slice(2);
const folder = args.find((arg) => arg.startsWith('--to='))?.slice(5) ?? join(import.meta.dir, '../../tests/expected');
/** With every corner of the island's squares, which takes too much room to keep. */
const isWhole = args.includes('--whole');
const picked = args.filter((arg) => /^\w+:\d+$/.test(arg));

class Sheet {
  private about: Record<string, unknown> = {};
  private numbers: number[] = [];
  private places: Record<string, [from: number, count: number]> = {};

  say(name: string, value: unknown) {
    this.about[name] = value;
  }

  add(name: string, values: Iterable<number>) {
    const from = this.numbers.length;
    for (const value of values) this.numbers.push(value);
    this.places[name] = [from, this.numbers.length - from];
  }

  async write(path: string) {
    const head = new TextEncoder().encode(`${JSON.stringify({ ...this.about, numbers: this.places })}\n`);
    const body = new Uint8Array(Float64Array.from(this.numbers).buffer);
    const all = new Uint8Array(4 + head.length + body.length);
    new DataView(all.buffer).setUint32(0, all.length, true);
    all.set(head, 4);
    all.set(body, 4 + head.length);
    const packed = Bun.gzipSync(all.subarray(4), { level: 9 });
    // How long it is once it's unpacked comes first, as Godot wants to know
    const file = new Uint8Array(4 + packed.length);
    file.set(all.subarray(0, 4));
    new DataView(file.buffer).setUint32(0, all.length - 4, true);
    file.set(packed, 4);
    await Bun.write(path, file);
  }
}

const orElse = (value: number | null | undefined, other: number) => value ?? other;
const propsOf = (props: readonly Prop[]) =>
  props.flatMap(({ x, y, z, rotation, scale, radius, shape }) => [x, y, z, rotation, scale, radius, shape]);

/** What everything answers at some spots: mostly on the island, and some far out. */
function ask(land: Land, sheet: Sheet, random: () => number) {
  const spots = Array.from({ length: POINTS }, (_, i) => {
    if (i % 3) return land.anywhere(random);
    const reach = land.half * (i % 2 ? 1 : 1.2);
    return { x: (random() * 2 - 1) * reach, z: (random() * 2 - 1) * reach };
  });
  // Right at decks and at what stands there
  for (const deck of land.decks)
    for (let i = 0; i < 20; i++)
      spots.push({ x: deck.x + (random() * 2 - 1) * deck.length, z: deck.z + (random() * 2 - 1) * deck.length });
  for (const prop of land.props.filter((_, i) => i % 9 === 0 || i < 120))
    spots.push({ x: prop.x + (random() - 0.5) * 3, z: prop.z + (random() - 0.5) * 3 });
  sheet.add(
    'points',
    spots.flatMap((spot) => {
      // Some questions are asked with a Vector3, which has half of the digits
      const [x, z] = [Math.fround(spot.x), Math.fround(spot.z)];
      const low = Math.fround(land.terrainHeight(x, z) + random() * 2 - 0.5);
      const surface = surfaces.surfaceAt(land, x, z, low, 0.2);
      const fire = land.fireNear(x, z);
      const bank = land.river?.bank(x, z, []);
      const near = land.river?.near(x, z);
      return [
        x,
        z,
        low,
        land.coastDistance(x, z),
        land.beachHeight(x, z),
        land.terrainHeight(x, z),
        land.floorHeight(x, z),
        land.floorHeight(x, z, low),
        Number(land.isDeep(x, z)),
        land.pathDistance(x, z),
        land.bareDistance(x, z),
        land.onStrand(x, z),
        land.campDistance(x, z),
        land.woods(x, z),
        land.outAtSea(x, z),
        Number(land.isBlocked(x, z)),
        land.fires.indexOf(fire),
        land.inSpring({ x, y: low, z }),
        land.near(x, z).length,
        Number(land.isHome({ x, z })),
        land.deckAt(x, z) ? land.decks.indexOf(land.deckAt(x, z)!) : -1,
        orElse(bank?.away, 1000),
        orElse(bank?.banks, 1000),
        orElse(near?.distance, 1000),
        orElse(near?.along, 1000),
        orElse(near?.width, 1000),
        surface.height,
        surface.prop ? land.props.indexOf(surface.prop) : -1,
        Math.min(1000, surfaces.ceilingAt(land, x, z, low)),
        Number(surfaces.isUnderRoof(land, x, z)),
        Number(surfaces.isUnderTent(land, x, z, 0.3)),
        Number(surfaces.hasRoofAbove(land, { x, y: low, z })),
        Number(surfaces.isInFire(land, { x, y: low, z })),
        orElse(surfaces.planksOver(land, { x, y: low, z }, 0.4), 1000),
        Number(isReachable(land, x, low, z)),
        Number(canFlyTo(land, x, z)),
        Number(isInFlight(land, x, (low - 1) * 60, z)),
        Number(hasSnow(land, 'winter', { x, y: low, z })),
        Number(hasFish(land, { x, z })),
      ];
    }),
  );
  const out = Array.from({ length: 24 }, () => {
    const turn = random() * Math.PI * 2;
    const away = land.half * (0.4 + random() * 0.6);
    return { x: Math.sin(turn) * away, z: Math.cos(turn) * away };
  });
  sheet.add(
    'shores',
    out.flatMap(({ x, z }) => {
      const shore = land.shoreNear(x, z);
      return [x, z, shore.x, shore.z];
    }),
  );
  sheet.add(
    'buoys',
    land.buoys(7).flatMap(({ x, z }) => [x, z]),
  );
}

/** Players who wander around without looking where they go, from all kinds of places. */
function walk(land: Land, sheet: Sheet, random: () => number) {
  const extras = new Extras(land);
  const starts = [
    land.spawn,
    ...land.decks,
    ...land.props.filter(({ kind }) => ['shelter', 'tent', 'wreck', 'oldTree', 'table', 'rack'].includes(kind)),
    ...land.springs,
  ];
  const inputs: number[] = [];
  const states: number[] = [];
  for (let walk = 0; walk < WALKS; walk++) {
    const start = walk % 4 === 3 ? land.anywhere(random) : starts[Math.floor(random() * starts.length)]!;
    const [x, z] = [start.x + random() * 2 - 1, start.z + random() * 2 - 1];
    const y = land.floorHeight(x, z) + (walk % 5 === 4 ? 3 : 0);
    const body = { x, y, z, ...STANDING, grounded: walk % 5 !== 4 };
    const floats = walk % 3 === 1;
    const season = walk % 2 ? SEASONS[walk % SEASONS.length]! : null;
    const others = season ? extras.in(season) : [];
    inputs.push(x, y, z, Number(floats), season ? SEASONS.indexOf(season) : -1);
    let turn = random() * Math.PI * 2;
    for (let i = 0; i < STEPS; i++) {
      if (random() < 0.03) turn = random() * Math.PI * 2;
      turn += (random() - 0.5) * 0.2;
      const strength = random() < 0.05 ? 0 : 1;
      const input = {
        x: Math.sin(turn) * strength,
        z: Math.cos(turn) * strength,
        run: random() < 0.7,
        jump: random() < 0.04,
        floats,
        isCold: walk % 7 === 6,
      };
      const seconds = 1 / 60 + (random() < 0.1 ? random() * 0.03 : 0);
      inputs.push(input.x, input.z, Number(input.run), Number(input.jump), seconds);
      step(land, body, input, seconds, others);
      states.push(body.x, body.y, body.z, body.rise, Number(body.grounded), body.vx, body.vz, body.pace);
    }
  }
  sheet.say('walks', { count: WALKS, steps: STEPS });
  sheet.add('inputs', inputs);
  sheet.add('states', states);
}

function throwBalls(land: Land, sheet: Sheet, random: () => number) {
  const hits = ['solid', 'branches', 'water'];
  sheet.add(
    'throws',
    Array.from({ length: THROWS }, () => {
      const at = random() < 0.5 ? land.anywhere(random) : land.props[Math.floor(random() * land.props.length)]!;
      const [x, z] = [at.x + random() * 6 - 3, at.z + random() * 6 - 3];
      const from = { x: Math.fround(x), y: Math.fround(land.terrainHeight(x, z) + 0.95), z: Math.fround(z) };
      const [turn, up] = [random() * Math.PI * 2, random() * 1.2 - 0.1];
      const flat = Math.cos(up) * SNOWBALL.speed;
      const velocity = {
        x: Math.fround(Math.sin(turn) * flat),
        y: Math.fround(Math.sin(up) * SNOWBALL.speed),
        z: Math.fround(Math.cos(turn) * flat),
      };
      const { time, at: end, hit } = landingOf(land, { from, velocity });
      return [from.x, from.y, from.z, velocity.x, velocity.y, velocity.z, time, end.x, end.y, end.z, hits.indexOf(hit)];
    }).flat(),
  );
}

async function write(size: string, seed: number) {
  const land = new Land({ size, seed } as never) as Land;
  const sheet = new Sheet();
  const random = createRandom(seed ^ 0x5eed);
  sheet.say('size', size);
  sheet.say('seed', seed);
  sheet.say('character', land.character);
  sheet.say(
    'kinds',
    land.props.map(({ kind }) => kind),
  );
  sheet.say(
    'boards',
    land.props.flatMap(({ kind, boards }) => (kind === 'sign' ? [boards] : [])),
  );
  sheet.say(
    'ways',
    land.ways.map(({ to }) => to),
  );
  sheet.say(
    'hangouts',
    land.hangouts.map(({ kind }) => kind),
  );
  sheet.say(
    'spots',
    land.spots.map(({ kind }) => kind),
  );
  sheet.say(
    'decks',
    land.decks.map(({ kind }) => kind),
  );
  sheet.add('camp', [land.spawn.x, land.spawn.z, land.heading, land.area, land.clearing, land.half]);
  const { snowman, tree, canes } = land.winter;
  sheet.add(
    'winter',
    [snowman, tree, ...canes].flatMap(({ x, z }) => [x, z]),
  );
  sheet.add(
    'fires',
    land.fires.flatMap(({ x, z }) => [x, z]),
  );
  sheet.add(
    'hangouts',
    land.hangouts.flatMap(({ x, z, heading, clearing }) => [x, z, heading, clearing]),
  );
  sheet.add(
    'spots',
    land.spots.flatMap(({ x, z, heading, isApart }) => [x, z, heading, Number(isApart)]),
  );
  sheet.add(
    'springs',
    land.springs.flatMap(({ x, z, water }) => [x, z, water]),
  );
  sheet.add(
    'decks',
    land.decks.flatMap(({ x, z, rotation, length, half, top, arch }) => [x, z, rotation, length, half, top, arch]),
  );
  sheet.add(
    'ways',
    land.ways.flatMap(({ half, spots }) => [half, spots.length, ...spots.flatMap(({ x, z }) => [x, z])]),
  );
  sheet.add(
    'bends',
    (land.river?.bends ?? []).flatMap(({ x, z, width, along, turn }) => [x, z, width, along, turn]),
  );
  sheet.add('pond', land.river?.pond ? [land.river.pond.x, land.river.pond.z, land.river.pond.radius] : []);
  sheet.add('props', propsOf(land.props));
  sheet.add(
    'racks',
    land.racks.map((rack) => land.props.indexOf(rack)),
  );
  const extras = new Extras(land);
  const seasonal = SEASONS.flatMap((season) => [...extras.in(season)]);
  sheet.say(
    'extraKinds',
    seasonal.map(({ kind }) => kind),
  );
  sheet.add('extras', propsOf(seasonal));
  ask(land, sheet, random);
  walk(land, sheet, random);
  throwBalls(land, sheet, random);
  if (isWhole) {
    const side = land.half * 4 + 1;
    const at = (get: (x: number, z: number) => number) =>
      Array.from({ length: side * side }, (_, i) =>
        get((i % side) * 0.5 - land.half, Math.floor(i / side) * 0.5 - land.half),
      );
    sheet.add(
      'wholeTerrain',
      at((x, z) => land.terrainHeight(x, z)),
    );
    sheet.add(
      'wholeBeach',
      at((x, z) => land.beachHeight(x, z)),
    );
    sheet.add(
      'wholeCoast',
      at((x, z) => land.coastDistance(x, z)),
    );
    sheet.add(
      'wholePaths',
      at((x, z) => land.pathDistance(x, z)),
    );
    sheet.add(
      'wholeBare',
      at((x, z) => land.bareDistance(x, z)),
    );
  }
  await sheet.write(join(folder, `land-${size}-${seed}.bin`));
  console.log(`${size}:${seed} ${land.props.length} things`);
}

for (const one of picked.length ? picked : USUAL) {
  const [size = '', seed = ''] = one.split(':');
  await write(size, Number(seed));
}

// The sums everything else is made of
if (!picked.length) {
  const sheet = new Sheet();
  const random = createRandom(1);
  sheet.say('kinds', SEASONAL_KINDS);
  sheet.add(
    'exact',
    Array.from({ length: 4000 }, () => {
      const [x, y] = [(random() - 0.5) * 200, (random() - 0.5) * 20];
      return [
        x,
        y,
        exact.sin(x),
        exact.cos(x),
        exact.atan2(y, x),
        exact.exp(-Math.abs(x)),
        exact.exp(y / 20),
        exact.hypot(x, y),
      ];
    }).flat(),
  );
  sheet.add('rocks', ROCKS.flat());
  await sheet.write(join(folder, 'land-sums.bin'));
}
