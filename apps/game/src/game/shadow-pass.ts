import * as THREE from 'three';

import { castShapeOf } from './casters';
import { isStill } from './fire-light';
import { LayeredShadow, type Casters } from './layered-shadow';
import { Quiet } from './quiet';

/** Lights without shadows don't get here. */
type CastingLight = THREE.Light & { shadow: THREE.LightShadow };

function findCasters(part: THREE.Object3D, found: THREE.Mesh[]) {
  if (!part.visible || (part instanceof Quiet && part.shadowless)) return;
  // What it's made of comes along with it
  if (part.castShadow && part instanceof THREE.Mesh) found.push(part);
  else for (const child of part.children) findCasters(child, found);
}

/**
 * Has a renderer look for what casts shadows once per picture. Three.js looks through the whole world again for every
 * side of every light, with all the bones of everyone in it. The sun's can do without what stands still most of the time.
 */
export function findCastersOnce(renderer: THREE.WebGLRenderer) {
  const { shadowMap } = renderer;
  const draw = shadowMap.render.bind(shadowMap);
  const flat = new THREE.Scene();
  shadowMap.render = (lights, scene, camera) => {
    const due = (lights as CastingLight[]).filter(({ shadow }) => shadow.autoUpdate || shadow.needsUpdate);
    if (!due.length) return;
    const found: THREE.Mesh[] = [];
    findCasters(scene, found);
    const simpler = found.flatMap((mesh) => {
      const cast = castShapeOf(mesh);
      return cast ? [{ mesh, cast, shape: mesh.geometry }] : [];
    });
    for (const { mesh, cast } of simpler) mesh.geometry = cast;
    for (const light of due) {
      const drawThose = (casters: Casters) => {
        // Not added to it, or they would be gone from where they are
        flat.children = casters === 'all' ? found : found.filter((mesh) => isStill(mesh) === (casters === 'still'));
        draw([light], flat, camera);
      };
      if (light.shadow instanceof LayeredShadow) light.shadow.drawWith(renderer, drawThose);
      else drawThose('all');
    }
    for (const { mesh, shape } of simpler) mesh.geometry = shape;
    flat.children = [];
  };
}
