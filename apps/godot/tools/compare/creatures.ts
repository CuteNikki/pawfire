// bun tools/compare/creatures.ts: where Pawfire's own code has the animals of the hub go, for tests/creatures.gd to compare with
import { Creatures } from '../../../pawfire/apps/game/src/game/creatures';
import { land } from '../../../pawfire/apps/game/src/game/here';
import { onGround } from '../../../pawfire/apps/game/src/game/scatter';
import { write } from './write';

const TIMES = [0, 100, 5000.5, 123456.7];
const round = (value: number) => Math.round(value * 1e4) / 1e4;
const xyz = ({ x, y, z }: { x: number; y: number; z: number }) => [x, y, z].map(round);

// All over the meadow around the camp
const flowers = Array.from({ length: 800 }, (_, i) =>
  onGround(land.spawn.x + Math.sin(i * 2.4) * i * 0.04, land.spawn.z + Math.cos(i * 2.4) * i * 0.04),
);
const creatures = new Creatures(flowers) as any;
const trips: Record<string, unknown[]> = {};
for (const kind of ['butterflies', 'bees', 'dragonflies', 'birds', 'ladybugs'])
  trips[kind] = creatures[kind].animals.map(({ route, scale, bedtime }: any) => ({
    size: round(scale),
    bedtime: round(bedtime),
    at: TIMES.map((time) => {
      route.follow(time);
      return [...xyz(route.from), ...xyz(route.stop), round(route.done)];
    }),
  }));
write('creatures', { times: TIMES, flowers: flowers.map(({ x, y, z }) => [x, y, z]), trips });
