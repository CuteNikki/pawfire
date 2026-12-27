// What tools/compare/pictures/take.ts shows of Pawfire: its own sky, weather and shadows over a plain ground with a few boxes, as
// tests/scenes/sky.gd has them. `window.show(spec)` draws one picture.
import * as THREE from '../../../../pawfire/apps/game/node_modules/three';
import { castShadows } from '../../../../pawfire/apps/game/src/game/casters';
import { CHOSEN } from '../../../../pawfire/apps/game/src/game/chosen';
import { Fireflies } from '../../../../pawfire/apps/game/src/game/fireflies';
import { Fireworks } from '../../../../pawfire/apps/game/src/game/festive/fireworks';
import { land } from '../../../../pawfire/apps/game/src/game/here';
import { Precipitation } from '../../../../pawfire/apps/game/src/game/precipitation';
import { findCastersOnce } from '../../../../pawfire/apps/game/src/game/shadow-pass';
import { Sky } from '../../../../pawfire/apps/game/src/game/sky';
import { changeShader } from '../../../../pawfire/apps/game/src/game/scatter';
import { RIM, softToon, toon } from '../../../../pawfire/apps/game/src/game/toon';
import { WeatherNow } from '../../../../pawfire/apps/game/src/game/weather';
import { SHADOW_DISTANCES } from '../../../../pawfire/apps/game/src/settings';
import type { Moment } from './moment';

const REACH = 26;
const STEP = 0.05;
/** A round island that the scene in Godot can have as well, with the rainbow straight ahead. */
const ROUND = 60;
function simplify() {
  Object.assign(land.winter.tree, { x: 0, z: -10 });
  land.coastDistance = (x, z) => Math.hypot(x, z) - ROUND;
}

async function show(spec: Moment) {
  simplify();
  document.body.replaceChildren();
  const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
  renderer.setSize(innerWidth, innerHeight);
  document.body.append(renderer.domElement);
  renderer.shadowMap.enabled = true;
  findCastersOnce(renderer as any);
  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(spec.fov, innerWidth / innerHeight, 0.1, 600);
  camera.position.set(...spec.camera);
  camera.lookAt(...spec.at);
  camera.updateMatrixWorld();
  const eyes = new THREE.Vector3(...spec.eyes);
  CHOSEN.particles.value = 1;

  const sky = new Sky() as any;
  scene.fog = sky.fog;
  scene.add(sky.root);
  if (spec.ground) {
    const add = (shape: THREE.BufferGeometry, [x, y, z]: number[], material: THREE.Material, casts = true) => {
      const mesh = new THREE.Mesh(shape as any, material as any);
      mesh.position.set(x!, y!, z!);
      if (casts) castShadows(mesh as any);
      mesh.receiveShadow = true;
      scene.add(mesh);
      return mesh;
    };
    const [sand, wood, fur] = [toon({ color: '#e5b36c' }), toon({ color: '#a8703f' }), changeShader(softToon({ color: '#f2b27a' }), 'rim', (shader) => { shader.fragmentShader = shader.fragmentShader.replace('#include <opaque_fragment>', RIM); })] as any[];
    add(new THREE.PlaneGeometry(1000, 1000).rotateX(-Math.PI / 2), [0, 0, 0], sand, false);
    for (const [w, h, d, x, y, z, turn] of spec.boxes) add(new THREE.BoxGeometry(w, h, d), [x!, y!, z!], wood).rotation.y = turn!;
    for (const [r, x, y, z, soft] of spec.balls) add(new THREE.SphereGeometry(r, 32, 20), [x!, y!, z!], soft ? fur : wood);
    for (const [r, h, x, z] of spec.trunks) add(new THREE.CylinderGeometry(r, r, h, 24), [x!, h! / 2, z!], wood);
  }
  sky.setShadows(spec.shadows);
  sky.setShadowReach(REACH * SHADOW_DISTANCES[spec.distance]);
  sky.hour = spec.hour;
  sky.aurora = spec.aurora;
  sky.rainbow = spec.season === 'pride';
  sky.clouds.shown = spec.clouds;
  sky.islands.parent.add(sky.islands);
  const now = new WeatherNow();
  const precipitation = new Precipitation() as any;
  if (spec.falls) scene.add(precipitation.root);
  const flies = new Fireflies([{ x: 0, y: 0, z: 0 }, { x: 4, y: 0, z: 2 }, { x: -3, y: 0, z: -2 }]);
  if (spec.flies) scene.add(flies.points as any);
  const fireworks = spec.season === 'newyear' ? new Fireworks() : null;
  if (fireworks) scene.add(fireworks.root as any);
  const draw = (seconds: number, time: number) => {
    const lightning = spec.lightning as any;
    now.update(spec.weather as any, seconds, lightning, { hidden: false, lies: 0, turning: false });
    Object.assign(sky.weather, { overcast: now.now.overcast, gloom: now.now.gloom, haze: now.now.haze, bolt: now.bolt, flash: now.flash });
    sky.lightning = lightning;
    sky.update(seconds, eyes, camera.position);
    precipitation.update(seconds, now.now, eyes);
    flies.update(time, seconds, sky.dark, innerHeight, () => undefined);
    fireworks?.update({ now: spec.now, dark: sky.dark, height: innerHeight } as any);
  };
  for (let time = 0; time < spec.seconds; time += STEP) draw(STEP, time);
  for (let i = 0; i < 8; i++) {
    draw(0, spec.seconds);
    renderer.render(scene as any, camera as any);
    await new Promise(requestAnimationFrame);
  }
}
Object.assign(window, { show });
