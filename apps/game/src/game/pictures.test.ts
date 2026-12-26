import { expect, test } from 'bun:test';
import * as THREE from 'three';

import { sendPictures } from './pictures';

test('every picture is sent once, also those on what is hidden', () => {
  const [cloth, sign] = [new THREE.Texture(), new THREE.Texture()];
  const wears = (map: THREE.Texture | null) => new THREE.Mesh(undefined, new THREE.MeshBasicMaterial({ map }));
  const hidden = wears(sign);
  hidden.visible = false;
  const sent: THREE.Texture[] = [];
  const root = new THREE.Group().add(wears(cloth), wears(cloth), new THREE.Group().add(hidden), wears(null));
  sendPictures({ initTexture: (picture) => sent.push(picture) }, root);
  expect(sent).toEqual([cloth, sign]);
});
