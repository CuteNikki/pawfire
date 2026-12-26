import * as THREE from 'three';

const PIXELS = 64;
/** How dark it gets in the middle. */
const DARKEST = 0.5;

/** For whoever stands, when the sun casts no shadow of them: how dark, long and wide next to someone lying, and up to which height. */
const STANDING = { strength: 0.75, long: 0.42, wide: 0.72, highest: 1.6 };
/** Whether there's one under everyone, all the time. */
export const UNDER_EVERYONE = { value: false };

/** All of them share one, for as long as the game runs. */
let fade: THREE.Texture | null = null;

/** Dark in the middle, and gone at the edge. */
function makeFade() {
  const pixels = new Uint8Array(PIXELS * PIXELS * 4);
  for (let i = 0; i < PIXELS * PIXELS; i++) {
    const [x, y] = [i % PIXELS, Math.floor(i / PIXELS)].map((pixel) => ((pixel + 0.5) / PIXELS) * 2 - 1);
    const strength = 1 - THREE.MathUtils.smoothstep(Math.hypot(x ?? 0, y ?? 0), 0.35, 1);
    pixels.fill(Math.round(strength * 255), i * 4, i * 4 + 4);
  }
  const texture = new THREE.DataTexture(pixels, PIXELS, PIXELS);
  texture.magFilter = texture.minFilter = THREE.LinearFilter;
  texture.needsUpdate = true;
  return texture;
}

/**
 * The darkness right under a cat that sits or lies on the ground, where no light gets, wherever the sun is. With static
 * shadows it's also under those who stand, walk and jump, or they would seem to float.
 */
export class ContactShadow {
  readonly mesh: THREE.Mesh<THREE.PlaneGeometry, THREE.MeshBasicMaterial>;

  constructor() {
    const material = new THREE.MeshBasicMaterial({
      color: '#33201c',
      alphaMap: (fade ??= makeFade()),
      transparent: true,
      depthWrite: false,
      // The ground isn't perfectly flat, and must not come through
      polygonOffset: true,
      polygonOffsetFactor: -2,
      polygonOffsetUnits: -8,
    });
    // As long and wide as the cat, from its feet to its ears
    this.mesh = new THREE.Mesh(new THREE.PlaneGeometry(0.8, 1.3).rotateX(-Math.PI / 2), material);
    this.mesh.visible = false;
  }

  /**
   * Shows it along the slope the cat is on. `rest` is how much of it lies or sits there, from 0 to 1, and leaning ahead makes
   * the cat longer. `above` is how high it is over the ground, in metres, or null where there's none.
   */
  show(rest: number, lean: number, slope: THREE.Quaternion, above: number | null) {
    const { value: everyone } = UNDER_EVERYONE;
    const height = above ?? 0;
    const near = above === null ? 0 : 1 - THREE.MathUtils.clamp(height / STANDING.highest, 0, 1);
    const strength = Math.max(rest, everyone ? STANDING.strength * near : 0);
    const long = THREE.MathUtils.smoothstep(lean, 0.2, 1.3);
    this.mesh.visible = strength > 0.01;
    this.mesh.material.opacity = strength * DARKEST;
    this.mesh.quaternion.copy(slope);
    const { lerp } = THREE.MathUtils;
    this.mesh.scale.set(lerp(STANDING.wide, 1, rest), 1, lerp(STANDING.long, 0.6 + long * 0.4, rest));
    this.mesh.position.set(0, 0.008, (0.1 + long * 0.26) * rest).applyQuaternion(slope);
    this.mesh.position.y -= height;
  }

  dispose() {
    this.mesh.geometry.dispose();
    this.mesh.material.dispose();
  }
}
