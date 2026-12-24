import * as THREE from 'three';

const PIXELS = 64;
/** How dark it gets in the middle. */
const DARKEST = 0.5;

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

/** The darkness right under a cat that sits or lies on the ground, where no light gets, wherever the sun is. */
export class ContactShadow {
  readonly mesh: THREE.Mesh<THREE.PlaneGeometry, THREE.MeshBasicMaterial>;

  constructor() {
    const material = new THREE.MeshBasicMaterial({
      color: '#33201c',
      alphaMap: makeFade(),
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

  /** Shows it `strength` strong, from 0 to 1, along the slope the cat is on. Leaning ahead makes the cat longer. */
  show(strength: number, lean: number, slope: THREE.Quaternion) {
    const long = THREE.MathUtils.smoothstep(lean, 0.2, 1.3);
    this.mesh.visible = strength > 0.01;
    this.mesh.material.opacity = strength * DARKEST;
    this.mesh.quaternion.copy(slope);
    this.mesh.scale.set(1, 1, 0.6 + long * 0.4);
    this.mesh.position.set(0, 0.008, 0.1 + long * 0.26).applyQuaternion(slope);
  }

  dispose() {
    this.mesh.geometry.dispose();
    this.mesh.material.alphaMap?.dispose();
    this.mesh.material.dispose();
  }
}
