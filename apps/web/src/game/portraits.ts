import * as THREE from 'three';

import { NECKWEAR, sameLook, type Look } from '@campfire/shared';

import { Cat } from './cat';
import { catShapes } from './cat-shapes';
import { isShapeMade } from './shape-maker';
import { SHADOW_DEPTH } from './toon';

/** The width and height of a picture. Twice what the interface shows, for sharp screens. */
const PIXELS = 128;
/** What fits in a picture, in metres: a head with its ears, up to the edge of a circle. */
const FRAME = 1.16;
const HEAD_HEIGHT = 0.79;
const DISTANCE = 4;
/** How much of a frame goes to taking them, in ms, for a whole menu to fill up quickly without the game stopping. */
const BUDGET = 6;

/** Takes pictures of cats' faces, for the interface. */
export class Portraits {
  private scene = new THREE.Scene();
  private camera = new THREE.PerspectiveCamera(
    THREE.MathUtils.radToDeg(2 * Math.atan(FRAME / 2 / DISTANCE)),
    1,
    1,
    DISTANCE * 2,
  );
  private sun = new THREE.DirectionalLight('#ffe6bf', 2.5);
  private cat: Cat;
  private canvas = document.createElement('canvas');
  private waiting: { look: Look; done: (picture: string) => void; picture: Promise<string> }[] = [];

  constructor(look: Look) {
    this.canvas.width = this.canvas.height = PIXELS;
    this.scene.background = new THREE.Color('#f3cfa6');
    this.camera.position.set(0, HEAD_HEIGHT, DISTANCE);

    // Shadows, as toon materials take the sun for a lamp without them. There is nothing here to cast any.
    this.sun.castShadow = true;
    this.sun.shadow.mapSize.set(16, 16);
    this.sun.shadow.camera.near = 1;
    this.sun.shadow.camera.far = 1 + SHADOW_DEPTH;
    this.sun.position.set(20, 40, 40);
    this.scene.add(this.sun, new THREE.HemisphereLight('#cfe6f5', '#c9b48a', 1.65));

    // With a bell, a hat and sleeves, for every material a cat can have to be in use from the start
    this.cat = new Cat({ ...look, neck: 'collar', hat: 'beanie', clothes: 'shirt' });
    this.cat.root.rotation.y = 0.28;
    this.scene.add(this.cat.root);
  }

  /**
   * Makes everything that takes long the first time a cat is drawn in `world`, or in a picture. Otherwise the
   * game would stutter when someone joins with, say, the first scarf, or lies down.
   */
  prepare(renderer: THREE.WebGLRenderer, world: THREE.Scene) {
    for (const kind of NECKWEAR) if (kind !== 'none') catShapes.neckwear(kind);
    void catShapes.touching;
    // This cat keeps the shaders in use, also when nobody else wears what they draw
    renderer.compile(this.cat.root, this.camera, world);
    renderer.compile(this.scene, this.camera);
  }

  /** A picture of a cat with this look, as a data URL. */
  take(look: Look) {
    // Not twice, if someone else is waiting for the same one
    const same = this.waiting.find((other) => sameLook(other.look, look));
    if (same) return same.picture;
    const { promise: picture, resolve: done } = Promise.withResolvers<string>();
    this.waiting.push({ look, done, picture });
    return picture;
  }

  /** Takes some of the pictures there are to take. The renderer's canvas has to be drawn on again after this. */
  takeWaiting(renderer: THREE.WebGLRenderer) {
    const start = performance.now();
    while (performance.now() - start < BUDGET) {
      // Whoever isn't sculpted yet has to wait a little longer
      const at = this.waiting.findIndex(({ look }) => isShapeMade(look));
      const [next] = at < 0 ? [] : this.waiting.splice(at, 1);
      if (!next) return;
      this.takeOne(renderer, next);
    }
  }

  private takeOne(renderer: THREE.WebGLRenderer, next: (typeof this.waiting)[number]) {
    this.cat.setLook(next.look);

    const { domElement } = renderer;
    const whole = renderer.getSize(new THREE.Vector2());
    const size = Math.min(PIXELS, domElement.width, domElement.height);
    const cssSize = size / renderer.getPixelRatio();
    renderer.setViewport(0, 0, cssSize, cssSize);
    renderer.render(this.scene, this.camera);
    renderer.setViewport(0, 0, whole.x, whole.y);

    // The renderer counts from the bottom, the canvas from the top
    this.canvas.getContext('2d')?.drawImage(domElement, 0, domElement.height - size, size, size, 0, 0, PIXELS, PIXELS);
    next.done(this.canvas.toDataURL());
  }

  dispose() {
    this.cat.dispose();
    this.sun.dispose();
  }
}
