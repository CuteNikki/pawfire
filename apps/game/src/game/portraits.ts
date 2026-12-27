import * as THREE from 'three';

import { NECKWEAR, sameLook, type Look } from '@campfire/shared';

import { Cat } from './cat';
import { catShapes, tallerWith } from './cat-shapes';
import { FAR_AWAY } from './detail';
import type { Drawn } from './picture-worker';
import { isShapeMade } from './shape-maker';
import { SHADOW_DEPTH } from './toon';

/** The width and height of a picture. Twice what the interface shows, for sharp screens. */
const PIXELS = 128;
/** What fits in a picture, in metres: a head with its ears, up to the edge of a circle. */
const FRAME = 1.16;
const HEAD_HEIGHT = 0.79;
const DISTANCE = 4;
/** How much more fits in it with a tall hat, as a share of how much higher that is: up to its tip. */
const TALL_HATS = 1.4;
const angleOf = (high: number) => THREE.MathUtils.radToDeg(2 * Math.atan(high / 2 / DISTANCE));
/** When there are many to take: how long it is from one to the next at least, in ms, for frames without any in between. */
const APART = 80;

let worker: Worker | null = null;

/**
 * Makes a picture of something that was drawn, as a data URL. The graphics card is still busy with it, and with
 * everything before it, which can take phones many frames. So that's waited for next to the game.
 */
function pictureOf(drawn: Drawn) {
  const drawing = (worker ??= new Worker(new URL('./picture-worker.ts', import.meta.url), { type: 'module' }));
  // One after the other, so the next one that comes is this one
  return new Promise<string>((done, fail) => {
    drawing.onmessage = ({ data }: MessageEvent<string>) => done(data);
    drawing.onerror = fail;
    drawing.postMessage(drawn, { transfer: [drawn.bitmap] });
  });
}

/** Somewhere to take pictures for the interface, in front of a plain wall. */
export class Studio {
  readonly scene = new THREE.Scene();
  private sun = new THREE.DirectionalLight('#ffe6bf', 2.5);

  constructor(
    private width: number,
    private height: number,
  ) {
    this.scene.background = new THREE.Color('#f3cfa6');

    // Shadows, as toon materials take the sun for a lamp without them. There is nothing here to cast any.
    this.sun.castShadow = true;
    this.sun.shadow.mapSize.set(16, 16);
    this.sun.shadow.camera.near = 1;
    this.sun.shadow.camera.far = 1 + SHADOW_DEPTH;
    this.sun.position.set(20, 40, 40);
    this.scene.add(this.sun, new THREE.HemisphereLight('#cfe6f5', '#c9b48a', 1.65));
  }

  /** Whether a picture is being made, in any of them. */
  static isBusy = false;

  /** A picture of what's in the scene, as a data URL. The renderer's canvas has to be drawn on again after this. */
  take(renderer: THREE.WebGLRenderer, camera: THREE.Camera) {
    const { domElement } = renderer;
    const { width, height } = this;
    const size = renderer.getSize(new THREE.Vector2());
    const share = Math.min(1, domElement.width / width, domElement.height / height);
    const [across, up] = [Math.floor(width * share), Math.floor(height * share)];
    const ratio = renderer.getPixelRatio();
    renderer.setViewport(0, 0, across / ratio, up / ratio);
    const newest = renderer.info.programs?.at(-1);
    renderer.render(this.scene, camera);
    // What's drawn with a new shader for the first time is missing on some pictures
    if (renderer.info.programs?.at(-1) !== newest) renderer.render(this.scene, camera);
    renderer.setViewport(0, 0, size.x, size.y);

    Studio.isBusy = true;
    // What's drawn now, as there's something else on the canvas soon. It's in the lower left corner.
    return createImageBitmap(domElement, 0, domElement.height - up, across, up)
      .then((bitmap) => pictureOf({ bitmap, width, height }))
      .finally(() => {
        Studio.isBusy = false;
      });
  }

  dispose() {
    this.sun.dispose();
  }
}

/** Takes pictures of cats' faces, for the interface. */
export class Portraits {
  private studio = new Studio(PIXELS, PIXELS);
  private camera = new THREE.PerspectiveCamera(angleOf(FRAME), 1, 1, DISTANCE * 2);
  private cat: Cat;
  private waiting: { look: Look; done: (picture: string) => void; picture: Promise<string> }[] = [];
  private takenAt = -Infinity;

  constructor(look: Look) {
    this.camera.position.set(0, HEAD_HEIGHT, DISTANCE);

    // As small as it is on a picture, it needs no finer ones on itself than someone far away.
    // With a bell, a hat and sleeves, for every material a cat can have to be in use from the start
    this.cat = new Cat({ ...look, neck: 'collar', hat: 'beanie', clothes: 'shirt' }, FAR_AWAY);
    this.cat.root.rotation.y = 0.28;
    this.studio.scene.add(this.cat.root);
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
    renderer.compile(this.studio.scene, this.camera);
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

  /** Takes one of the pictures there are to take, unless another one is still on its way. The renderer's canvas has to be drawn on again after this. */
  takeWaiting(renderer: THREE.WebGLRenderer) {
    const now = performance.now();
    if (Studio.isBusy || now - this.takenAt < APART) return;
    // Whoever isn't sculpted yet has to wait a little longer
    const at = this.waiting.findIndex(({ look }) => isShapeMade(look));
    const [next] = at < 0 ? [] : this.waiting.splice(at, 1);
    if (!next) return;
    this.takenAt = now;
    this.cat.setLook(next.look);
    this.frame(next.look);
    void this.studio.take(renderer, this.camera).then(next.done);
  }

  /** Has all of a hat be on the picture, and the chin where it always is. */
  private frame({ hat }: Look) {
    const more = tallerWith('cat', hat) * TALL_HATS;
    this.camera.fov = angleOf(FRAME + more);
    this.camera.position.y = HEAD_HEIGHT + more / 2;
    this.camera.updateProjectionMatrix();
  }

  dispose() {
    this.cat.dispose();
    this.studio.dispose();
  }
}
