import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { createRandom, SEASONS, SPOTS, TENT, type Prop, type PropKind, type Season } from '@campfire/shared';

import { FairyLights, type Bulb } from './fairy-lights';
import { keepStill, SUN_ONLY } from './fire-light';
import { extras, land } from './here';
import { CLOTH_PAINTS } from './looks';
import { painted } from './painted';
import { join, markFolds, ring, sculpt, stick } from './sculpt';
import { snowCapped, snowy } from './settled';
import { disposeTree, outlined, softToon, thinner, toon } from './toon';
import { isLongBranch, PINE_CORNERS, PINE_LAYERS, pineCorner, pineShape } from './trees';

const { cos, PI, sin } = Math;
const RED = '#d8433f';
const CREAM = '#fff6ea';
const GOLD = '#f7c544';
const COAL = '#3a2f38';
/** The lights around the camp come in these, one after the other. */
const COLORFUL = ['#ff6b57', '#ffc84a', '#6fd487', '#6cc3f2'] as const;
const WARM = '#ffdf9a';

const at = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z);
/** Without what other shapes don't have, for merging them. */
function part(geometry: THREE.BufferGeometry, color: string) {
  const plain = geometry.index ? geometry.toNonIndexed() : geometry;
  plain.deleteAttribute('uv');
  return painted(plain, color);
}
const ball = (radius: number, color: string, { x, y, z }: THREE.Vector3, [w, h, d] = [1, 1, 1]) =>
  part(new THREE.SphereGeometry(radius, 40, 28).scale(w ?? 1, h ?? 1, d ?? 1).translate(x, y, z), color);
const standing = (geometry: THREE.BufferGeometry, line?: THREE.Material) =>
  outlined(geometry, snowy(toon({ vertexColors: true })), line);

/** How thick his lines are, as a share of the usual ones: he's white on white, where they stand out. */
const LINE = 0.5;

/** The same scarf the characters wear, wrapped twice, for his wider neck. */
function makeScarf(line: THREE.Material) {
  const y = 0.985;
  const wrap = join(
    0.018,
    ring([0, y + 0.022, 0], [0.205, 0.2], 0.052, 0.8),
    ring([0, y - 0.036, 0.004], [0.232, 0.226], 0.052, 0.8),
  );
  const end = stick([0.1, y - 0.045, 0.252], [0.14, y - 0.255, 0.305], 0.056, 0.068, 0.5);
  const field = join(0.015, wrap, end);
  const scarf = markFolds(sculpt(field, [-0.34, 0.6, -0.34], [0.34, 1.12, 0.42], 0.0105), field);
  return outlined(scarf, softToon({ color: CLOTH_PAINTS.cherry.color }), line);
}

/** Three balls of snow with a face, looking towards +z. */
function makeSnowman() {
  const [snow, face] = ['#f4f8ff', at(0, 1.13, 0)];
  const balls = [
    ball(0.42, snow, at(0, 0.32, 0), [1, 0.92, 1]),
    ball(0.31, snow, at(0, 0.79, 0), [1, 0.95, 1]),
    ball(0.235, snow, face, [1.06, 0.97, 1]),
  ];
  const parts = [part(new THREE.ConeGeometry(0.035, 0.21, 10).rotateX(PI / 2).translate(0, 1.155, 0.32), '#f08a3c')];
  const coal: THREE.BufferGeometry[] = [];
  const onFace = (turn: number, up: number, size: number) =>
    coal.push(
      ball(size, COAL, at(sin(turn) * cos(up) * 0.245, sin(up) * 0.225, cos(turn) * cos(up) * 0.232).add(face)),
    );
  for (const side of [-1, 1]) {
    onFace(side * 0.36, 0.36, 0.028);
    for (const [turn, up] of [
      [0.13, -0.24],
      [0.34, -0.14],
    ] as const)
      onFace(side * turn, up, 0.016);
    const arm = (from: THREE.Vector3, to: THREE.Vector3, thick: number) => {
      const way = to.clone().sub(from);
      const turned = new THREE.Quaternion().setFromUnitVectors(at(0, 1, 0), way.clone().normalize());
      const middle = from.clone().lerp(to, 0.5);
      return part(
        new THREE.CylinderGeometry(thick * 0.7, thick, way.length(), 6)
          .applyQuaternion(turned)
          .translate(middle.x, middle.y, middle.z),
        '#7a5238',
      );
    };
    const [elbow, hand] = [at(side * 0.46, 0.96, 0.08), at(side * 0.62, 1.17, 0.1)];
    parts.push(arm(at(side * 0.24, 0.85, 0.04), elbow, 0.021), arm(elbow, hand, 0.017));
    parts.push(arm(elbow, at(side * 0.66, 0.98, 0.12), 0.013));
  }
  for (const height of [0.72, 0.86]) coal.push(ball(0.024, COAL, at(0, height, height > 0.8 ? 0.302 : 0.304)));
  const snowman = new THREE.Group();
  const line = thinner(LINE);
  // No snow settles on the rest of him, or he'd lose his eyes
  const plain = toon({ vertexColors: true });
  const coals = new THREE.Mesh(mergeGeometries(coal), plain);
  snowman.add(
    standing(mergeGeometries(balls), line),
    outlined(mergeGeometries(parts), plain, line, true),
    coals,
    makeScarf(line),
  );
  return snowman;
}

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

