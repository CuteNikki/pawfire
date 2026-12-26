import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { createRandom, JUMP_HEIGHT, PLAYER_HEIGHT, type Prop, type Season } from '@campfire/shared';

import { CHOSEN } from './chosen';
import { FairyLights, type Bulb } from './fairy-lights';
import { FESTIVITIES } from './festive';
import { placed, type Festivity, type Moment, type Moving } from './festive/parts';
import { keepStill, SUN_ONLY } from './fire-light';
import { GivingWay } from './giving-way';
import { extras, land } from './here';
import { outside } from './outside';
import type { Air } from './scatter';
import { Scenery, type Looking } from './scenery';
import { disposeTree } from './toon';

/** How far apart the lights on a string are, in metres. */
const APART = 0.42;
/** How far a string hangs down in its middle, as a share of its length, */
const SAG = 0.085;
/** but never as low as someone with long ears gets who jumps up at it, in metres above the ground. */
const OUT_OF_REACH = PLAYER_HEIGHT + JUMP_HEIGHT + 0.5;
/** How thick a string is, in metres, and how finely it bends and is round, which nobody can see up there. */
const WIRE = { thickness: 0.012, pieces: 20, sides: 3 };

type Strings = NonNullable<Festivity['strings']>;

/** The lines the lights hang on, from everything that holds them to the next one. Tents are too low for that. */
function linesOf({ from }: Strings, props: readonly Prop[]) {
  const tied = props.flatMap((prop) => {
    const spot = from[prop.kind];
    return spot && !prop.shape ? [placed(prop, spot.clone())] : [];
  });
  // Around the fire, as they stand wherever there's room between the ways
  const around = tied.toSorted((a, b) => Math.atan2(a.x, a.z) - Math.atan2(b.x, b.z));
  const hung = [...around, ...around.slice(0, 1)];
  return hung.slice(1).map((to, i) => {
    const start = hung[i] ?? to;
    const spots = Array.from({ length: 13 }, (_, k) => {
      const along = k / 12;
      return { spot: start.clone().lerp(to, along), share: 1 - (along * 2 - 1) ** 2 };
    });
    const room = spots
      .slice(1, -1)
      .map(({ spot: { x, y, z }, share }) => (y - land.terrainHeight(x, z) - OUT_OF_REACH) / share);
    const sag = Math.max(0, Math.min(start.distanceTo(to) * SAG, ...room));
    return new THREE.CatmullRomCurve3(spots.map(({ spot, share }) => spot.setY(spot.y - share * sag)));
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

const looks = (moving: Moving): moving is Moving & Looking => 'look' in moving;

/** Everything that is only there in one season. */
interface Party {
  root: THREE.Group;
  lights: FairyLights | null;
  moving: Moving[];
  scenery: Scenery;
  givingWay: GivingWay;
}

/** What only stands at the camp for part of the year. */
export class Decorations {
  readonly root = new THREE.Group();
  /** Those that have been there already, as most of them never are. */
  private parties = new Map<Season, Party>();

  constructor(private air: Air) {}

  /** Makes what belongs to a season, unless that has been done already. */
  prepare(season: Season) {
    const festivity = FESTIVITIES[season];
    if (festivity && !this.parties.has(season)) this.parties.set(season, this.make(season, festivity));
  }

  private make(season: Season, { make, strings, bulbs, moving }: Festivity): Party {
    const root = new THREE.Group();
    const props = extras.in(season);
    const scenery = new Scenery();
    for (const prop of props) {
      const made = make[prop.kind]?.(prop, this.air);
      if (!made) continue;
      const object = outside(made, this.air);
      object.position.set(prop.x, prop.y, prop.z);
      object.rotation.y = prop.rotation;
      object.scale.setScalar(prop.scale);
      object.traverse((one) => one.layers.set(SUN_ONLY));
      keepStill(object);
      root.add(object);
      scenery.add(object);
    }
    const lines = strings ? linesOf(strings, props) : [];
    const all = [...(bulbs?.(props) ?? []), ...(strings ? bulbsOn(lines, strings) : [])];
    const lights = all.length ? new FairyLights(createRandom(24), all, this.air) : null;
    if (lights) {
      root.add(lights.root);
      scenery.addMoving(lights.root);
    }
    if (lines.length) {
      const wires = mergeGeometries(
        lines.map((line) => new THREE.TubeGeometry(line, WIRE.pieces, WIRE.thickness, WIRE.sides)),
      );
      root.add(outside(new THREE.Mesh(wires, new THREE.MeshLambertMaterial({ color: '#3f5a45' })), this.air));
    }
    // Only for what stays where it is
    const givingWay = new GivingWay(root);
    const party = { root, lights, moving: moving?.(props) ?? [], scenery, givingWay };
    for (const one of party.moving) {
      root.add(one.is === 'thing' ? outside(one.root, this.air) : one.root);
      if (!looks(one)) scenery.addMoving(one.root);
    }
    this.root.add(root);
    return party;
  }

  /** For the graphics card to get ready for how they look with holes for the player, and without. */
  setAll(kind: 'clear' | 'whole') {
    for (const { givingWay } of this.parties.values()) givingWay.setAll(kind);
  }

  update(season: Season, moment: Moment, camera: THREE.Vector3, eyes: THREE.Vector3) {
    this.prepare(season);
    for (const [one, { root, lights, moving, scenery, givingWay }] of this.parties) {
      root.visible = one === season;
      if (!root.visible) continue;
      scenery.look(camera);
      givingWay.look(camera, eyes);
      lights?.update(moment.seconds, moment.dark, moment.height);
      for (const part of moving) {
        part.root.visible = part.is !== 'animals' || CHOSEN.animals;
        if (!part.root.visible) continue;
        part.update(moment);
        if (looks(part)) part.look(camera);
      }
    }
  }

  dispose() {
    for (const { scenery, givingWay } of this.parties.values()) {
      scenery.dispose();
      givingWay.dispose();
    }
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
