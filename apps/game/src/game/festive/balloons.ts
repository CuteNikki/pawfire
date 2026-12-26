import * as THREE from 'three';
import { mergeGeometries, mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';

import type { Prop } from '@campfire/shared';

import { disposeTree, outline, outlined, toon } from '../toon';
import { CREAM, part, type Moment, type Moving } from './parts';

const { cos, PI, sin } = Math;

/** A heart around 0, `size` metres from there to its sides. */
export function heartShape(size: number) {
  const points = Array.from({ length: 56 }, (_, i) => {
    const turn = (i / 56) * PI * 2;
    const y = (13 * cos(turn) - 5 * cos(2 * turn) - 2 * cos(3 * turn) - cos(4 * turn)) / 16;
    return new THREE.Vector2(sin(turn) ** 3 * size, (y + 0.12) * size);
  });
  return new THREE.Shape(points);
}
/**
 * The same, but round and thick: its outline, again and again on the way to its middle, more and more towards +z and -z.
 * It turns into a circle there, or its notch would go all the way through.
 */
export function puffyHeart(size: number) {
  const line = heartShape(size).getPoints();
  const outline = line.slice(0, -1);
  const [rings, around] = [10, outline.length];
  const thick = size * 0.42;
  const places: number[] = [];
  const corners: number[] = [];
  for (const side of [1, -1]) {
    const first = places.length / 3;
    for (let ring = 0; ring <= rings; ring++) {
      // Closer together towards the outline, where it gets round
      const share = sin((ring / rings) * (PI / 2));
      const heart = share ** 3;
      outline.forEach(({ x, y }, k) => {
        const turn = (k / around) * PI * 2;
        const [flatX, flatY] = [sin(turn) * size * 0.72, cos(turn) * size * 0.62];
        places.push(
          (flatX + (x - flatX) * heart) * share,
          (flatY + (y - flatY) * heart) * share,
          side * thick * cos((ring / rings) * (PI / 2)),
        );
      });
    }
    for (let ring = 0; ring < rings; ring++) {
      for (let k = 0; k < around; k++) {
        const [a, b] = [first + ring * around + k, first + ring * around + ((k + 1) % around)];
        const [c, d] = [a + around, b + around];
        if (side > 0) corners.push(a, d, c, a, b, d);
        else corners.push(a, c, d, a, d, b);
      }
    }
  }
  const heart = new THREE.BufferGeometry();
  heart.setAttribute('position', new THREE.Float32BufferAttribute(places, 3));
  heart.setIndex(corners);
  // Both halves share their outline
  const round = mergeVertices(heart, size * 1e-3);
  round.computeVertexNormals();
  // Both sides of the notch are so close that their lines would come out on the other one
  const position = round.getAttribute('position');
  const fold = Array.from({ length: position.count }, (_, i) =>
    position.getY(i) > 0 ? 1 - THREE.MathUtils.smoothstep(Math.abs(position.getX(i)) / size, 0.06, 0.2) : 0,
  );
  return round.setAttribute('fold', new THREE.Float32BufferAttribute(fold, 1));
}

/** A round one, a little pointed at the bottom, where it's tied. */
function roundBalloon(size: number) {
  const balloon = new THREE.SphereGeometry(size, 32, 24);
  const position = balloon.getAttribute('position');
  for (let i = 0; i < position.count; i++) {
    const down = Math.max(0, -position.getY(i) / size);
    const slim = 1 - 0.2 * down ** 2;
    position.setXYZ(
      i,
      position.getX(i) * slim,
      position.getY(i) * (position.getY(i) < 0 ? 1.24 : 1.06),
      position.getZ(i) * slim,
    );
  }
  balloon.computeVertexNormals();
  return balloon;
}

export interface Balloon {
  shape: 'round' | 'heart';
  color: string;
  size: number;
  /** How long its string is, in metres, and how far it leans to its right and to the front, in radians. */
  string: number;
  leans: readonly [aside: number, ahead: number];
}

/** A bunch that is tied to a present, for it not to fly away. Each of them sways on its own string. */
export class Balloons implements Moving {
  readonly is = 'thing';
  readonly root = new THREE.Group();
  private swaying: { object: THREE.Group; aside: number; ahead: number }[];

  constructor({ x, y, z, rotation }: Prop, balloons: readonly Balloon[], paper: string) {
    this.root.position.set(x, y, z);
    this.root.rotation.y = rotation;
    const [box, ribbon] = [0.3, 0.05];
    const present = [
      part(new THREE.BoxGeometry(box, box, box).translate(0, box / 2, 0), paper),
      part(new THREE.BoxGeometry(ribbon, box + 0.012, box + 0.012).translate(0, box / 2, 0), CREAM),
      part(new THREE.BoxGeometry(box + 0.012, box + 0.012, ribbon).translate(0, box / 2, 0), CREAM),
      ...[-1, 1].map((side) =>
        part(
          new THREE.TorusGeometry(0.05, 0.018, 8, 14)
            .scale(1.25, 0.8, 1)
            .rotateZ(side * 0.5)
            .translate(side * 0.06, box + 0.045, 0),
          CREAM,
        ),
      ),
    ];
    this.root.add(outlined(mergeGeometries(present), toon({ vertexColors: true })));
    this.swaying = balloons.map(({ shape, color, size, string, leans: [aside, ahead] }) => {
      const object = new THREE.Group();
      object.position.y = box;
      const middle = string + size * 1.1;
      const balloon = (shape === 'heart' ? puffyHeart(size) : roundBalloon(size)).translate(0, middle, 0);
      const knot = new THREE.ConeGeometry(size * 0.12, size * 0.16, 8).translate(0, string - size * 0.12, 0);
      const paint = toon({ color, emissive: color, emissiveIntensity: 0.12 });
      const thread = new THREE.CylinderGeometry(0.005, 0.005, string, 4).translate(0, string / 2, 0);
      // Where light falls on it
      const shine = new THREE.SphereGeometry(size * 0.17, 12, 8).scale(0.75, 1.25, 0.3);
      shine.rotateZ(-0.5).rotateX(-0.45);
      shine.translate(size * 0.42, middle + size * 0.45, size * (shape === 'heart' ? 0.36 : 0.76));
      object.add(
        outlined(balloon, paint, outline),
        new THREE.Mesh(knot, paint),
        new THREE.Mesh(thread, toon({ color: CREAM })),
        new THREE.Mesh(shine, new THREE.MeshBasicMaterial({ color: '#fff', transparent: true, opacity: 0.55 })),
      );
      this.root.add(object);
      return { object, aside, ahead };
    });
  }

  update({ now }: Moment) {
    const time = now / 1000;
    this.swaying.forEach(({ object, aside, ahead }, i) => {
      object.rotation.set(
        ahead + sin(time * 0.9 + i * 1.7) * 0.05,
        sin(time * 0.35 + i * 2.1) * 0.35,
        -aside + sin(time * 0.7 + i * 2.6) * 0.06,
        'ZXY',
      );
    });
  }

  dispose() {
    disposeTree(this.root);
  }
}

/** Many small ones next to each other, as one shape. */
export const garland = (balls: readonly { spot: THREE.Vector3; size: number; color: string }[]) =>
  mergeGeometries(
    balls.map(({ spot: { x, y, z }, size, color }) =>
      part(new THREE.SphereGeometry(size, 18, 12).translate(x, y, z), color),
    ),
  );
