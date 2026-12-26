import { describe, expect, test } from 'bun:test';
import * as THREE from 'three';

import { ARM_LENGTH, stretchable, stretchJoint, stretchJoints } from './cat-shapes';
import { joinParts } from './whole-cat';

/** So few triangles that nothing makes them fewer. */
const box = () => new THREE.BoxGeometry(0.1, 0.4, 0.1, 1, 8, 1).translate(0, -0.15, 0);

describe('a character as a whole', () => {
  test('has the corners of all of its parts, each on its own joint', () => {
    const [arm, hat] = [box(), box()];
    const whole = joinParts(
      [
        { piece: 'arm', shape: arm, joints: 3 },
        { piece: 'hat', shape: hat, joints: 7 },
      ],
      2,
    );
    const count = arm.getAttribute('position').count;
    expect(whole?.getAttribute('position').count).toBe(count * 2);
    expect(whole?.index?.count).toBe((arm.index?.count ?? 0) * 2);
    expect(new Set(whole?.getAttribute('piece').array)).toEqual(new Set([1, 5]));
    const joints = whole?.getAttribute('skinIndex');
    for (let i = 0; i < count * 2; i++) {
      expect(joints?.getX(i)).toBe(whole?.getAttribute('piece').getX(i) === 1 ? 3 : 7);
      expect(whole?.getAttribute('skinWeight').getX(i)).toBe(1);
    }
  });

  test('leaves out corners that no triangle needs', () => {
    const shape = box();
    shape.setIndex([0, 1, 2, 2, 1, 3]);
    const whole = joinParts([{ piece: 'body', shape, joints: 0 }], 2);
    expect(whole?.getAttribute('position').count).toBe(4);
    expect([...(whole?.index?.array ?? [])]).toEqual([0, 1, 2, 2, 1, 3]);
  });

  test('keeps what a skin knows about its joints', () => {
    const shape = box();
    const { count } = shape.getAttribute('position');
    shape.setAttribute('skinIndex', new THREE.BufferAttribute(new Uint16Array(count * 4).fill(1), 4));
    shape.setAttribute('skinWeight', new THREE.BufferAttribute(new Float32Array(count * 4).fill(0.25), 4));
    const whole = joinParts([{ piece: 'head', shape, joints: [4, 9] }], 2);
    expect(new Set(whole?.getAttribute('skinIndex').array)).toEqual(new Set([9]));
    expect(new Set(whole?.getAttribute('skinWeight').array)).toEqual(new Set([0.25]));
  });

  test('stretches its arms just as far by their joints', () => {
    const arm = stretchable(box());
    const [position, further] = [arm.getAttribute('position'), arm.morphAttributes.position?.[0]];
    const joints = [new THREE.Object3D(), new THREE.Object3D(), new THREE.Object3D()] as const;
    for (const longer of [0, 0.3, 0.9]) {
      stretchJoints(joints[1], joints[2], longer);
      for (const joint of joints) joint.updateMatrix();
      for (let i = 0; i < position.count; i++) {
        const spot = new THREE.Vector3().fromBufferAttribute(position, i);
        const wanted = spot.y + (further?.getY(i) ?? NaN) * longer;
        const joint = joints[stretchJoint(spot.y)];
        expect(spot.applyMatrix4(joint?.matrix ?? new THREE.Matrix4()).y).toBeCloseTo(wanted, 6);
      }
    }
    expect(joints[2].position.y).toBeCloseTo(-ARM_LENGTH * 0.9, 6);
  });
});
