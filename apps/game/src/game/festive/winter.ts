import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { CLOTH_PAINTS } from '../looks';
import { snowless } from '../outside';
import { join, markFolds, ring, sculpt, stick } from '../sculpt';
import { outlined, softToon, thinner, toon } from '../toon';
import { at, ball, part, standing, type Festivity } from './parts';

const { cos, PI, sin } = Math;
const COAL = '#3a2f38';

/** How thick his lines are, as a share of the usual ones: he's white on white, where they stand out. */
const LINE = 0.5;

/** The same scarf the characters wear, wrapped twice, for his wider neck. */
function makeScarf(line: THREE.Material) {
  const y = 0.985;
  const wrap = join(
    0.018,
    ring([0, y + 0.022, 0], [0.205, 0.2], 0.052, 0.8),
    ring([0, y - 0.036, 0.004], [0.232, 0.226], 0.052, 0.8),
  );
  const end = stick([0.1, y - 0.045, 0.252], [0.14, y - 0.255, 0.305], 0.056, 0.068, 0.5);
  const field = join(0.015, wrap, end);
  const scarf = markFolds(sculpt(field, [-0.34, 0.6, -0.34], [0.34, 1.12, 0.42], 0.0105), field);
  return outlined(scarf, snowless(softToon({ color: CLOTH_PAINTS.cherry.color })), line);
}

/** Three balls of snow with a face, looking towards +z. */
export function makeSnowman() {
  const [snow, face] = ['#f4f8ff', at(0, 1.13, 0)];
  const balls = [
    ball(0.42, snow, at(0, 0.32, 0), [1, 0.92, 1]),
    ball(0.31, snow, at(0, 0.79, 0), [1, 0.95, 1]),
    ball(0.235, snow, face, [1.06, 0.97, 1]),
  ];
  const parts = [part(new THREE.ConeGeometry(0.035, 0.21, 10).rotateX(PI / 2).translate(0, 1.155, 0.32), '#f08a3c')];
  const coal: THREE.BufferGeometry[] = [];
  const onFace = (turn: number, up: number, size: number) =>
    coal.push(
      ball(size, COAL, at(sin(turn) * cos(up) * 0.245, sin(up) * 0.225, cos(turn) * cos(up) * 0.232).add(face)),
    );
  for (const side of [-1, 1]) {
    onFace(side * 0.36, 0.36, 0.028);
    for (const [turn, up] of [
      [0.13, -0.24],
      [0.34, -0.14],
    ] as const)
      onFace(side * turn, up, 0.016);
    const arm = (from: THREE.Vector3, to: THREE.Vector3, thick: number) => {
      const way = to.clone().sub(from);
      const turned = new THREE.Quaternion().setFromUnitVectors(at(0, 1, 0), way.clone().normalize());
      const middle = from.clone().lerp(to, 0.5);
      return part(
        new THREE.CylinderGeometry(thick * 0.7, thick, way.length(), 6)
          .applyQuaternion(turned)
          .translate(middle.x, middle.y, middle.z),
        '#7a5238',
      );
    };
    const [elbow, hand] = [at(side * 0.46, 0.96, 0.08), at(side * 0.62, 1.17, 0.1)];
    parts.push(arm(at(side * 0.24, 0.85, 0.04), elbow, 0.021), arm(elbow, hand, 0.017));
    parts.push(arm(elbow, at(side * 0.66, 0.98, 0.12), 0.013));
  }
  for (const height of [0.72, 0.86]) coal.push(ball(0.024, COAL, at(0, height, height > 0.8 ? 0.302 : 0.304)));
  const snowman = new THREE.Group();
  const line = thinner(LINE);
  // No snow settles on the rest of him, or he'd lose his eyes
  const plain = snowless(toon({ vertexColors: true }));
  const coals = new THREE.Mesh(mergeGeometries(coal), plain);
  snowman.add(
    standing(mergeGeometries(balls), line),
    outlined(mergeGeometries(parts), plain, line, true),
    coals,
    makeScarf(line),
  );
  return snowman;
}

/** Only a snowman, while nobody celebrates anything. */
export const WINTER: Festivity = { make: { snowman: makeSnowman } };
