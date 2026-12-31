import { describe, expect, test } from 'bun:test';

import { EVERYONES_CAMP, landOf } from '../camps/camps';
import { BRIDGE, DOCK, DOCK_LENGTHS } from './deck';
import { CELL } from './field';
import { CAMPFIRE, GOAL_NAMES, ISLAND_SIZES, Land, SEA_REACH, SPOTS, WADE_DEPTH } from './land';
import { beside, seenFrom, type Point } from './props';
import { ROCKS } from './rock';
import { SPOT_KINDS, SPRING, STONES } from './spots';

const LANDS = [
  ...Array.from({ length: 12 }, (_, i) => new Land({ size: 'medium', seed: 7 + i * 1009 })),
  ...[3, 8, 21].map((seed) => new Land({ size: 'small', seed })),
  ...[3, 8, 21].map((seed) => new Land({ size: 'large', seed })),
  new Land({ size: 'huge', seed: 4 }),
];
const each = LANDS.map((land) => [`${land.size} ${land.seed}`, land] as const);

/** Whether a spot is on an island of its own, which nobody walks to. */
const isOnIsle = (land: Land, { x, z }: Point) =>
  land.spots.some((spot) => spot.isApart && Math.hypot(spot.x - x, spot.z - z) < 22);

test('islands of every size have more land than smaller ones', () => {
  const areas = ISLAND_SIZES.map((size) => new Land({ size, seed: 5 }).area);
  expect(areas).toEqual(areas.toSorted((a, b) => a - b));
  expect((areas.at(-1) ?? 0) / (areas[0] ?? 1)).toBeGreaterThan(2.5);
});

test('the same seed makes the same island, and another one another', () => {
  const [a, b, c] = [1, 1, 2].map((seed) => new Land({ size: 'medium', seed }));
  expect(a?.props).toEqual(b?.props ?? []);
  expect(a?.decks).toEqual(b?.decks ?? []);
  expect(a?.terrainHeight(31.7, -12.3)).toBe(b?.terrainHeight(31.7, -12.3) ?? 0);
  expect(a?.props).not.toEqual(c?.props ?? []);
});

