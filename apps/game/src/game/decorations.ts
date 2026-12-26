import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { createRandom, SPOTS, TENT, type Prop, type Season } from '@campfire/shared';

import { FairyLights, type Bulb } from './fairy-lights';
import { FESTIVITIES } from './festive';
import { at, placed, type Festivity, type Moment, type Moving } from './festive/parts';
import { keepStill, SUN_ONLY } from './fire-light';
import { extras, land } from './here';
import { disposeTree } from './toon';

/** How far apart the lights on a string are, in metres. */
const APART = 0.42;
/** How far a string hangs down in its middle, as a share of its length, */
const SAG = 0.085;
/** but never further than this, in metres, or the long ones would hang in everyone's face. */
const MOST_SAG = 0.45;

type Strings = NonNullable<Festivity['strings']>;

/** The lines the lights hang on, from each of the tents and whatever else holds them to the next one. */
function linesOf({ from }: Strings, props: readonly Prop[]) {
  // Only those of the camp in the middle, which come first
  const tents = land.props
    .filter(({ kind }) => kind === 'tent')
    .slice(0, SPOTS.tents.length)
    .map((tent) => placed(tent, at(0, TENT.height + 0.05, TENT.depth)));
  const tied = props.flatMap((prop) => {
    const spot = from[prop.kind];
    return spot && !prop.shape ? [placed(prop, spot.clone())] : [];
  });
  // Around the fire, as they stand wherever there's room between the ways
  const around = [...tents, ...tied].toSorted((a, b) => Math.atan2(a.x, a.z) - Math.atan2(b.x, b.z));
  const hung = [...around, ...around.slice(0, 1)];
  return hung.slice(1).map((to, i) => {
    const start = hung[i] ?? to;
    const sag = Math.min(start.distanceTo(to) * SAG, MOST_SAG);
    return new THREE.CatmullRomCurve3(
      Array.from({ length: 13 }, (_, k) => {
        const along = k / 12;
        const spot = start.clone().lerp(to, along);
        return spot.setY(spot.y - (1 - (along * 2 - 1) ** 2) * sag);
      }),
    );
  });
}

/** The bulbs on those lines, one color after the other. */
const bulbsOn = (lines: readonly THREE.CatmullRomCurve3[], { colors }: Strings) =>
  lines.flatMap((line) => {
    const count = Math.round(line.getLength() / APART);
    return Array.from({ length: count - 1 }, (_, i): Bulb => {
      const spot = line.getPointAt((i + 1) / count);
      return { at: spot.setY(spot.y - 0.06), color: colors[i % colors.length] ?? colors[0], size: 0.05 };
    });
  });

/** Everything that is only there in one season. */
interface Party {
  root: THREE.Group;
  lights: FairyLights | null;
  moving: Moving[];
}

/** What only stands at the camp for part of the year. */
export class Decorations {
  readonly root = new THREE.Group();
  /** Those that have been there already, as most of them never are. */
  private parties = new Map<Season, Party>();

  private prepare(season: Season, { make, strings, bulbs, moving }: Festivity): Party {
    const root = new THREE.Group();
    const props = extras.in(season);
    for (const prop of props) {
      const object = make[prop.kind]?.(prop);
      if (!object) continue;
      object.position.set(prop.x, prop.y, prop.z);
      object.rotation.y = prop.rotation;
      object.scale.setScalar(prop.scale);
      object.traverse((one) => one.layers.set(SUN_ONLY));
      keepStill(object);
      root.add(object);
    }
    const lines = strings ? linesOf(strings, props) : [];
    const all = [...(bulbs?.(props) ?? []), ...(strings ? bulbsOn(lines, strings) : [])];
    const lights = all.length ? new FairyLights(createRandom(24), all) : null;
    if (lights) root.add(lights.root);
    if (lines.length) {
      const wires = mergeGeometries(lines.map((line) => new THREE.TubeGeometry(line, 40, 0.012, 5)));
      root.add(new THREE.Mesh(wires, new THREE.MeshLambertMaterial({ color: '#3f5a45' })));
    }
    const party = { root, lights, moving: moving?.(props) ?? [] };
    for (const one of party.moving) root.add(one.root);
    this.root.add(root);
    return party;
  }

  update(season: Season, moment: Moment) {
    const festivity = FESTIVITIES[season];
    if (festivity && !this.parties.has(season)) this.parties.set(season, this.prepare(season, festivity));
    for (const [one, { root, lights, moving }] of this.parties) {
      root.visible = one === season;
      if (!root.visible) continue;
      lights?.update(moment.seconds, moment.dark, moment.height);
      for (const part of moving) part.update(moment);
    }
  }

  dispose() {
    disposeTree(this.root);
    for (const { lights, moving } of this.parties.values()) {
      lights?.dispose();
      for (const one of moving) one.dispose();
    }
    this.root.traverse((object) => {
      if (object instanceof THREE.Mesh) for (const material of [object.material].flat()) material.dispose();
    });
  }
}
