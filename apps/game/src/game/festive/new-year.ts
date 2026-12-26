import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { snowless } from '../outside';
import { outlined, thinner, toon } from '../toon';
import { CHRISTMAS } from './christmas';
import { Fireworks } from './fireworks';
import { at, ball, GOLD, part, type Festivity } from './parts';
import { makeSnowman } from './winter';

/** A pointed hat with a pompom, its brim at 0: rings in two colors, each a piece of the same cone. */
function makePartyHat() {
  const [high, wide, rings] = [0.3, 0.13, 6];
  const pieces = Array.from({ length: rings }, (_, i) => {
    const wideAt = (ring: number) => wide * (1 - ring / rings) + 0.004;
    return part(
      new THREE.CylinderGeometry(wideAt(i + 1), wideAt(i), high / rings, 28, 1, true).translate(
        0,
        ((i + 0.5) * high) / rings,
        0,
      ),
      i % 2 ? GOLD : '#7a63c9',
    );
  });
  const hat = mergeGeometries([...pieces, ball(0.045, '#fff6ea', at(0, high + 0.02, 0))]);
  return outlined(hat, snowless(toon({ vertexColors: true })), thinner(0.6), true);
}

function makeParty() {
  const snowman = makeSnowman();
  const hat = makePartyHat();
  hat.position.set(0.055, 1.315, -0.01);
  hat.rotation.set(-0.06, 0, -0.24);
  snowman.add(hat);
  return snowman;
}

/** Everything from Christmas is still there, but in gold, and there are fireworks. */
export const NEW_YEAR: Festivity = {
  ...CHRISTMAS,
  make: { ...CHRISTMAS.make, snowman: makeParty },
  ...(CHRISTMAS.strings && { strings: { ...CHRISTMAS.strings, colors: ['#ffc84a', '#fff0cf', '#ffa94a'] } }),
  *moving() {
    yield new Fireworks();
  },
};