describe.each(each)('the island of %s', (_, land) => {
  const all = (kind: string) => land.props.filter((prop) => prop.kind === kind);

  test('has small trees around its woods and big ones in the middle, with room to get around each', () => {
    const pines = all('pine');
    const sizeWhere = (is: (depth: number) => boolean) => {
      const some = pines.filter(({ x, z }) => is(land.woods(x, z)));
      return some.reduce((sum, { scale }) => sum + scale, 0) / some.length;
    };
    expect(sizeWhere((depth) => depth < 0.4)).toBeLessThan(0.65);
    expect(sizeWhere((depth) => depth > 0.9)).toBeGreaterThan(1);
    expect(pines.filter(({ scale }) => scale < 0.7).length).toBeGreaterThan(pines.length / 10);
    // Nobody can walk below the branches of a small one
    expect(pines.every(({ scale, radius }) => radius > 0.44 * scale && (scale > 0.6 || radius > 0.85 * scale))).toBe(
      true,
    );
  });

  test('has its trees and rocks, all on dry land and out of the river', () => {
    const pines = all('pine');
    expect(pines.length).toBeGreaterThan(90);
    // They stand in groups, with clearings in between
    expect(pines.every(({ x, z }) => land.woods(x, z) > 0)).toBe(true);
    expect(pines.filter(({ x, z }) => land.woods(x, z) > 0.5).length).toBeGreaterThan(pines.length * 0.75);
    expect(all('rock').length).toBeGreaterThan(15);
    expect(new Set(all('rock').map(({ shape }) => shape)).size).toBe(ROCKS.length);
    expect(all('oak').length).toBeGreaterThan(15);
    for (const { kind, y } of land.props) if (kind !== 'post') expect(y).toBeGreaterThan(0);
  });

  test('has sea all around, deep enough that nobody walks off the map', () => {
    for (let i = -land.half; i <= land.half; i += 2) {
      for (const [x, z] of [
        [i, -land.half],
        [i, land.half],
        [-land.half, i],
        [land.half, i],
      ] as const) {
        expect(land.terrainHeight(x, z)).toBeLessThan(-2);
        expect(land.isDeep(x, z)).toBe(true);
      }
    }
  });

  test('has buoys all around it, evenly apart and never close to the coast', () => {
    const buoys = land.buoys(9);
    expect(buoys.length).toBeGreaterThan(40);
    buoys.forEach((buoy, i) => {
      const next = buoys[(i + 1) % buoys.length] ?? buoy;
      expect(Math.abs(Math.hypot(next.x - buoy.x, next.z - buoy.z) - 9)).toBeLessThan(0.6);
      expect(land.outAtSea(buoy.x, buoy.z)).toBeCloseTo(SEA_REACH + 0.7, 5);
      expect(land.isDeep(buoy.x, buoy.z)).toBe(true);
    });
  });

  test('has a camp on level, dry and free ground, to start on', () => {
    expect(land.isBlocked(land.spawn.x, land.spawn.z)).toBe(false);
    for (let angle = 0; angle < Math.PI * 2; angle += 0.2)
      for (const distance of [2, 5, 8]) {
        const { x, z } = beside({ x: 0, z: 0 }, angle, distance);
        expect(Math.abs(land.terrainHeight(x, z) - 1.6)).toBeLessThan(0.25);
      }
  });

  test('has nothing of the camp in the way of its ways', () => {
    const tents = land.props.filter(({ kind }) => kind === 'tent');
    expect(tents.length).toBeGreaterThanOrEqual(SPOTS.tents.length);
    // Those of the smaller camps too
    for (const { x, z } of tents) expect(land.isOnPath(x, z, 2.4)).toBe(false);
    const { snowman, tree, canes } = land.winter;
    for (const { x, z } of [snowman, tree, ...canes]) expect(land.isOnPath(x, z, 0.5)).toBe(false);
  });

  test('has free ways, the first one to a dock that meets the beach', () => {
    for (const prop of land.props) {
      if (prop.kind === 'pine' || prop.kind === 'rock') expect(land.isOnPath(prop.x, prop.z, prop.radius)).toBe(false);
    }
    expect(land.ways[0]?.to).toBe('dock');
    const [dock] = land.decks;
    if (!dock) throw new Error('No dock');
    const at = (along: number) => beside(dock, dock.rotation, along);
    const [before, end] = [at(-0.1), at(dock.length - 1)];
    expect(land.terrainHeight(before.x, before.z)).toBeGreaterThan(DOCK.top - 0.45);
    expect(land.isOnPath(before.x, before.z)).toBe(true);
    expect(land.floorHeight(end.x, end.z)).toBe(DOCK.top);
    expect(land.terrainHeight(end.x, end.z)).toBeLessThan(-1);
    const isle = land.spots.filter(({ isApart }) => isApart);
    expect(land.racks.length).toBe(land.decks.filter(({ kind }) => kind === 'dock').length + isle.length);
  });

  test('has docks into deep water, each on a side of its own', () => {
    const docks = land.decks.filter(({ kind }) => kind === 'dock');
    expect(docks.length).toBeLessThanOrEqual({ small: 1, medium: 1, large: 2, huge: 3 }[land.size]);
    const big = docks.filter(({ length }) => length === Math.max(...DOCK_LENGTHS));
    if (land.size === 'small' || land.size === 'medium') expect(big).toEqual([]);
    for (const dock of docks) {
      expect(DOCK_LENGTHS).toContain(dock.length);
      const end = beside(dock, dock.rotation, dock.length - 0.5);
      expect(land.terrainHeight(end.x, end.z)).toBeLessThan(-WADE_DEPTH);
      for (const other of docks) {
        if (other === dock) continue;
        const apart = Math.abs(Math.atan2(dock.x, dock.z) - Math.atan2(other.x, other.z));
        expect(Math.min(apart, Math.PI * 2 - apart)).toBeGreaterThan(Math.PI / 2);
      }
    }
  });

  test('has bridges over water, with both ends on the ground', () => {
    const bridges = land.decks.filter(({ kind }) => kind === 'bridge');
    for (const bridge of bridges) {
      const at = (along: number) => beside(bridge, bridge.rotation, along);
      const middle = at(BRIDGE.length / 2);
      expect(land.terrainHeight(middle.x, middle.z)).toBeLessThan(-0.35);
      expect(land.terrainHeight(middle.x, middle.z)).toBeGreaterThan(-WADE_DEPTH);
      expect(land.isOnPath(middle.x, middle.z)).toBe(true);
      for (const along of [0, BRIDGE.length]) {
        const end = at(along);
        expect(Math.abs(land.terrainHeight(end.x, end.z) - BRIDGE.top)).toBeLessThan(0.2);
      }
    }
  });

  test('can be walked on nearly everywhere from the camp', () => {
    let [dry, home] = [0, 0];
    for (let x = -land.half; x < land.half; x += 3) {
      for (let z = -land.half; z < land.half; z += 3) {
        if (land.terrainHeight(x, z) < 0.5 || isOnIsle(land, { x, z })) continue;
        dry++;
        home += Number(land.isHome({ x, z }));
      }
    }
    expect(home / dry).toBeGreaterThan(0.85);
  });
});

