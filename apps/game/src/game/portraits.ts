import * as THREE from 'three';

import { NECKWEAR, sameLook, type Look } from '@campfire/shared';
import { nextFrame } from '@/next-frame';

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

/**
 * What was just drawn, from the lower left corner on. The graphics card is still busy with it then, and with everything
 * before it, so this comes a few frames later instead of having the game wait.
 */
async function readDrawn(gl: WebGL2RenderingContext, width: number, height: number) {
  const buffer = gl.createBuffer();
  gl.bindBuffer(gl.PIXEL_PACK_BUFFER, buffer);
  gl.bufferData(gl.PIXEL_PACK_BUFFER, width * height * 4, gl.STREAM_READ);
  gl.readPixels(0, 0, width, height, gl.RGBA, gl.UNSIGNED_BYTE, 0);
  gl.bindBuffer(gl.PIXEL_PACK_BUFFER, null);
  const done = gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0);
  gl.flush();
  // A lost graphics card never gets there, and says so
  if (done) while (gl.clientWaitSync(done, 0, 0) === gl.TIMEOUT_EXPIRED) await nextFrame();
  const pixels = new Uint8ClampedArray(width * height * 4);
  gl.bindBuffer(gl.PIXEL_PACK_BUFFER, buffer);
  gl.getBufferSubData(gl.PIXEL_PACK_BUFFER, 0, pixels);
  gl.bindBuffer(gl.PIXEL_PACK_BUFFER, null);
  gl.deleteBuffer(buffer);
  gl.deleteSync(done);
  return pixels;
}

/** The graphics card counts rows from the bottom, pictures from the top. */
function upsideDown(pixels: Uint8ClampedArray, width: number) {
  const turned = new Uint8ClampedArray(pixels.length);
  const row = width * 4;
  for (let at = 0; at < pixels.length; at += row) turned.set(pixels.subarray(at, at + row), pixels.length - at - row);
  return turned;
}

/** One that the graphics card has nothing to do with, as it's read again right away. */
function canvasOf(width: number, height: number) {
  const context = Object.assign(document.createElement('canvas'), { width, height }).getContext('2d', {
    willReadFrequently: true,
  });
  if (!context) throw new Error('There are no more canvases');
  return context;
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

  /**
   * Whether a picture is on its way back from the graphics card, in any of them. With a second one at the same time,
   * browsers have the game wait for both, which takes twenty times as long.
   */
  static isBusy = false;

  /** A picture of what's in the scene, as a data URL. The renderer's canvas has to be drawn on again after this. */
  async take(renderer: THREE.WebGLRenderer, camera: THREE.Camera) {
    const { domElement } = renderer;
    const { width, height } = this;
    const size = renderer.getSize(new THREE.Vector2());
    const share = Math.min(1, domElement.width / width, domElement.height / height);
    const [across, up] = [Math.floor(width * share), Math.floor(height * share)];
    const ratio = renderer.getPixelRatio();
    renderer.setViewport(0, 0, across / ratio, up / ratio);
    renderer.render(this.scene, camera);
    renderer.setViewport(0, 0, size.x, size.y);

    Studio.isBusy = true;
    const pixels = await readDrawn(renderer.getContext() as WebGL2RenderingContext, across, up).finally(() => {
      Studio.isBusy = false;
    });
    const picture = canvasOf(across, up);
    picture.putImageData(new ImageData(upsideDown(pixels, across), across), 0, 0);
    if (share === 1) return picture.canvas.toDataURL();
    const whole = canvasOf(width, height);
    whole.drawImage(picture.canvas, 0, 0, width, height);
    return whole.canvas.toDataURL();
  }

  dispose() {
    this.sun.dispose();
  }
}

/** Takes pictures of cats' faces, for the interface. */
export class Portraits {
  private studio = new Studio(PIXELS, PIXELS);
  private camera = new THREE.PerspectiveCamera(
    THREE.MathUtils.radToDeg(2 * Math.atan(FRAME / 2 / DISTANCE)),
    1,
    1,
    DISTANCE * 2,
  );
  private cat: Cat;
  private waiting: { look: Look; done: (picture: string) => void; picture: Promise<string> }[] = [];

  constructor(look: Look) {
    this.camera.position.set(0, HEAD_HEIGHT, DISTANCE);

    // With a bell, a hat and sleeves, for every material a cat can have to be in use from the start
    this.cat = new Cat({ ...look, neck: 'collar', hat: 'beanie', clothes: 'shirt' });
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
    if (Studio.isBusy) return;
    // Whoever isn't sculpted yet has to wait a little longer
    const at = this.waiting.findIndex(({ look }) => isShapeMade(look));
    const [next] = at < 0 ? [] : this.waiting.splice(at, 1);
    if (!next) return;
    this.cat.setLook(next.look);
    void this.studio.take(renderer, this.camera).then(next.done);
  }

  dispose() {
    this.cat.dispose();
    this.studio.dispose();
  }
}