/** Where a prop's own spot is in the world. */
const placed = ({ x, y, z, rotation, scale }: Prop, spot: THREE.Vector3) =>
  spot
    .multiplyScalar(scale)
    .applyAxisAngle(at(0, 1, 0), rotation)
    .add(at(x, y, z));

/** Two rings of lights on each layer of the tree. */
const treeLights = (): Bulb[] =>
  PINE_LAYERS.flatMap((layer) =>
    CORNERS.map((corner) => {
      const down = isLongBranch(corner) ? 0.72 : 0.42;
      const spot = at(0, topOf(layer), 0).lerp(edgeOf(layer, corner), down);
      spot.add(at(spot.x, 0, spot.z).normalize().multiplyScalar(0.03));
      return { at: placed(extras.tree, spot), color: WARM, size: 0.036, glow: 0.4 };
    }),
  );

/** How far apart the lights on a string are, in metres. */
const APART = 0.42;
/** How far a string hangs down in its middle, as a share of its length, */
const SAG = 0.085;
/** but never further than this, in metres, or the long ones would hang in everyone's face. */
const MOST_SAG = 0.45;

/** The lights around the camp, from each of the tents, the canes and the tree to the next one. */
function strings() {
  // Only those of the camp in the middle, which come first
  const tents = land.props
    .filter(({ kind }) => kind === 'tent')
    .slice(0, SPOTS.tents.length)
    .map((tent) => placed(tent, at(0, TENT.height + 0.05, TENT.depth)));
  const tops = extras.canes.map((cane) => placed(cane, at(0, 2.97, -0.24)));
  // Around the fire, as they stand wherever there's room between the ways
  const around = [...tents, ...tops, placed(extras.tree, at(0, 3.6, 0))].toSorted(
    (a, b) => Math.atan2(a.x, a.z) - Math.atan2(b.x, b.z),
  );
  const hung = [...around, ...around.slice(0, 1)];
  return hung.slice(1).map((to, i) => {
    const from = hung[i] ?? to;
    const sag = Math.min(from.distanceTo(to) * SAG, MOST_SAG);
    return new THREE.CatmullRomCurve3(
      Array.from({ length: 13 }, (_, k) => {
        const along = k / 12;
        const spot = from.clone().lerp(to, along);
        return spot.setY(spot.y - (1 - (along * 2 - 1) ** 2) * sag);
      }),
    );
  });
}

const MAKE: Partial<Record<PropKind, () => THREE.Object3D>> = {
  snowman: makeSnowman,
  christmasTree: makeTree,
  cane: makeCane,
};

/** What only stands at the camp for part of the year. */
export class Decorations {
  readonly root = new THREE.Group();
  private things: { prop: Prop; object: THREE.Object3D }[] = [];
  private festive = new THREE.Group();
  private lights: FairyLights;

  constructor() {
    for (const prop of new Set(SEASONS.flatMap((season) => extras.in(season)))) {
      const object = MAKE[prop.kind]?.();
      if (!object) continue;
      object.position.set(prop.x, prop.y, prop.z);
      object.rotation.y = prop.rotation;
      object.scale.setScalar(prop.scale);
      object.traverse((one) => one.layers.set(SUN_ONLY));
      keepStill(object);
      this.things.push({ prop, object });
      this.root.add(object);
    }
    const lines = strings();
    const random = createRandom(24);
    const hung = lines.flatMap((line) => {
      const count = Math.round(line.getLength() / APART);
      return Array.from({ length: count - 1 }, (_, i): Bulb => {
        const spot = line.getPointAt((i + 1) / count);
        return { at: spot.setY(spot.y - 0.06), color: COLORFUL[i % COLORFUL.length] ?? WARM, size: 0.05 };
      });
    });
    this.lights = new FairyLights(random, [
      ...treeLights(),
      ...hung,
      // The star's glow, with the star itself around its light
      { at: placed(extras.tree, at(0, TIP + 0.17, 0)), color: GOLD, size: 0.02, glow: 1.1 },
    ]);
    const wires = mergeGeometries(lines.map((line) => new THREE.TubeGeometry(line, 40, 0.012, 5)));
    this.festive.add(new THREE.Mesh(wires, new THREE.MeshLambertMaterial({ color: '#3f5a45' })), this.lights.root);
    this.root.add(this.festive);
  }

  /** `dark` goes from 0 by day to 1 at night, and `height` is how many pixels high the picture is. */
  update(season: Season, seconds: number, dark: number, height: number) {
    const there = extras.in(season);
    for (const { prop, object } of this.things) object.visible = there.includes(prop);
    this.festive.visible = season === 'christmas';
    if (this.festive.visible) this.lights.update(seconds, dark, height);
  }

  dispose() {
    disposeTree(this.root);
    this.lights.dispose();
    this.root.traverse((object) => {
      if (object instanceof THREE.Mesh) for (const material of [object.material].flat()) material.dispose();
    });
  }
}
