import * as THREE from 'three';

import { isSeasonal, PROP_KINDS, ROCKS, smoothstep, type LandKind, type Prop } from '@campfire/shared';

import { COALS, makeCampfire } from './campfire';
import { CHOSEN } from './chosen';
import type { Visitor } from './creatures';
import type { Crowd } from './crowd';
import { makeDeck } from './decks';
import { Flames } from './fire';
import { FireLight, keepStill } from './fire-light';
import { Buoys, makeRack } from './floatie';
import { GivingWay } from './giving-way';
import { isLit, land } from './here';
import { CLEARS, outside } from './outside';
import { Plants } from './plants';
import { Puddles } from './puddles';
import { Rustle } from './rustle';
import { seeThrough, type Air } from './scatter';
import { Scenery } from './scenery';
import { Sea } from './sea';
import { melt, rounded, snowy } from './settled';
import { sharedTime } from './shared-time';
import { makeShelter } from './shelter';
import { makeSign } from './sign';
import { makeLighthouse, makeOldTree, makeStone, makeWreck, Spots } from './spots';
import { makeTable } from './table';
import { makeTent } from './tent';
import { Terrain } from './terrain';
import { disposeTree, toon } from './toon';
import { makeBirches, makeOaks, makeOldTrees, makePines, standing } from './trees';
import { makeLog } from './wood';

const STONE = '#9ba1a8';
/** How high above the ground a fire's light comes from, and from how far away it can be seen, in metres. */
const LIGHT_ABOVE = 1;
const SEEN = 45;
/** The eyes of whoever is on a dock or a bridge are at least this far above where it begins, in metres. */
const ON_DECK = 0.3;
/** How long a fire takes to burn after someone lit it, and to go out, in seconds. */
const CATCHES = 2.2;
const GOES_OUT = 6;

/** Everything on the island that stands still or moves by itself. */
export class Island {
  readonly root = new THREE.Group();
  private rustle = new Rustle();
  readonly air: Air = { time: { value: 0 }, pushes: this.rustle.pushes, sight: { value: new THREE.Vector3() } };
  /** The same for docks and bridges, each with its own. */
  private belowDecks = land.decks.map((deck) => ({ deck, sight: { value: new THREE.Vector3() } }));
  readonly plants = new Plants(this.air);
  private terrain = new Terrain();
  private sea = new Sea(this.air.time);
  private buoys = new Buoys();
  private puddles = new Puddles(this.air.time);
  private trees: readonly Crowd[] = [
    makePines(this.air),
    makeOaks(this.air),
    makeBirches(this.air),
    makeOldTrees(this.air),
    ...makeRocks(this.air),
  ];
  private spots = new Spots(this.air);
  private scenery = new Scenery();
  private fires = land.props.filter(({ kind }) => kind === 'campfire').map((prop, i) => new Fire(prop, i));
  readonly givingWay: GivingWay;
  /** There's only one of them, as it's a lot to draw: it's in the fire that is the closest. */
  readonly fireLight = new FireLight(this.fires[0] as Fire);

  constructor() {
    this.root.add(
      this.terrain.root,
      this.sea.mesh,
      ...this.belowDecks.map(({ deck, sight }, i) => makeDeck(deck, i, { ...this.air, sight })),
    );
    this.root.add(...this.trees.map(({ root }) => root), this.plants.root, this.buoys.mesh, this.puddles.mesh);

    const counts: Partial<Record<LandKind, number>> = {};
    const made: THREE.Object3D[] = [];
    for (const prop of land.props) {
      const { kind } = prop;
      if (isSeasonal(kind)) continue;
      const make = HAND_MADE[kind];
      if (!make) continue;
      const index = counts[kind] ?? 0;
      counts[kind] = index + 1;
      const clears = PROP_KINDS[kind].floor ? CLEARS.floors : CLEARS.usual;
      const object = outside(make(this.air, index, prop), this.air, clears);
      object.position.set(prop.x, prop.y, prop.z);
      object.rotation.y = prop.rotation;
      object.scale.setScalar(prop.scale);
      made.push(object);
    }
    this.root.add(...made);
    this.root.add(...this.fires.map(({ wood }) => wood));

    keepStill(this.root);
    for (const object of made) this.scenery.add(object);
    this.root.add(...this.fires.map(({ root }) => root), this.fireLight.light, this.spots.root);
    this.givingWay = new GivingWay(this.root);
  }

  /** How windy it is, from 0 to 1. The sea gets rough in a storm. */
  set wind(wind: number) {
    this.sea.rough.value = smoothstep(CALM, 1, wind);
  }

  /** `dark` goes from 0 by day to 1 at night, and `height` is how many pixels high the picture is. */
  update(
    seconds: number,
    visitors: readonly Visitor[],
    camera: THREE.Camera,
    eyes: THREE.Vector3,
    dark: number,
    height: number,
  ) {
    this.air.time.value = sharedTime.short;
    camera.updateMatrixWorld();
    this.air.sight.value.copy(eyes).applyMatrix4(camera.matrixWorldInverse).negate();
    // Whoever is on top of one, or higher up than that, has nothing of it in the way
    for (const { deck, sight } of this.belowDecks) {
      sight.value.copy(this.air.sight.value);
      if (eyes.y > deck.top + ON_DECK) sight.value.z = -SEEN;
    }
    this.rustle.update(seconds, visitors, eyes);
    this.sea.follow(camera.position);
    for (const part of [this.terrain, this.plants, ...this.trees]) part.look(camera.position);
    this.scenery.look(camera.position);
    this.givingWay.look(camera.position, eyes);
    const time = this.air.time.value;
    for (const fire of this.fires) fire.update(time, seconds);
    this.buoys.update(time, camera.position);
    this.puddles.update();
    this.spots.update(dark, height);
    const [near] = this.fires
      .filter(({ glow }) => glow > 0)
      .toSorted((a, b) => a.middle.distanceTo(eyes) - b.middle.distanceTo(eyes));
    if (near) this.fireLight.update(time, seconds, near, eyes);
  }