test('the ground is made of the triangles that it is drawn as', () => {
  const [land] = LANDS;
  if (!land) throw new Error('No island');
  // Halfway between three corners of a square
  const [x, z] = [20 + CELL / 3, 14 + CELL / 3];
  const corners = [land.terrainHeight(20, 14), land.terrainHeight(20 + CELL, 14), land.terrainHeight(20, 14 + CELL)];
  expect(land.terrainHeight(x, z)).toBeCloseTo(
    corners.reduce((sum, height) => sum + height / 3, 0),
    5,
  );
});

describe('smaller camps', () => {
  const hub = new Land(landOf(EVERYONES_CAMP));

  test("everyone's island has all of them, each with a fire and a way that leads there", () => {
    expect(hub.hangouts.map(({ kind }) => kind).toSorted()).toEqual(['cove', 'grove', 'isle', 'lookout', 'meadow']);
    expect(hub.fires).toHaveLength(6);
    expect(hub.props.filter(({ kind }) => kind === 'campfire').map(({ x, z }) => ({ x, z }))).toEqual(
      hub.fires.map(({ x, z }) => ({ x, z })),
    );
    for (const { kind, heading, clearing, ...at } of hub.hangouts.filter(({ kind }) => kind !== 'isle')) {
      expect(hub.ways.some(({ to }) => to === kind)).toBe(true);
      expect(hub.isHome(beside(at, heading, clearing))).toBe(true);
      expect(hub.fireNear(at.x + 1, at.z)).toMatchObject(at);
    }
  });

  test('the cove is on the sand, with the sea in front of it', () => {
    const cove = hub.hangouts.find(({ kind }) => kind === 'cove');
    if (!cove) throw new Error('No cove');
    expect(hub.terrainHeight(cove.x, cove.z)).toBeLessThan(1);
    const sea = beside(cove, cove.heading + Math.PI, 14);
    expect(hub.terrainHeight(sea.x, sea.z)).toBeLessThan(0);
  });

  test('camps of their own have only the one in the middle, and one on an isle if there is one', () => {
    for (const land of LANDS.filter(({ size }) => size === 'small' || size === 'medium')) {
      const isle = land.hangouts.filter(({ kind }) => kind === 'isle');
      expect(land.fires).toEqual([CAMPFIRE, ...isle]);
      expect(isle).toHaveLength(land.spots.filter(({ isApart }) => isApart).length);
    }
  });
});

test('nearly every island has a bridge', () => {
  const without = LANDS.filter(({ decks }) => decks.every(({ kind }) => kind !== 'bridge'));
  expect(without.length).toBeLessThanOrEqual(2);
});

describe('places to find', () => {
  const found = LANDS.flatMap((land) => land.spots.map((spot) => ({ land, spot })));

  test('are on every island, more of them on larger ones, and none of them twice', () => {
    for (const land of LANDS) {
      const kinds = land.spots.map(({ kind }) => kind);
      expect(new Set(kinds).size).toBe(kinds.length);
      expect(kinds.length).toBeGreaterThan({ small: 0, medium: 1, large: 2, huge: 3 }[land.size]);
    }
    expect(new Set(found.map(({ spot }) => spot.kind)).size).toBe(SPOT_KINDS.length);
  });

  test('have a way that leads there, or are only for those who swim', () => {
    expect(found.some(({ spot }) => spot.isApart)).toBe(true);
    for (const { land, spot } of found) {
      const way = land.ways.find(({ to }) => to === spot.kind);
      if (spot.isApart) {
        expect(way).toBeUndefined();
        expect(land.isHome(spot)).toBe(false);
        // Everyone there can get back
        expect(land.racks.some((rack) => Math.hypot(rack.x - spot.x, rack.z - spot.z) < 22)).toBe(true);
      } else {
        const end = way?.spots.at(-1);
        expect(end && land.isHome(end) && Math.hypot(end.x - spot.x, end.z - spot.z)).toBeLessThan(6);
      }
      expect(land.terrainHeight(spot.x, spot.z)).toBeGreaterThan(spot.kind === 'wreck' ? 0 : 0.3);
    }
  });

  test('have what makes them special', () => {
    for (const { land, spot } of found) {
      const near = (kind: string, within: number) =>
        land.props.filter((prop) => prop.kind === kind && Math.hypot(prop.x - spot.x, prop.z - spot.z) < within);
      if (spot.kind === 'birches') expect(near('birch', 16).length).toBeGreaterThan(12);
      if (spot.kind === 'stones') expect(near('stone', 5)).toHaveLength(STONES.count);
      if (spot.kind === 'oldTree' || spot.kind === 'lighthouse' || spot.kind === 'wreck')
        expect(near(spot.kind, 0.1)).toHaveLength(1);
    }
  });

  test('a hot spring is deep enough to sit in, everywhere up to its edge', () => {
    const springs = LANDS.flatMap((land) => land.springs.map((spring) => ({ land, spring })));
    expect(springs.length).toBeGreaterThan(2);
    for (const { land, spring } of springs) {
      const depth = (turn: number, away: number) => {
        const { x, z } = beside(spring, turn, away);
        return land.inSpring({ x, y: land.terrainHeight(x, z), z });
      };
      expect(depth(0, 0)).toBeCloseTo(SPRING.deep, 1);
      for (let turn = 0; turn < 6; turn += 0.5) {
        expect(depth(turn, 1)).toBeGreaterThan(0.25);
        expect(depth(turn, SPRING.radius + 1.2)).toBe(0);
      }
    }
  });
});

