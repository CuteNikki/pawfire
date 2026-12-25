import * as THREE from 'three';

import { Quiet } from './quiet';

/** Half as wide as one is, in metres. */
const SIZE = 0.05;
const COUNT = 3;
/** How long one takes to float away, in seconds, and how far up it gets, in metres. */
const LIFE = 1.4;
const RISE = 0.4;

const heart = (() => {
  const heart = new THREE.Shape();
  heart.moveTo(0, -1);
  heart.bezierCurveTo(-0.5, -0.55, -1.05, -0.15, -1, 0.35);
  heart.bezierCurveTo(-0.95, 0.85, -0.25, 0.95, 0, 0.42);
  heart.bezierCurveTo(0.25, 0.95, 0.95, 0.85, 1, 0.35);
  heart.bezierCurveTo(1.05, -0.15, 0.5, -0.55, 0, -1);
  return heart;
})();

/** A Z, with strokes this thick. */
const snore = (() => {
  const [side, thick] = [0.85, 0.42];
  const shape = new THREE.Shape();
  shape.moveTo(-side, side);
  shape.lineTo(side, side);
  shape.lineTo(side, side - thick);
  shape.lineTo(-side + thick * 1.5, -side + thick);
  shape.lineTo(side, -side + thick);
  shape.lineTo(side, -side);
  shape.lineTo(-side, -side);
  shape.lineTo(-side, -side + thick);
  shape.lineTo(side - thick * 1.5, side - thick);
  shape.lineTo(-side, side - thick);
  shape.closePath();
  return shape;
})();

/** `pace` is how fast they come and go. */
const KINDS = {
  heart: { shape: heart, color: '#ff8fa3', pace: 1 },
  snore: { shape: snore, color: '#8ea2f0', pace: 0.5 },
};

/** What floats up from a cat's head: little hearts when it feels loved, and Zs while it sleeps. */
export class Floating {
  readonly root = new Quiet();
  private geometry: THREE.ShapeGeometry;
  private pieces: { mesh: THREE.Mesh<THREE.ShapeGeometry, THREE.MeshBasicMaterial>; age: number; alive: boolean }[];
  private pace: number;

  constructor(kind: keyof typeof KINDS) {
    const { shape, color, pace } = KINDS[kind];
    this.pace = pace;
    this.geometry = new THREE.ShapeGeometry(shape, 8).scale(SIZE, SIZE, SIZE);
    this.pieces = Array.from({ length: COUNT }, (_, i) => {
      const material = new THREE.MeshBasicMaterial({ color, transparent: true, depthWrite: false });
      const mesh = new THREE.Mesh(this.geometry, material);
      // One after the other
      return { mesh, age: LIFE * (1 - i / COUNT), alive: false };
    });
    this.root.add(...this.pieces.map(({ mesh }) => mesh));
    this.root.visible = false;
  }

  /** `from` says where they start, and `yaw` where the camera is. Those on their way finish it when `flows` ends. */
  update(flows: boolean, from: () => THREE.Vector3, yaw: number, seconds: number) {
    this.root.visible = flows || this.pieces.some(({ alive }) => alive);
    if (!this.root.visible) return;
    this.pieces.forEach((piece, i) => {
      const { mesh } = piece;
      piece.age += seconds * this.pace;
      if (piece.age >= LIFE) {
        piece.age %= LIFE;
        piece.alive = flows;
        const side = (Math.random() - 0.5) * 0.5;
        mesh.position.copy(from()).add(new THREE.Vector3(Math.cos(yaw) * side, 0, -Math.sin(yaw) * side));
      }
      const part = piece.age / LIFE;
      mesh.visible = piece.alive;
      mesh.position.y += (RISE / LIFE) * seconds * this.pace;
      mesh.rotation.set(0, yaw, Math.sin(part * 7 + i * 2) * 0.25);
      mesh.scale.setScalar(Math.min(1, part * 5) * (1 - part * 0.3));
      mesh.material.opacity = Math.min(1, (1 - part) * 2.5);
    });
  }

  dispose() {
    this.root.removeFromParent();
    this.geometry.dispose();
    for (const { mesh } of this.pieces) mesh.material.dispose();
  }
}
