import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import type { Prop } from '@campfire/shared';

import type { Bulb } from '../fairy-lights';
import { snowCapped } from '../settled';
import { outlined, toon } from '../toon';
import { isLongBranch, PINE_CORNERS, PINE_LAYERS, pineCorner, pineShape } from '../trees';
import { at, ball, CREAM, GOLD, part, placed, RED, standing, type Festivity } from './parts';
import { makeSnowman } from './winter';

const { cos, PI, sin } = Math;
const WARM = '#ffdf9a';

/** A striped stick with a hook at its end, that points towards -z. */
function makeCane() {
  const [height, hook, radius] = [2.75, 0.24, 0.062];
  const path = new THREE.CurvePath<THREE.Vector3>();
  path.add(new THREE.LineCurve3(at(0, -0.2, 0), at(0, height, 0)));
  const bend = Array.from({ length: 13 }, (_, i) => {
    const turn = (i / 12) * PI * 1.08;
    return at(0, height + sin(turn) * hook, -hook + cos(turn) * hook);
  });
  path.add(new THREE.CatmullRomCurve3(bend));

  // Each side of it is one color, and all of them wind around it together
  const [rings, sides] = [90, 12];
  const corner = (ring: number, side: number) => {
    const along = ring / rings;
    const middle = path.getPointAt(along);
    const ahead = path.getTangentAt(along);
    const out = new THREE.Vector3().crossVectors(ahead, at(1, 0, 0)).normalize();
    const angle = (side / sides) * PI * 2 + along * 34;
    const way = out.multiplyScalar(sin(angle)).add(at(cos(angle), 0, 0));
    return { spot: middle.addScaledVector(way, radius), way };
  };
  const [spots, ways, colors]: [number[], number[], number[]] = [[], [], []];
  const paints = [new THREE.Color(RED), new THREE.Color(CREAM)] as const;
  for (let ring = 0; ring < rings; ring++) {
    for (let side = 0; side < sides; side++) {
      const paint = paints[side % 6 < 3 ? 0 : 1];
      const [a, b, c, d] = [
        corner(ring, side),
        corner(ring, side + 1),
        corner(ring + 1, side),
        corner(ring + 1, side + 1),
      ];
      for (const { spot, way } of [a, b, c, b, d, c]) {
        spots.push(...spot);
        ways.push(...way);
        colors.push(...paint);
      }
    }
  }
  const stick = new THREE.BufferGeometry();
  for (const [name, values] of Object.entries({ position: spots, normal: ways, color: colors }))
    stick.setAttribute(name, new THREE.Float32BufferAttribute(values, 3));
  const end = path.getPointAt(1);
  return standing(mergeGeometries([stick, ball(radius, CREAM, end)]));
}

type PineLayer = (typeof PINE_LAYERS)[number];
/** How deep the tree is dug in, in metres, for its branches to hang lower than those in the woods. */
const SUNK = 0.32;
const topOf = ({ middle, height }: PineLayer) => middle + height / 2 - SUNK;
const TIP = Math.max(...PINE_LAYERS.map(topOf));
const edgeOf = (layer: PineLayer, corner: number) => pineCorner(layer, corner).sub(at(0, SUNK, 0));
const CORNERS = Array.from({ length: PINE_CORNERS }, (_, corner) => corner);

function makeStar() {
  const shape = new THREE.Shape(
    Array.from({ length: 10 }, (_, i) => {
      const reach = i % 2 ? 0.13 : 0.3;
      return new THREE.Vector2(sin((i / 10) * PI * 2) * reach, cos((i / 10) * PI * 2) * reach);
    }),
  );
  const bevel = { bevelThickness: 0.05, bevelSize: 0.03, bevelSegments: 1 };
  const star = new THREE.ExtrudeGeometry(shape, { depth: 0.03, ...bevel }).translate(0, TIP + 0.17, -0.015);
  // It shines by itself, also at night
  return outlined(star, new THREE.MeshToonMaterial({ color: GOLD, emissive: GOLD, emissiveIntensity: 0.55 }));
}

