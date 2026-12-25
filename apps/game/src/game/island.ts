import * as THREE from 'three';

import { CAMPFIRE, ROCKS, type Prop, type PropKind } from '@campfire/shared';

import { makeCampfire } from './campfire';
import type { Visitor } from './creatures';
import type { Crowd } from './crowd';
import { makeDeck } from './decks';
import { Flames } from './fire';
import { FireLight, keepStill } from './fire-light';
import { Buoys, makeRack } from './floatie';
import { land } from './here';
import { Plants } from './plants';
import { Rustle } from './rustle';
import type { Air } from './scatter';
import { Sea } from './sea';
import { snowy } from './settled';
import { makeSign } from './sign';
import { makeTent } from './tent';
import { Terrain } from './terrain';
import { disposeTree, toon } from './toon';
import { makeOaks, makePines, standing } from './trees';
import { makeLog } from './wood';

const STONE = '#9ba1a8';

/** Everything on the island that stands still or moves by itself. */
export class Island {
  readonly root = new THREE.Group();
  private rustle = new Rustle();
  private air: Air = { time: { value: 0 }, pushes: this.rustle.pushes, sight: { value: new THREE.Vector3() } };
  readonly plants = new Plants(this.air);
  private terrain = new Terrain();
  private sea = new Sea(this.air.time);
  private buoys = new Buoys();
  private trees: readonly Crowd[] = [makePines(this.air), makeOaks(this.air), ...makeRocks()];
  private flames = new Flames();
  private embers: THREE.Points;
  readonly fireLight = new FireLight(CAMPFIRE.x, 1, CAMPFIRE.z);

  constructor() {
    this.root.add(this.terrain.root, this.sea.mesh, ...land.decks.map((deck, i) => makeDeck(deck, i, this.air)));
    this.root.add(...this.trees.map(({ root }) => root), this.plants.root, this.buoys.mesh);

    const made: Partial<Record<PropKind, number>> = {};
    for (const prop of land.props) {
      const make = HAND_MADE[prop.kind];
      if (!make) continue;
      const index = made[prop.kind] ?? 0;
      made[prop.kind] = index + 1;
      const object = make(this.air, index, prop);
      object.position.set(prop.x, prop.y, prop.z);
      object.rotation.y = prop.rotation;
      object.scale.setScalar(prop.scale);
      this.root.add(object);
    }

    this.embers = makeEmbers();
    keepStill(this.root);
    this.root.add(this.makeFire(), this.embers);
  }

  update(seconds: number, visitors: readonly Visitor[], camera: THREE.Camera, eyes: THREE.Vector3) {
    this.air.time.value += seconds;
    camera.updateMatrixWorld();
    this.air.sight.value.copy(eyes).applyMatrix4(camera.matrixWorldInverse).negate();
    this.rustle.update(seconds, visitors, eyes);
    this.sea.follow(camera.position);
    for (const part of [this.terrain, this.plants, ...this.trees]) part.look(camera.position);
    const time = this.air.time.value;
    this.flames.update(time);
    this.buoys.update(time);
    this.fireLight.update(time, Math.hypot(eyes.x - CAMPFIRE.x, eyes.z - CAMPFIRE.z));

    const embers = this.embers.geometry.getAttribute('position');
    for (let i = 0; i < embers.count; i++) {
      const age = (time * 0.35 + i / embers.count) % 1;
      const angle = i * 2.4 + time * 0.8;
      embers.setXYZ(i, Math.cos(angle) * 0.35 * age, 0.4 + age * 2.6, Math.sin(angle) * 0.35 * age);
    }
    embers.needsUpdate = true;
  }

  dispose() {
    disposeTree(this.root);
    this.plants.dispose();
    for (const crowd of this.trees) crowd.dispose();
    this.terrain.dispose();
    this.sea.dispose();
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

  private makeFire() {
    const group = new THREE.Group();
    group.position.set(CAMPFIRE.x, land.terrainHeight(CAMPFIRE.x, CAMPFIRE.z), CAMPFIRE.z);
    this.flames.root.position.y = 0.14;
    group.add(this.flames.root, this.fireLight.light);
    return group;
  }
}

function shapeOf(triangles: readonly number[]) {
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(triangles, 3));
  geometry.computeVertexNormals();
  return geometry;
}

function makeRocks() {
  const material = snowy(toon({ color: STONE }));
  return ROCKS.map((triangles, shape) => standing('rock', shapeOf(triangles), material, '#d8c9b4', { shape }));
}

/** `index` counts those of the same kind, for no two to be the same. */
const HAND_MADE: Partial<Record<PropKind, (air: Air, index: number, prop: Prop) => THREE.Object3D>> = {
  log: (_air, index) => {
    const group = new THREE.Group();
    group.add(makeLog(index));
    return group;
  },
  campfire: makeCampfire,
  tent: makeTent,
  sign: (_air, _index, prop) => makeSign(prop),
  rack: makeRack,
};

function makeEmbers() {
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.BufferAttribute(new Float32Array(18 * 3), 3));
  const embers = new THREE.Points(geometry, new THREE.PointsMaterial({ color: '#ffb45a', size: 0.045 }));
  embers.position.set(CAMPFIRE.x, land.terrainHeight(CAMPFIRE.x, CAMPFIRE.z), CAMPFIRE.z);
  // They move every frame, past the bounds they started with
  embers.frustumCulled = false;
  return embers;
}

/** Where the camera may not go below. */
export const cameraFloor = (x: number, z: number) => Math.max(land.floorHeight(x, z) + 0.45, 0.1);
