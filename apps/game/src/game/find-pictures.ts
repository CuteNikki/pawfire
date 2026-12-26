import * as THREE from 'three';

import { SHOES, type Catch, type Find } from '@campfire/shared';

import { Prize } from './catches';
import { Studio } from './portraits';

/** The size of a picture, twice what the interface shows. */
export const FIND_PICTURE = { width: 336, height: 192 };
/** How much of a picture is left free around what's on it. */
const MARGIN = 1.2;
const DISTANCE = 4;
/** Turned a little to the camera, so that it isn't flat. */
const TURN = { yaw: -0.35, pitch: 0.12 };
/** How often laces are moved until they hang still. */
const SETTLE = 90;
/** One that shows it well. */
const SIZE = 60;

const isShoe = (find: Find): find is (typeof SHOES)[number] => (SHOES as readonly Find[]).includes(find);
const exampleOf = (find: Find): Catch =>
  isShoe(find) ? { kind: 'boot', size: SIZE, style: SHOES.indexOf(find) } : { kind: find, size: SIZE, style: 0 };

/** Takes pictures of what there is to catch, one after the other. */
export class FindPictures {
  private studio = new Studio(FIND_PICTURE.width, FIND_PICTURE.height);
  private camera = new THREE.OrthographicCamera(-1, 1, 1, -1, 0.1, DISTANCE * 2);
  /** For what someone hasn't caught yet. */
  private shape = new THREE.MeshBasicMaterial({ color: '#8f6a55' });
  /** What was drawn last in its own colors, which keeps the shaders for that in use for the next one. */
  private last: Prize | null = null;
  private waiting: { find: Find; known: boolean; done: (picture: string) => void }[] = [];

  constructor() {
    this.camera.position.z = DISTANCE;
  }

  /** As a data URL. */
  take(find: Find, known: boolean) {
    const { promise, resolve: done } = Promise.withResolvers<string>();
    this.waiting.push({ find, known, done });
    return promise;
  }

  /** Takes one, if there's one to take and no other is still on its way. The renderer's canvas has to be drawn on again after this. */
  takeWaiting(renderer: THREE.WebGLRenderer) {
    const next = Studio.isBusy ? undefined : this.waiting.shift();
    if (!next) return;
    const prize = new Prize(exampleOf(next.find));
    prize.mesh.rotation.set(TURN.pitch, TURN.yaw, 0);
    for (let i = 0; i < SETTLE; i++) prize.update(1 / 60);

    const { scene } = this.studio;
    scene.add(prize.mesh, prize.loose);
    const box = new THREE.Box3()
      .setFromObject(prize.mesh, true)
      .union(new THREE.Box3().setFromObject(prize.loose, true));
    const [size, middle] = [box.getSize(new THREE.Vector3()), box.getCenter(new THREE.Vector3())];
    const ratio = FIND_PICTURE.width / FIND_PICTURE.height;
    const half = (Math.max(size.y, size.x / ratio) / 2) * MARGIN;
    Object.assign(this.camera, { left: -half * ratio, right: half * ratio, top: half, bottom: -half });
    this.camera.position.set(middle.x, middle.y, DISTANCE);
    this.camera.updateProjectionMatrix();

    scene.overrideMaterial = next.known ? null : this.shape;
    void this.studio.take(renderer, this.camera).then(next.done);
    scene.remove(prize.mesh, prize.loose);
    if (next.known) {
      this.last?.dispose();
      this.last = prize;
    } else prize.dispose();
  }

  dispose() {
    this.last?.dispose();
    this.studio.dispose();
    this.shape.dispose();
  }
}
