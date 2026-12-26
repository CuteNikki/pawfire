import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { castShadows } from './casters';
import { seenFrom } from './detail';
import { land } from './here';
import { painted } from './painted';
import { Quiet } from './quiet';
import { ring } from './sculpt';
import { outline, outlined, toon } from './toon';

/** The ring's middle line and thickness, and how high around the belly it sits, in metres. */
const RING = { radius: 0.262, thickness: 0.078, height: 0.3 };
const STRIPES = 8;
const WHITE = '#fbf6ea';
/** Metres between two buoys. */
const BUOY_EVERY = 8.5;

/** How far a spot is from a swim ring, as seen from its middle. */
export const swimRing = ring([0, 0, 0], [RING.radius, RING.radius], RING.thickness);

/** Every other stripe of a swim ring, lying flat. */
function stripes(first: number) {
  const arc = (Math.PI * 2) / STRIPES;
  return mergeGeometries(
    Array.from({ length: STRIPES / 2 }, (_, i) =>
      new THREE.TorusGeometry(RING.radius, RING.thickness, 16, 12, arc)
        .rotateZ((i * 2 + first) * arc)
        .rotateX(-Math.PI / 2),
    ),
  );
}

const shapes = {
  whole: new THREE.TorusGeometry(RING.radius, RING.thickness, 16, 96).rotateX(-Math.PI / 2),
  colored: stripes(0),
  white: stripes(1),
};
const whiteRubber = toon({ color: WHITE });

/** A swim ring in a color, to wear or to hang up. The materials that aren't shared are the caller's to dispose. */
export class Floatie {
  readonly root = new Quiet();
  private rubber = toon({});

  constructor(color: THREE.ColorRepresentation) {
    this.setColor(color);
    const line = new THREE.Mesh(shapes.whole, outline);
    const parts = [new THREE.Mesh(shapes.colored, this.rubber), new THREE.Mesh(shapes.white, whiteRubber)];
    for (const part of parts) {
      castShadows(part);
      part.receiveShadow = true;
    }
    this.root.add(line, ...parts);
  }

  setColor(color: THREE.ColorRepresentation) {
    this.rubber.color.set(color);
  }

  /** Around someone's belly, seen from their hips. */
  wear(hips: THREE.Object3D, hipHeight: number) {
    this.root.position.y = RING.height - hipHeight;
    hips.add(this.root);
  }

  dispose() {
    this.root.removeFromParent();
    this.rubber.dispose();
  }
}

/** The stand by the dock where swim rings hang. */
export function makeRack() {
  const group = new THREE.Group();
  const wood = [
    ...[-0.62, 0.62].map((x) => new THREE.CylinderGeometry(0.05, 0.06, 1.5, 8).translate(x, 0.6, 0)),
    new THREE.CylinderGeometry(0.035, 0.035, 1.5, 8).rotateZ(Math.PI / 2).translate(0, 1.2, 0),
  ].map((part) => painted(part, '#96653f'));
  group.add(outlined(mergeGeometries(wood), toon({ vertexColors: true })));
  for (const [i, color] of ['#e8604f', '#4aa8c0'].entries()) {
    const { root } = new Floatie(color);
    root.rotation.set(Math.PI / 2 - 0.08, 0, i * 0.4);
    root.position.set(i ? 0.29 : -0.29, 0.86, 0.09);
    group.add(root);
  }
  return group;
}

/** From how many metres away on nobody can tell a buoy from one with fewer corners. */
const SIMPLE_FROM = 25;

/** A buoy, with this many corners all around it. */
function buoyShape(corners: number) {
  const plain = (geometry: THREE.BufferGeometry, color: string) => painted(geometry.toNonIndexed(), color);
  const half = Math.ceil(corners / 2);
  return mergeGeometries([
    plain(new THREE.SphereGeometry(0.3, corners, half + 2), '#ee6f45'),
    plain(new THREE.CylinderGeometry(0.306, 0.306, 0.13, corners + 2, 1, true).translate(0, 0.04, 0), WHITE),
    plain(new THREE.CylinderGeometry(0.035, 0.05, 0.34, half).translate(0, 0.42, 0), '#5b4450'),
    plain(new THREE.SphereGeometry(0.065, half + 1, half - 1).translate(0, 0.62, 0), '#ffc93d'),
  ]);
}

/** The buoys around the island, as far out as a floatie gets anyone. */
export class Buoys {
  readonly mesh: THREE.InstancedMesh;
  private spots: { x: number; z: number; beat: number }[];
  private shapes = { near: buoyShape(14), far: buoyShape(7) };
  private helper = new THREE.Object3D();

  constructor() {
    this.spots = land.buoys(BUOY_EVERY).map((spot, i) => ({ ...spot, beat: i * 1.7 }));
    this.mesh = new THREE.InstancedMesh(this.shapes.far, toon({ vertexColors: true }), this.spots.length);
    this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.mesh.frustumCulled = false;
  }

  update(time: number, camera: THREE.Vector3) {
    const { helper, spots, shapes } = this;
    const isNear = spots.some(({ x, z }) => seenFrom(Math.hypot(x - camera.x, camera.y, z - camera.z)) < SIMPLE_FROM);
    this.mesh.geometry = isNear ? shapes.near : shapes.far;
    spots.forEach(({ x, z, beat }, i) => {
      helper.position.set(x, 0.02 + Math.sin(time * 1.3 + beat) * 0.05, z);
      helper.rotation.set(Math.sin(time * 1.1 + beat) * 0.13, beat, Math.cos(time * 0.9 + beat) * 0.13);
      helper.updateMatrix();
      this.mesh.setMatrixAt(i, helper.matrix);
    });
    this.mesh.instanceMatrix.needsUpdate = true;
  }

  dispose() {
    for (const shape of Object.values(this.shapes)) shape.dispose();
  }
}

/** Whether the sea is deep enough for a floatie to carry someone. */
export const carries = (x: number, z: number, depth: number) => land.terrainHeight(x, z) < -depth;