const PRESENTS = [
  { x: 0.05, z: 0.86, size: [0.44, 0.3, 0.36], turn: 0.25, paper: RED, ribbon: GOLD },
  { x: 0.56, z: 0.62, size: [0.3, 0.4, 0.3], turn: -0.5, paper: '#4f9d69', ribbon: CREAM },
  { x: -0.55, z: 0.64, size: [0.36, 0.22, 0.42], turn: 0.7, paper: '#f3b9c6', ribbon: RED },
  { x: 0.42, z: 1, size: [0.2, 0.18, 0.2], turn: 0.9, paper: '#6fb1d8', ribbon: CREAM },
  { x: -0.34, z: 1, size: [0.18, 0.25, 0.18], turn: -0.3, paper: GOLD, ribbon: '#4f9d69' },
] as const;

function makePresent({ x, z, size: [w, h, d], turn, paper, ribbon }: (typeof PRESENTS)[number]) {
  const wide = 0.055;
  const parts = [
    part(new THREE.BoxGeometry(w, h, d).translate(0, h / 2, 0), paper),
    part(new THREE.BoxGeometry(wide, h + 0.012, d + 0.012).translate(0, h / 2, 0), ribbon),
    part(new THREE.BoxGeometry(w + 0.012, h + 0.012, wide).translate(0, h / 2, 0), ribbon),
    ...[-1, 1].map((side) =>
      part(
        new THREE.TorusGeometry(0.045, 0.017, 8, 14)
          .scale(1.25, 0.8, 1)
          .rotateZ(side * 0.5)
          .translate(side * 0.055, h + 0.04, 0),
        ribbon,
      ),
    ),
    ball(0.024, ribbon, at(0, h + 0.022, 0)),
  ];
  return mergeGeometries(parts).rotateY(turn).translate(x, 0, z);
}

/** A pine in its best clothes, with presents on the side towards the fire. Its lights are `TREE_LIGHTS`. */
function makeTree() {
  const tree = new THREE.Group();
  const green = new THREE.Mesh(
    pineShape().translate(0, -SUNK, 0),
    snowCapped(toon({ vertexColors: true, side: THREE.DoubleSide })),
  );
  green.castShadow = green.receiveShadow = true;
  const colors = [RED, GOLD, CREAM];
  // One hangs from the tip of each long branch, which reaches a little into it
  const baubles = PINE_LAYERS.flatMap((layer, i) =>
    CORNERS.filter(isLongBranch).map((corner, k) => {
      const [radius, tip] = [0.105 - i * 0.012, edgeOf(layer, corner)];
      return ball(radius, colors[(k + i) % colors.length] ?? RED, tip.setY(tip.y - radius * 0.7));
    }),
  );
  tree.add(green, outlined(mergeGeometries(baubles), toon({ vertexColors: true })), makeStar());
  tree.add(standing(mergeGeometries(PRESENTS.map(makePresent))));
  return tree;
}

/** Two rings of lights on each layer of the tree. */
const treeLights = (tree: Prop): Bulb[] =>
  PINE_LAYERS.flatMap((layer) =>
    CORNERS.map((corner) => {
      const down = isLongBranch(corner) ? 0.72 : 0.42;
      const spot = at(0, topOf(layer), 0).lerp(edgeOf(layer, corner), down);
      spot.add(at(spot.x, 0, spot.z).normalize().multiplyScalar(0.03));
      return { at: placed(tree, spot), color: WARM, size: 0.036, glow: 0.4 };
    }),
  );

/** The lights of the tree, and the star's glow, with the star itself around its light. */
const bulbs = (props: readonly Prop[]) =>
  props
    .filter(({ kind }) => kind === 'christmasTree')
    .flatMap((tree) => [
      ...treeLights(tree),
      { at: placed(tree, at(0, TIP + 0.17, 0)), color: GOLD, size: 0.02, glow: 1.1 },
    ]);

export const CHRISTMAS: Festivity = {
  make: { snowman: makeSnowman, christmasTree: makeTree, cane: makeCane },
  strings: {
    colors: ['#ff6b57', '#ffc84a', '#6fd487', '#6cc3f2'],
    from: { cane: at(0, 2.97, -0.24), christmasTree: at(0, 3.6, 0) },
  },
  bulbs,
};
