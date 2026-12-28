import { describe, expect, test } from 'bun:test';
import * as THREE from 'three';

import { SPECIES } from '@campfire/shared';

import { backpackStrap, backsOf } from '../backs';
import { earsAside, headField, JOINTS, TORSO } from '../cat-shapes';
import { flares, laterGarments } from '../garments';
import { ball, join, mirrored } from '../sculpt';
import { onto } from '../sewing';
import { FACES, straps } from './faces';
import { PIECES } from './hats';
import { groundOf } from './kit';

/** How far into the fur a strap goes with its edges, and how much further it may, or its top may be off it than it's thick, in metres. */
const [SUNK, DEEPER, OFF] = [0.005, 0.0015, 0.002];
/** Rough shapes have straps that are thicker by this much, and the roughest a ridge. */
const THICKER = [1, 1.1, 1.65];
/** How far above the end of a strap what holds it may be, in metres. */
const HELD = 0.12;
const BOTH_SIDES = new THREE.MeshBasicMaterial({ side: THREE.DoubleSide });

const noShape = () => new THREE.BufferGeometry();
function spotsOf(shape: THREE.BufferGeometry) {
  const position = shape.getAttribute('position');
  return Array.from({ length: position.count }, (_, i) => new THREE.Vector3().fromBufferAttribute(position, i));
}

describe('straps of drafts', () => {
  for (const level of [0, 1, 2]) {
    test(`lie on every head at level ${level}`, () => {
      Reflect.set(globalThis, 'draftLevel', level);
      const wrong: string[] = [];
      for (const species of SPECIES) {
        for (const make of Object.values({ ...FACES, ...PIECES })) {
          straps.length = 0;
          const pieces = make(species);
          for (const { shape, thick, ends, kind: name, ground = groundOf(species), sink = SUNK } of straps) {
            const whole = headField(species, true);
            const spots = spotsOf(shape);
            const far = spots.map(({ x, y, z }) => ground(x, y, z));
            const [low, high] = [Math.min(...far), Math.max(...far)];
            if (low < -sink - DEEPER || high > thick * THICKER[level]! + OFF)
              wrong.push(`${name} ${species}: ${low} to ${high}`);
            // No ear that grows out of the top of a head is in its way
            const top = spots.filter((_, i) => far[i]! > thick * 0.6);
            if (!earsAside(species) && top.some(({ x, y, z }) => whole(x, y, z) < 0))
              wrong.push(`${name} ${species}: in an ear`);
            // Straight out from both of its ends there's a mask, or a cup
            const holders = pieces.filter((piece) => piece.getAttribute('position').count !== spots.length);
            for (const end of ends) {
              const { at, out } = onto(ground, end, 0);
              const ray = new THREE.Raycaster(at, out, 0, HELD);
              const isHeld = holders.some((piece) => ray.intersectObject(new THREE.Mesh(piece, BOTH_SIDES)).length > 0);
              if (!isHeld) wrong.push(`${name} ${species}: ends in nothing`);
            }
          }
          expect(pieces.length).toBeGreaterThan(0);
        }
      }
      Reflect.set(globalThis, 'draftLevel', 0);
      expect(wrong).toEqual([]);
    }, 60_000);
  }
});

/** Corners across a band, from one edge to the other: the outermost ones are in the fur. */
const ACROSS = 7;
/** How much wider or narrower it may get, as a share, and how sharply its edges may turn from one row to the next, in degrees. */
const [WIDER, SHARPEST] = [0.12, 32];
test('the straps of the backpack are as wide all along, without a corner', () => {
  const shoulders = join(0.03, TORSO, mirrored(ball(JOINTS.leftArm, [0.062, 0.062, 0.062])));
  const shape = backpackStrap(shoulders, 1);
  const spots = spotsOf(shape);
  const rows = Array.from({ length: shape.userData.rows }, (_, i) => [spots[i * ACROSS + 1]!, spots[i * ACROSS + 5]!]);
  const widths = rows.map(([a, b]) => a!.distanceTo(b!));
  const middle = widths.toSorted((a, b) => a - b)[widths.length >> 1]!;
  expect(Math.min(...widths) / middle).toBeGreaterThan(1 - WIDER);
  expect(Math.max(...widths) / middle).toBeLessThan(1 + WIDER);
  for (const side of [0, 1]) {
    const turns = rows.slice(1, -1).map(([...row], i) => {
      const before = row[side]!.clone().sub(rows[i]![side]!);
      return THREE.MathUtils.radToDeg(before.angleTo(rows[i + 2]![side]!.clone().sub(row[side]!)));
    });
    expect(Math.max(...turns)).toBeLessThan(SHARPEST);
  }
  const far = spots.slice(0, rows.length * ACROSS).map(({ x, y, z }) => shoulders(x, y, z));
  expect(Math.min(...far)).toBeGreaterThan(-SUNK);
  expect(Math.max(...far)).toBeLessThan(0.013);
});

/** How many directions around, and how many heights from a waist to a hem. */
const [WAYS, HEIGHTS] = [72, 16];
/** As close as a shape's surface is found, in metres. */
const EXACT = 1e-5;
test('what hangs with a flare goes out more and more towards its hem, and never bulges', () => {
  const field = () => 1;
  const tools = {
    SHOULDERS: field,
    BIB: field,
    STRAPS: field,
    HEM: () => 0,
    HOOD_FRONT: 0,
    HOOD_HIGH: 0,
    HOOD_BACK: 0,
  };
  const makers = { trouserLeg: () => field, sewnOn: () => field, top: () => field, step: () => 0 };
  const shapes = { hem: noShape, wrist: noShape, sculptThing: noShape, sculptArm: noShape };
  laterGarments({ ...tools, ...makers, ...shapes });
  backsOf(field);
  expect(Object.keys(flares).toSorted()).toEqual(['cape', 'coat', 'pinafore', 'robe']);
  const wrong: string[] = [];
  for (const [name, { far, from, to }] of Object.entries(flares)) {
    for (let i = 0; i < WAYS; i++) {
      const angle = (i / WAYS) * Math.PI * 2;
      const out = Array.from({ length: HEIGHTS + 1 }, (_, k) => far(angle, from + ((to(angle) - from) * k) / HEIGHTS));
      const steps = out.slice(1).map((one, k) => one - out[k]!);
      if (steps.some((step) => step < -EXACT)) wrong.push(`${name} at ${i}: goes in`);
      if (steps.some((step, k) => k && step < steps[k - 1]! - EXACT)) wrong.push(`${name} at ${i}: bulges`);
      if (out.at(-1)! < Math.max(...out)) wrong.push(`${name} at ${i}: isn't widest at its hem`);
    }
  }
  expect(wrong).toEqual([]);
});
