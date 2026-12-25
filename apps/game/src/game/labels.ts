import * as THREE from 'three';

/** Labels stay this far past the sides of the picture, in pixels: half as wide as the widest one, and a bit. */
const PAST = 160;

/** A piece of the page above a spot in the world, with its middle and its bottom edge there. */
export class Label extends THREE.Object3D {
  private style: { display?: string; transform?: string; zIndex?: string } = {};

  constructor(readonly element: HTMLElement) {
    super();
  }

  /** Whether it and all it's part of are to be seen. */
  get isShown() {
    if (!this.visible) return false;
    let { parent } = this;
    while (parent?.visible) ({ parent } = parent);
    return parent === null;
  }

  /** Changes only what's different, as the browser works out the page again for every change. */
  set(style: Label['style']) {
    for (const key of Object.keys(style) as (keyof Label['style'])[]) {
      const value = style[key];
      if (value === undefined || value === this.style[key]) continue;
      this.style[key] = this.element.style[key] = value;
    }
  }
}

/**
 * Keeps labels over their spots. Three.js has a renderer for that too, but it looks for them in the whole world, and
 * works out where everything is a second time.
 */
export class Labels {
  readonly element = document.createElement('div');
  private labels = new Set<Label>();
  private size = { width: 0, height: 0 };
  private toPicture = new THREE.Matrix4();
  private spot = new THREE.Vector3();

  add(label: Label) {
    this.labels.add(label);
    label.set({ display: 'none' });
    this.element.append(label.element);
  }

  remove(label: Label) {
    this.labels.delete(label);
    label.element.remove();
  }

  setSize(width: number, height: number) {
    this.size = { width, height };
  }

  /** Once the picture is drawn, which is when it's known where everything is. */
  update(camera: THREE.Camera) {
    const { size, spot } = this;
    this.toPicture.multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse);
    const shown: { label: Label; depth: number }[] = [];
    for (const label of this.labels) {
      spot.setFromMatrixPosition(label.matrixWorld).applyMatrix4(this.toPicture);
      const x = ((spot.x + 1) / 2) * size.width;
      const y = ((1 - spot.y) / 2) * size.height;
      const isInPicture = Math.abs(spot.z) <= 1 && x > -PAST && x < size.width + PAST;
      if (!isInPicture || !label.isShown) {
        label.set({ display: 'none' });
        continue;
      }
      label.set({ display: '', transform: `translate(-50%, -100%) translate(${x}px, ${y}px)` });
      shown.push({ label, depth: spot.z });
    }
    // Whoever is closer is in front
    shown.sort((a, b) => b.depth - a.depth).forEach(({ label }, i) => label.set({ zIndex: String(i) }));
  }
}