  /** Those that are in sight, but don't have the light. */
  otherFires(eyes: THREE.Vector3) {
    return this.fires.filter((fire) => fire !== this.fireLight.fire && fire.middle.distanceTo(eyes) < SEEN);
  }

  dispose() {
    this.scenery.dispose();
    this.givingWay.dispose();
    disposeTree(this.root);
    this.plants.dispose();
    for (const crowd of this.trees) crowd.dispose();
    this.terrain.dispose();
    this.buoys.dispose();
    this.sea.dispose();
    this.puddles.dispose();
    this.spots.dispose();
    this.fireLight.dispose();
    this.root.traverse((object) => {
      if (!(object instanceof THREE.Mesh || object instanceof THREE.Points)) return;
      for (const material of [object.material].flat() as THREE.Material[]) {
        if ('map' in material && material.map instanceof THREE.Texture) material.map.dispose();
        material.dispose();
      }
      if (object instanceof THREE.InstancedMesh) object.dispose();
    });
  }
}

/** A campfire, with its flames, and the embers above them. */
class Fire {
  readonly root = new THREE.Group();
  /** Where its light comes from. */
  readonly middle: THREE.Vector3;
  /** What it burns, which stands still. */
  readonly wood: THREE.Group;
  /** How much it burns, from 0 to 1. */
  glow: number;
  private coals: THREE.MeshBasicMaterial;
  private flames = new Flames();
  private embers = makeEmbers();

  /** `index` is which one of the island's it is. */
  constructor(
    private prop: Prop,
    private index: number,
  ) {
    const { x, y, z, rotation, scale } = prop;
    const { root, coals } = makeCampfire();
    root.position.set(x, y, z);
    root.rotation.y = rotation;
    root.scale.setScalar(scale);
    this.wood = root;
    this.coals = coals;
    this.glow = Number(isLit(index));
    this.middle = new THREE.Vector3(x, y + LIGHT_ABOVE, z);
    this.root.position.set(x, y, z);
    this.flames.root.position.y = 0.14;
    this.root.add(this.flames.root, this.embers);
  }

  update(time: number, seconds: number) {
    const burns = isLit(this.index);
    this.glow = THREE.MathUtils.clamp(this.glow + (burns ? seconds / CATCHES : -seconds / GOES_OUT), 0, 1);
    const { glow } = this;
    this.root.visible = glow > 0;
    this.coals.color.lerpColors(COALS.cold, COALS.hot, glow);
    melt(this.index, this.prop, glow);
    if (!glow) return;
    this.flames.root.scale.setScalar(glow);
    this.embers.material.opacity = glow;
    this.flames.update(time);
    const embers = this.embers.geometry.getAttribute('position');
    const count = Math.round(embers.count * CHOSEN.particles.value);
    this.embers.geometry.setDrawRange(0, count);
    for (let i = 0; i < count; i++) {
      const age = (time * 0.35 + i / count) % 1;
      const angle = i * 2.4 + time * 0.8;
      embers.setXYZ(i, Math.cos(angle) * 0.35 * age, 0.4 + age * 2.6, Math.sin(angle) * 0.35 * age);
    }
    embers.needsUpdate = true;
  }
}

function shapeOf(triangles: readonly number[]) {
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(triangles, 3));
  geometry.computeVertexNormals();
  return geometry;
}

function makeRocks(air: Air) {
  const material = seeThrough(snowy(toon({ color: STONE }), 0.5, true), air, CLEARS.floors.closest);
  return ROCKS.map((triangles, shape) => standing('rock', rounded(shapeOf(triangles)), material, '#d8c9b4', { shape }));
}

/** `index` counts those of the same kind, for no two to be the same. */
const HAND_MADE: Record<LandKind, ((air: Air, index: number, prop: Prop) => THREE.Object3D) | null> = {
  log: (_air, index) => {
    const group = new THREE.Group();
    group.add(makeLog(index));
    return group;
  },
  tent: makeTent,
  shelter: (_air, index, prop) => makeShelter(index, prop),
  sign: (_air, _index, prop) => makeSign(prop),
  rack: makeRack,
  oldTree: makeOldTree,
  stone: (_air, _index, prop) => makeStone(prop),
  wreck: (_air, index) => makeWreck(index),
  lighthouse: makeLighthouse,
  table: (_air, index) => makeTable(index),
  // Many of the same at once
  pine: null,
  oak: null,
  birch: null,
  rock: null,
  // It burns
  campfire: null,
  // Parts of docks and bridges
  rail: null,
  post: null,
};

function makeEmbers() {
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.BufferAttribute(new Float32Array(18 * 3), 3));
  const embers = new THREE.Points(
    geometry,
    new THREE.PointsMaterial({ color: '#ffb45a', size: 0.045, transparent: true }),
  );
  // They move every frame, past the bounds they started with
  embers.frustumCulled = false;
  return embers;
}

/** Up to this much wind the sea is as always. */
const CALM = 0.35;
/** Where the camera may not go below while it looks at something this high up, which can be under a dock. */
export const cameraFloor = (x: number, z: number, y: number) => Math.max(land.floorHeight(x, z, y) + 0.45, 0.1);
