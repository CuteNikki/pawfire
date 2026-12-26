import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { isOnGround, type feltAt, type Ground } from './ground';
import { land } from './here';
import { changeShader, litFromAbove } from './scatter';

/** How many there are at most. After that, the oldest ones go. */
const PRINTS = 700;
/** How well they show on each kind of ground, up to 1, and for how many seconds. The sea takes them sooner. */
const KINDS: Partial<Record<Ground, { color: string; strength: number; lasts: number }>> = {
  snow: { color: '#a9bbdc', strength: 0.8, lasts: 45 },
  sand: { color: '#a9854b', strength: 0.55, lasts: 16 },
  wetSand: { color: '#7d5f35', strength: 0.55, lasts: 8 },
  dirt: { color: '#7c5230', strength: 0.42, lasts: 12 },
};
/** The share of its time that a print takes to fade. */
const FADING = 0.45;
/** How far to the side of the middle a foot comes down, in metres. */
const ASIDE = 0.095;
/** Just above the ground, for them to lie on it. */
const LYING = 0.012;
/** A pad and three toes, as how far to the side and ahead they are, and half their width and length, in metres. */
const PAW = [
  [0, -0.012, 0.05, 0.041],
  [-0.046, 0.05, 0.018, 0.022],
  [0, 0.066, 0.019, 0.024],
  [0.046, 0.05, 0.018, 0.022],
] as const;

/** The paw prints everyone leaves behind on soft ground, for a while. */
export class Footprints {
  readonly mesh: THREE.InstancedMesh;
  /** When each one was made, how long it lasts, and how well it shows. */
  private lives = new THREE.InstancedBufferAttribute(new Float32Array(PRINTS * 3), 3);
  private time = { value: 0 };
  private next = 0;
  private helper = new THREE.Object3D();

  constructor() {
    const shape = mergeGeometries(
      PAW.map(([x, z, wide, long]) =>
        new THREE.CircleGeometry(1, 14)
          .rotateX(-Math.PI / 2)
          .scale(wide, 1, long)
          .translate(x, 0, z),
      ),
    );
    shape.setAttribute('life', this.lives);
    const material = litFromAbove({
      transparent: true,
      depthWrite: false,
      polygonOffset: true,
      polygonOffsetFactor: -2,
    });
    this.mesh = new THREE.InstancedMesh(shape, this.fade(material), PRINTS);
    this.mesh.setColorAt(0, new THREE.Color());
    this.mesh.receiveShadow = true;
    // Under the dust, and everything else that can be seen through
    this.mesh.renderOrder = -1;
    this.mesh.frustumCulled = false;
    this.mesh.count = 0;
  }

  /** They fade by themselves, so nothing has to be sent to the graphics card but new ones. */
  private fade(material: THREE.Material) {
    return changeShader(material, 'footprints', (shader) => {
      shader.uniforms.time = this.time;
      shader.vertexShader = shader.vertexShader
        .replace(
          '#include <common>',
          '#include <common>\nattribute vec3 life;\nuniform float time;\nvarying float shows;',
        )
        .replace(
          '#include <begin_vertex>',
          `#include <begin_vertex>
          float age = (time - life.x) / life.y;
          shows = life.z * (1.0 - smoothstep(${(1 - FADING).toFixed(2)}, 1.0, age));
          // Nothing left to draw
          if (age >= 1.0) transformed = vec3(0.0);`,
        );
      shader.fragmentShader = shader.fragmentShader
        .replace('#include <common>', '#include <common>\nvarying float shows;')
        .replace('#include <color_fragment>', '#include <color_fragment>\ndiffuseColor.a *= shows;');
    });
  }

  /** One print where someone stands, `side` being 1 for the left foot and -1 for the right one, or two at 0. */
  leave(
    pose: { x: number; y: number; z: number; yaw: number },
    ground: NonNullable<ReturnType<typeof feltAt>>,
    side: number,
  ) {
    // They'd be below what someone stands on, such as a log
    if (!isOnGround(pose)) return;
    if (side === 0) {
      for (const foot of [1, -1]) this.leave(pose, ground, foot);
      return;
    }
    // Water closes over them
    const kind = ground === 'puddle' ? null : KINDS[ground];
    if (!kind) return;
    const { x, z, yaw } = pose;
    const [px, pz] = [x + Math.cos(yaw) * ASIDE * side, z - Math.sin(yaw) * ASIDE * side];
    const i = this.next++ % PRINTS;
    const { helper, lives, mesh } = this;
    helper.position.set(px, land.terrainHeight(px, pz) + LYING, pz);
    // Flat on the slope, with its toes ahead
    const [ahead, across] = [slope(px, pz, Math.sin(yaw), Math.cos(yaw)), slope(px, pz, Math.cos(yaw), -Math.sin(yaw))];
    helper.rotation.set(-Math.atan(ahead), yaw - side * 0.1, Math.atan(across), 'YXZ');
    helper.updateMatrix();
    mesh.setMatrixAt(i, helper.matrix);
    mesh.setColorAt(i, new THREE.Color(kind.color));
    lives.setXYZ(i, this.time.value, kind.lasts, kind.strength);
    mesh.count = Math.min(this.next, PRINTS);
    for (const attribute of [mesh.instanceMatrix, mesh.instanceColor, lives]) {
      if (!attribute) continue;
      attribute.addUpdateRange(i * attribute.itemSize, attribute.itemSize);
      attribute.needsUpdate = true;
    }
  }

  update(seconds: number) {
    this.time.value += seconds;
  }

  dispose() {
    this.mesh.geometry.dispose();
    (this.mesh.material as THREE.Material).dispose();
    this.mesh.dispose();
  }
}

/** How steeply the ground goes up in a direction. */
function slope(x: number, z: number, dx: number, dz: number) {
  const reach = 0.1;
  return (
    (land.terrainHeight(x + dx * reach, z + dz * reach) - land.terrainHeight(x - dx * reach, z - dz * reach)) /
    (2 * reach)
  );
}