test('nobody needs signs for what they can see from there', () => {
  const signs = LANDS.flatMap((land) =>
    land.props.filter(({ kind }) => kind === 'sign').map((sign) => ({ land, sign })),
  );
  expect(signs.length).toBeGreaterThan(LANDS.length);
  for (const { land, sign } of signs) {
    const ends = (name: string) =>
      land.ways.filter(({ to }) => GOAL_NAMES[to] === name).map(({ spots }) => spots.at(-1));
    const isFar = (sign.boards ?? []).some(({ name }) =>
      ends(name).some((end) => end && Math.hypot(end.x - sign.x, end.z - sign.z) > 15),
    );
    expect(isFar).toBe(true);
  }
});

test('left and right on signs are where the ways go', () => {
  let count = 0;
  for (const land of LANDS) {
    for (const sign of land.props.filter(({ kind }) => kind === 'sign')) {
      const boards = sign.boards ?? [];
      expect(boards.length).toBeLessThan(6);
      const away = (spot: Point) => Math.hypot(spot.x - sign.x, spot.z - sign.z);
      /** How far to the left of the sign the way is that begins there, a few metres later. */
      const side = (name: string) => {
        const ways = land.ways
          .filter(({ to }) => GOAL_NAMES[to] === name)
          .map(({ spots }) => {
            const steps = spots.flatMap((spot, i) => {
              const from = spots[i - 1] ?? spot;
              const count = Math.ceil(Math.hypot(spot.x - from.x, spot.z - from.z)) || 1;
              return Array.from({ length: count }, (_, k) => ({
                x: from.x + ((spot.x - from.x) * k) / count,
                z: from.z + ((spot.z - from.z) * k) / count,
              }));
            });
            const next = steps.reduce((best, step, i) => (away(step) < away(steps[best] ?? step) ? i : best), 0);
            return { closest: away(steps[next] ?? CAMPFIRE), later: steps[Math.min(steps.length - 1, next + 9)] };
          })
          .sort((a, b) => a.closest - b.closest);
        return seenFrom(sign, sign.rotation, ways[0]?.later ?? CAMPFIRE).across;
      };
      for (const left of boards.filter(({ way }) => way === 'left')) {
        for (const right of boards.filter(({ way }) => way === 'right')) {
          if (left.name === right.name) continue;
          expect(side(left.name)).toBeGreaterThan(side(right.name));
          count++;
        }
      }
    }
  }
  expect(count).toBeGreaterThan(10);
});

test('ways that meet begin as one, so that none of them only goes around something', () => {
  for (const { ways } of LANDS)
    for (const way of ways)
      for (const other of ways) {
        const isOn = way.spots.map((spot) => other.spots.some((one) => one.x === spot.x && one.z === spot.z));
        const last = isOn.lastIndexOf(true);
        // Where they part, corners are cut in another way
        if (last > 8) expect(isOn.slice(0, last - 8)).not.toContain(false);
      }
});

test('bare ground is uneven, but never far from the ways and clearings that are kept free', () => {
  const land = new Land({ size: 'medium', seed: 5 });
  const edges = Array.from({ length: 48 }, (_, i) => {
    const turn = (i / 48) * Math.PI * 2;
    let out = 3;
    while (out < 20 && land.bareDistance(Math.sin(turn) * out, Math.cos(turn) * out) < 0) out += 0.1;
    return out;
  }).filter((out) => out < 12);
  expect(Math.max(...edges) - Math.min(...edges)).toBeGreaterThan(1);
  expect(Math.min(...edges)).toBeGreaterThan(land.clearing * 0.75);
  for (const { spots } of land.ways)
    for (const { x, z } of spots.slice(4, -4)) expect(land.bareDistance(x, z)).toBeLessThan(0.6);
});

test('rivers flow into the sea, not along the beach, and deep water is always a part of it', () => {
  for (const land of LANDS) {
    const close = land.river?.bends.filter(({ x, z }) => Math.abs(land.coastDistance(x, z) + 6) < 8) ?? [];
    // Up to two mouths
    expect(close.length * 2.5).toBeLessThan(55);
    const bay = land.river?.bends.filter(({ x, z }) => land.coastDistance(x, z) < -8 && land.isDeep(x, z)) ?? [];
    expect(bay).toEqual([]);
  }
});
