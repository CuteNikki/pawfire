import { expect, test } from 'bun:test';

import { HUB, Land, type LandSeed, type Point } from '@campfire/shared';

import { spawnPose } from './places';

const ARRIVALS = 40;
/** Where the camera is behind someone who has just come, how far the picture reaches to each side a metre ahead of it, and how close to its middle nothing tall may be. */
const BEHIND = 5;
const WIDE = 0.83 * 0.7;
/** Poles are thin, so only those that are this close to the camera are in the way. */
const POLES = 3;
const ISLANDS: LandSeed[] = [
  HUB,
  ...[1000, 8919, 40595, 56433, 72271, 151461].map((seed, i) => ({
    seed,
    size: (['small', 'medium', 'large'] as const)[i % 3]!,
  })),
];

/** The same numbers every time, from 0 to 1. */
function counted() {
  let count = 0;
  return () => (count = (count + 0.618034) % 1);
}

/** Whether the middle of something is in the picture in front of someone who looks at the fire, up to so far from the camera. */
function isInFront({ x, z }: Point, { x: hisX, z: hisZ }: Point, upTo = BEHIND) {
  const out = Math.hypot(hisX, hisZ);
  const [awayX, awayZ] = [hisX / out, hisZ / out];
  const ahead = BEHIND - (x - hisX) * awayX - (z - hisZ) * awayZ;
  return ahead > 0 && ahead < upTo && Math.abs((x - hisX) * awayZ - (z - hisZ) * awayX) < ahead * WIDE;
}

test('nobody arrives with a tent, a roof or a tree between them and their first look at the camp', () => {
  for (const island of ISLANDS) {
    const land = new Land(island);
    const tall = [
      ...land.props.filter(({ kind }) => ['tent', 'shelter', 'oldTree', 'sign'].includes(kind)),
      land.winter.tree,
    ];
    const random = counted();
    const spots = new Set<string>();
    for (let i = 0; i < ARRIVALS; i++) {
      const pose = spawnPose(land, [], random);
      expect(tall.filter((thing) => isInFront(thing, pose))).toEqual([]);
      expect(land.winter.canes.filter((pole) => isInFront(pole, pose, POLES))).toEqual([]);
      expect(land.isBlocked(pose.x, pose.z)).toBeFalse();
      spots.add(`${Math.round(pose.x)} ${Math.round(pose.z)}`);
    }
    // And not all of them at the same one
    expect(spots.size).toBeGreaterThan(5);
  }
});

test('a full camp still has room for everyone, apart from each other', () => {
  const land = new Land(HUB);
  const random = counted();
  const there: Point[] = [];
  for (let i = 0; i < 100; i++) there.push(spawnPose(land, there, random));
  for (const one of there)
    for (const other of there)
      if (one !== other) expect(Math.hypot(one.x - other.x, one.z - other.z)).toBeGreaterThanOrEqual(1);
});
