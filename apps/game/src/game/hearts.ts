import * as THREE from 'three';

import { Quiet } from './quiet';

const COLOR = '#ff8fa3';
/** Half as wide as a heart is, in metres. */
const SIZE = 0.05;
const COUNT = 3;
/** How long one takes to float away, in seconds, and how far up it gets, in metres. */
const LIFE = 1.4;
const RISE = 0.4;

const shape = (() => {
  const heart = new THREE.Shape();
  heart.moveTo(0, -1);
  heart.bezierCurveTo(-0.5, -0.55, -1.05, -0.15, -1, 0.35);
  heart.bezierCurveTo(-0.95, 0.85, -0.25, 0.95, 0, 0.42);
  heart.bezierCurveTo(0.25, 0.95, 0.95, 0.85, 1, 0.35);
  heart.bezierCurveTo(1.05, -0.15, 0.5, -0.55, 0, -1);
  return heart;
})();

/** Little hearts that float up from a cat that feels loved. */
export class Hearts {
  readonly root = new Quiet();
  private geometry = new THREE.ShapeGeometry(shape, 8).scale(SIZE, SIZE, SIZE);
  private hearts = Array.from({ length: COUNT }, (_, i) => {
    const material = new THREE.MeshBasicMaterial({ color: COLOR, transparent: true, depthWrite: false });
    const mesh = new THREE.Mesh(this.geometry, material);
    // One after the other
    return { mesh, age: LIFE * (1 - i / COUNT), alive: false };
  });

  constructor() {
    this.root.add(...this.hearts.map(({ mesh }) => mesh));
    this.root.visible = false;
  }

  /** `from` says where they start, and `yaw` where the camera is. Those on their way finish it when `loved` ends. */
  update(loved: boolean, from: () => THREE.Vector3, yaw: number, seconds: number) {
    this.root.visible = loved || this.hearts.some(({ alive }) => alive);
    if (!this.root.visible) return;
    this.hearts.forEach((heart, i) => {
      const { mesh } = heart;
      heart.age += seconds;
      if (heart.age >= LIFE) {
        heart.age %= LIFE;
        heart.alive = loved;
        const side = (Math.random() - 0.5) * 0.5;
        mesh.position.copy(from()).add(new THREE.Vector3(Math.cos(yaw) * side, 0, -Math.sin(yaw) * side));
      }
      const part = heart.age / LIFE;
      mesh.visible = heart.alive;
      mesh.position.y += (RISE / LIFE) * seconds;
      mesh.rotation.set(0, yaw, Math.sin(part * 7 + i * 2) * 0.25);
      mesh.scale.setScalar(Math.min(1, part * 5) * (1 - part * 0.3));
      mesh.material.opacity = Math.min(1, (1 - part) * 2.5);
    });
  }

  dispose() {
    this.root.removeFromParent();
    this.geometry.dispose();
    for (const { mesh } of this.hearts) mesh.material.dispose();
  }
}
