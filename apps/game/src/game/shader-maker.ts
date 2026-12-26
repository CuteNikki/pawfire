import * as THREE from 'three';

import { nextFrame } from '@/next-frame';

/** How many ms of a frame go to finding out which shaders there are to make. */
const BUDGET = 2;
/**
 * How many are made at once at most, and how long they may take together, in ms. As long as they're quicker than that,
 * as the browser still has them from the last time, there are twice as many the next time, and only one if not.
 */
const AT_ONCE = { most: 16, time: 24 };

/** Whether light falls on it, as opposed to outlines, glows and all else that looks the same in the dark. */
const isLit = (material: THREE.Material) =>
  material instanceof THREE.MeshToonMaterial ||
  material instanceof THREE.MeshLambertMaterial ||
  (material instanceof THREE.ShaderMaterial && material.lights);

const isDrawn = (part: THREE.Object3D): part is THREE.Mesh =>
  part instanceof THREE.Mesh || part instanceof THREE.Points || part instanceof THREE.Sprite;

/** Some things for the renderer to compile, of which it only gets to see as many as there's time for. */
class Queue extends THREE.Object3D {
  constructor(
    private things: THREE.Object3D[],
    private isEnough: () => boolean,
  ) {
    super();
  }

  get isEmpty() {
    return !this.things.length;
  }

  override traverse(callback: (thing: THREE.Object3D) => void) {
    for (let next = this.things.pop(); next; next = this.things.pop()) {
      callback(next);
      if (this.isEnough()) return;
    }
  }
}

/**
 * Has everything ready that shadows are drawn with, also of what isn't there yet, or for lights that have none so far.
 * Three.js only makes those shaders once the first of its kind is drawn, and has the game wait for them.
 */
export async function makeCasters(renderer: THREE.WebGLRenderer, scene: THREE.Scene, camera: THREE.Camera) {
  const casters = new Map<THREE.Material, THREE.Mesh>();
  scene.traverse((part) => {
    if (!(part instanceof THREE.Mesh) || !part.castShadow) return;
    for (const caster of [part.customDepthMaterial, part.customDistanceMaterial])
      if (caster && !casters.has(caster)) casters.set(caster, part);
  });
  // Shaders for the screen would be other ones
  const target = new THREE.WebGLRenderTarget(1, 1);
  renderer.setRenderTarget(target);
  const ready = [...casters].map(([caster, mesh]) => {
    const { material } = mesh;
    mesh.material = caster;
    const done = renderer.compileAsync(new Queue([mesh], () => true), camera, scene);
    mesh.material = material;
    // Or the first shadow would ask for a shader once more, and get another one if the lights have changed by then
    (renderer.properties.get(caster) as { __version: number }).__version = caster.version;
    return done;
  });
  renderer.setRenderTarget(null);
  target.dispose();
  await Promise.all(ready);
}

interface Making {
  renderer: THREE.WebGLRenderer;
  scene: THREE.Scene;
  camera: THREE.Camera;
  /** What needs shaders, */
  root: THREE.Object3D;
  /** or only what light falls on. The renderer would draw with those for the rest right away, before they're done. */
  onlyLit?: boolean;
  /** Has everything be as the shaders are for, until what it returns is called. */
  pose: () => () => void;
}

/**
 * Makes the shaders for something while the game goes on, only a few at once with frames in between. Browsers draw
 * nothing while they make some, even in the background, so all of them at once would stop the game for up to seconds.
 */
export async function makeShaders({ renderer, scene, camera, root, onlyLit = false, pose }: Making) {
  const { programs } = renderer.info;
  if (!programs) return;
  const gl = renderer.getContext();
  const parallel = renderer.extensions.get('KHR_parallel_shader_compile') as { COMPLETION_STATUS_KHR: number } | null;
  const things: THREE.Object3D[] = [];
  root.traverse((part) => {
    if (isDrawn(part) && (!onlyLit || [part.material].flat().every(isLit))) things.push(part);
  });

  const isDone = ({ program }: (typeof programs)[number]) =>
    !parallel || gl.getProgramParameter(program as WebGLProgram, parallel.COMPLETION_STATUS_KHR) !== false;
  let [known, start, count] = [0, 0, 1];
  const queue = new Queue(things, () => programs.length >= known + count || performance.now() - start > BUDGET);
  await nextFrame();
  while (!queue.isEmpty) {
    [known, start] = [programs.length, performance.now()];
    const back = pose();
    renderer.compile(queue, camera, scene);
    back();
    const made = programs.slice(known);
    do await nextFrame();
    while (!made.every(isDone));
    // The browser is asked for all there is to know about each the first time, unless it's gone again by now
    for (const program of made) if (programs.includes(program)) program.getUniforms();
    if (made.length) count = performance.now() - start < AT_ONCE.time ? Math.min(count * 2, AT_ONCE.most) : 1;
  }
}
