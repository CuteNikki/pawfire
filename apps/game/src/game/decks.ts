import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { archAt, BEAMS, between, BRIDGE, createRandom, DOCK, PLANK, postsAlong, type Deck } from '@campfire/shared';

import { painted } from './painted';
import { seeThrough, type Air } from './scatter';
import { snowy } from './settled';
import { makeOutline, outlined, toon } from './toon';
import { BARK } from './trees';

export const WOOD = { light: '#b98352', dark: '#96653f' };

/** Wood this many metres in front of the player gives way to them, and its lines a little further around. */
const CLEARS = { closest: 1, wider: 0.02 };

/** One plank after the other, none of them quite like the next one. */
function planks(random: () => number, { length, half, top }: Deck, size: number, heightAt: (along: number) => number) {
  const count = Math.round(length / size);
  const step = length / count;
  return Array.from({ length: count }, (_, i) => {
    const along = (i + 0.5) * step;
    const slope = (heightAt(along + 0.05) - heightAt(along - 0.05)) / 0.1;
    return painted(
      new THREE.BoxGeometry(half * 2 + between(random, 0, 0.16), PLANK, step - 0.05)
        .rotateY(between(random, -0.012, 0.012))
        .rotateX(-Math.atan(slope))
        .translate(between(random, -0.04, 0.04), top - PLANK / 2 + heightAt(along), along),
      new THREE.Color(WOOD.light).multiplyScalar(between(random, 0.88, 1.1)),
    );
  });
}

const post = (x: number, y: number, z: number, height: number, [thin, thick]: readonly [number, number]) =>
  painted(new THREE.CylinderGeometry(thin, thick, height, 9).translate(x, y - height / 2, z), BARK);

function makeDock(deck: Deck, random: () => number) {
  const { half, length, top } = deck;
  const high = BEAMS - PLANK;
  const beams = [-0.6, 0.6].map((part) =>
    painted(
      new THREE.BoxGeometry(0.16, high, length).translate(part * half, top - PLANK - high / 2, length / 2),
      WOOD.dark,
    ),
  );
  const { aside, radius } = DOCK.posts;
  const posts = postsAlong(deck).flatMap((along) =>
    [-1, 1].map((side) => post(side * (half + aside), top + 0.4, along, 5, [radius - 0.02, radius])),
  );
  return [...planks(random, deck, 0.5, () => 0), ...beams, ...posts];
}

/** An arch of planks from one bank to the other, with rails. */
function makeBridge(deck: Deck, random: () => number) {
  const { half, length, top } = deck;
  const heightAt = (along: number) => archAt(deck, along);
  /** A long piece of wood that follows the arch. */
  const bent = (x: number, y: number, [wide, high]: readonly [number, number], color: string, over = 0) => {
    const wood = new THREE.BoxGeometry(wide, high, length + over * 2, 1, 1, 20).translate(0, 0, length / 2);
    const position = wood.getAttribute('position');
    for (let i = 0; i < position.count; i++) position.setY(i, position.getY(i) + heightAt(position.getZ(i)));
    wood.computeVertexNormals();
    return painted(wood.translate(x, top + y, 0), color);
  };
  const { rail, thick } = BRIDGE;
  const sides = [-1, 1].flatMap((side) => {
    const x = side * (half - thick);
    const posts = Array.from({ length: 6 }, (_, i) => {
      const along = 0.25 + (i / 5) * (length - 0.5);
      const [height, isEnd] = [rail + 0.1, i === 0 || i === 5];
      const y = top + heightAt(along) + rail - 0.02 + (isEnd ? 0.1 : 0);
      const size = isEnd ? 0.085 : 0.055;
      const parts = [post(x, y, along, height + (isEnd ? 0.5 : 0), [size, size * 1.15])];
      if (isEnd) parts.push(painted(new THREE.SphereGeometry(0.115, 10, 7).translate(x, y + 0.05, along), WOOD.light));
      return parts;
    }).flat();
    return [
      bent(x, rail - 0.05, [thick * 2, 0.1], WOOD.light, 0.05),
      bent(x, rail * 0.48, [0.05, 0.07], WOOD.dark),
      bent(side * (half - 0.2), 0.08 - BEAMS, [0.17, 0.2], WOOD.dark),
      ...posts,
      // What holds it up at the banks
      ...[1.7, length - 1.7].map((along) =>
        post(side * (half - 0.2), top + heightAt(along) - 0.2, along, 2.4, [0.12, 0.14]),
      ),
    ];
  });
  return [...planks(random, deck, 0.36, heightAt), ...sides];
}

/** The model of a dock or a bridge. */
export function makeDeck(deck: Deck, index: number, air: Air) {
  const random = createRandom(8 + index);
  const parts = (deck.kind === 'dock' ? makeDock : makeBridge)(deck, random);
  const wood = seeThrough(snowy(toon({ vertexColors: true })), air, CLEARS.closest);
  const line = seeThrough(makeOutline(), air, CLEARS.closest, CLEARS.wider);
  const model = outlined(mergeGeometries(parts), wood, line, true);
  model.position.set(deck.x, 0, deck.z);
  model.rotation.y = deck.rotation;
  return model;
}
