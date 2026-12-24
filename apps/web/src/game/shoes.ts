import * as THREE from 'three';

import { ball, cut, join, sculpt, stick, type Field, type Vector } from './sculpt';
import { painted } from './toon';

/** One of some styles. */
export const pick = <T>(styles: readonly [T, ...T[]], style: number) => styles[style % styles.length] ?? styles[0];

const WHITE = '#fffaf0';
const METAL = '#d9d5cc';
const DARK = '#3a2c33';

/** What hangs off a shoe, for one that's one long. */
export interface Loose {
  at: Vector;
  length: number;
  thickness: number;
  color: string;
}

export interface Shoe {
  parts: THREE.BufferGeometry[];
  loose: Loose[];
  /** What the loose ends can't go through. */
  solid: Field;
}

/** Shoes are one long, with their toes along x, and this far down. */
const FLOOR = -0.28;
const CELL = 0.0165;

const keep =
  (field: Field, ...only: Field[]): Field =>
  (x, y, z) =>
    Math.max(field(x, y, z), ...only.map((other) => other(x, y, z)));

/** A sole's outline, `more` metres wider, between two heights. */
const slab =
  (more: number, from: number, to: number, round = 0.012): Field =>
  (x, y, z) => {
    const along = Math.min(0.27, Math.max(-0.29, x));
    // Wider at the ball of the foot, and narrow in the middle
    const wide = 0.165 + 0.02 * Math.sin((along + 0.29) * 5.6 - 1.3) + more;
    const across = Math.hypot(x - along, z) - wide + round;
    const up = Math.abs(y - (from + to) / 2) - (to - from) / 2 + round;
    return Math.min(0, Math.max(across, up)) + Math.hypot(Math.max(0, across), Math.max(0, up)) - round;
  };

/** The slanted front of a shoe, where the laces are. */
class Throat {
  private out: THREE.Vector3;
  private from: THREE.Vector3;
  private to = new THREE.Vector3(0.08, -0.1, 0);

  constructor(top: number) {
    this.from = new THREE.Vector3(-0.2, top - 0.08, 0);
    const { x, y } = this.to.clone().sub(this.from).normalize();
    this.out = new THREE.Vector3(-y, x, 0);
  }

  /** Straight out of the shoe. */
  get way() {
    return this.out.clone();
  }

  /** From 0 at the top to 1 at the toes, `up` from the middle of the ankle, which is about 0.12 thick here. */
  at(part: number, up: number) {
    return this.from.clone().lerp(this.to, part).addScaledVector(this.out, up);
  }
}

/** The part above the sole, with a shaft that ends `top` high. */
function makeUpper(top: number, laced: boolean) {
  const throat = new Throat(top);
  const foot = [
    stick([-0.27, -0.1, 0], [0.16, -0.14, 0], 0.155, 0.15),
    ball([0.25, -0.14, 0], [0.2, 0.15, 0.17]),
    stick([-0.27, -0.05, 0], [-0.285, top + 0.1, 0], 0.15, 0.158),
  ];
  if (laced) foot.push(stick(throat.at(0, 0).toArray(), throat.at(1, 0).toArray(), 0.13, 0.12));
  const outside = keep(
    join(0.13, ...foot),
    (_, y) => FLOOR + 0.05 - y,
    // Higher at the front than at the heel
    (x, y) => y - top - (x + 0.28) * 0.2,
  );
  const hollow = stick([-0.285, top - 0.1, 0], [-0.29, top + 0.4, 0], 0.115, 0.135);
  const slit = stick(throat.at(-0.35, 0.12).toArray(), throat.at(0.72, 0.13).toArray(), 0.07, 0.045);
  return { outside, field: cut(0.02, outside, laced ? join(0.03, hollow, slit) : hollow), throat };
}

const cache = new Map<string, THREE.BufferGeometry>();
/** Shapes take a moment to sculpt, so every one of them is only made once. */
function shape(name: string, field: Field, [from, to] = [-0.33, 0.72], cell = CELL) {
  let geometry = cache.get(name);
  if (!geometry) {
    geometry = sculpt(field, [-0.52, from, -0.23], [0.52, to, 0.23], cell);
    cache.set(name, geometry);
  }
  return geometry.clone();
}

/** The spot on a surface that's the first on the way in from outside. `out` points away from it. */
function onSurface(field: Field, [x, y, z]: Vector, out: THREE.Vector3) {
  const spot = new THREE.Vector3(x, y, z).addScaledVector(out, 0.3);
  for (let i = 0; i < 60; i++) {
    const far = field(spot.x, spot.y, spot.z);
    if (far < 0.0005) break;
    spot.addScaledVector(out, -far * 0.8);
  }
  return spot;
}

const tube = (points: THREE.Vector3[], radius: number, color: string) =>
  painted(new THREE.TubeGeometry(new THREE.CatmullRomCurve3(points), 14, radius, 7), color);

/** Eyelets along both sides of the slit, laces across it, and their ends, which nobody tied. */
function lace(field: Field, throat: Throat, pairs: number, color: string) {
  const out = throat.way;
  const parts: THREE.BufferGeometry[] = [];
  const eyelets = Array.from({ length: pairs }, (_, i) => {
    const { x, y } = throat.at(0.02 + (0.62 * i) / (pairs - 1), 0.093);
    return ([-1, 1] as const).map((side) => {
      const way = out
        .clone()
        .add(new THREE.Vector3(0, 0, side * 0.75))
        .normalize();
      const spot = onSurface(field, [x, y, side * 0.092], way);
      const facing = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 0, 1), way);
      const place = (geometry: THREE.BufferGeometry, up: number) => {
        const { x, y, z } = spot.clone().addScaledVector(way, up);
        return geometry.applyQuaternion(facing).translate(x, y, z);
      };
      parts.push(
        painted(place(new THREE.TorusGeometry(0.022, 0.009, 7, 14), 0.002), METAL),
        painted(place(new THREE.SphereGeometry(0.018, 10, 6).scale(1, 1, 0.3), 0.001), DARK),
      );
      return spot.addScaledVector(way, 0.012);
    });
  });
  const across = (a: THREE.Vector3 | undefined, b: THREE.Vector3 | undefined, up: number) => {
    if (!a || !b) return;
    const middle = a.clone().add(b).multiplyScalar(0.5).addScaledVector(out, up);
    parts.push(
      tube(
        [
          a,
          a
            .clone()
            .lerp(middle, 0.5)
            .addScaledVector(out, up * 0.45),
          middle,
          b
            .clone()
            .lerp(middle, 0.5)
            .addScaledVector(out, up * 0.45),
          b,
        ],
        0.0165,
        color,
      ),
    );
  };
  across(eyelets.at(-1)?.[0], eyelets.at(-1)?.[1], 0.045);
  for (let i = 0; i < pairs - 1; i++) {
    across(eyelets[i + 1]?.[0], eyelets[i]?.[1], 0.05);
    across(eyelets[i + 1]?.[1], eyelets[i]?.[0], 0.062);
  }
  const loose = (eyelets[0] ?? []).map((spot, i): Loose => ({
    at: spot.addScaledVector(out, 0.012).toArray(),
    length: i ? 0.62 : 0.5,
    thickness: 0.0165,
    color,
  }));
  return { parts, loose };
}

/** A tongue behind the laces, that hangs out at the top where nobody pushed it back. */
function tongue(name: string, throat: Throat, color: string) {
  const [low, high, tip] = [throat.at(0.85, 0.06), throat.at(-0.12, 0.075), throat.at(-0.42, 0.16)];
  const flat =
    (field: Field, wide: number): Field =>
    (x, y, z) =>
      field(x, y, Math.max(0, Math.abs(z) - wide));
  return painted(
    shape(
      name,
      join(
        0.05,
        flat(stick(low.toArray(), high.toArray(), 0.022, 0.024), 0.05),
        keep(
          flat(stick(high.toArray(), tip.toArray(), 0.024, 0.02), 0.066),
          // With round corners
          stick(low.toArray(), throat.at(-0.06, 0.12).toArray(), 0.1, 0.088),
        ),
      ),
    ),
    color,
  );
}

const inside = (top: number) =>
  painted(new THREE.CylinderGeometry(0.118, 0.11, 0.02, 20).translate(-0.285, top - 0.07, 0), DARK);

/** Canvas, high, with a rubber nose. */
function sneaker(style: number): Shoe {
  const [cloth, lining] = pick(
    [
      ['#3f78c4', '#2f5c9c'],
      ['#d8483e', '#aa3530'],
      ['#56525f', '#3f3b47'],
      ['#4fae93', '#3a8a73'],
      ['#a779c9', '#825aa3'],
      ['#f0b13c', '#c98c25'],
    ],
    style,
  );
  const top = 0.33;
  const { outside, field, throat } = makeUpper(top, true);
  const laces = lace(outside, throat, 4, WHITE);
  return {
    parts: [
      painted(shape('sneaker', field), cloth),
      painted(
        shape(
          'sneaker nose',
          keep(
            (x, y, z) => outside(x, y, z) - 0.012,
            (x, y) => 0.2 - x + (y + 0.1) * 0.35,
          ),
        ),
        WHITE,
      ),
      painted(shape('sneaker sole', slab(0.018, FLOOR, FLOOR + 0.1), [-0.33, -0.14]), WHITE),
      painted(
        shape('sneaker stripe', slab(0.025, FLOOR + 0.055, FLOOR + 0.081, 0.006), [FLOOR + 0.03, FLOOR + 0.11], 0.011),
        cloth,
      ),
      tongue('sneaker tongue', throat, lining),
      inside(top),
      ...laces.parts,
    ],
    loose: laces.loose,
    solid: outside,
  };
}

/** Worn leather, with a heel. */
function oldBoot(style: number): Shoe {
  const [leather, cap, laceColor] = pick(
    [
      ['#8f5f40', '#a97752', '#e7cfa4'],
      ['#55525f', '#6f6c7a', '#d8564c'],
      ['#8a4340', '#a65d57', '#f0dcc0'],
      ['#73764a', '#8f9264', '#e7cfa4'],
    ],
    style,
  );
  const top = 0.45;
  const { outside, field, throat } = makeUpper(top, true);
  const laces = lace(outside, throat, 5, laceColor);
  return {
    parts: [
      painted(shape('boot', field), leather),
      painted(
        shape(
          'boot nose',
          keep(
            (x, y, z) => outside(x, y, z) - 0.01,
            (x) => 0.23 - x,
          ),
        ),
        cap,
      ),
      painted(shape('boot sole', slab(0.018, FLOOR + 0.035, FLOOR + 0.085), [-0.33, -0.14]), '#4f3a34'),
      painted(
        shape(
          'boot heel',
          keep(slab(0.012, FLOOR - 0.025, FLOOR + 0.05), (x) => x + 0.14),
        ),
        '#4f3a34',
      ),
      tongue('boot tongue', throat, cap),
      inside(top),
      ...laces.parts,
    ],
    loose: laces.loose,
    solid: outside,
  };
}

/** Rubber: a wide, stiff leg with a rim, loops to pull it on, and a shine. */
function rainBoot(style: number): Shoe {
  const [rubber, dark, light] = pick(
    [
      ['#ffc93d', '#d9902a', '#fff0b0'],
      ['#e8604f', '#b23f3a', '#ffb7a6'],
      ['#4aa8c0', '#2f7c96', '#b5e6ee'],
      ['#7dbb62', '#558f45', '#cdeab4'],
      ['#f29bb2', '#cf6f8d', '#ffdce5'],
    ],
    style,
  );
  const top = 0.46;
  const middle = -0.2;
  const level: Field = (_, y) => y - top;
  const outside = keep(
    join(
      0.09,
      // Hardly any ankle, and a little wider at the top
      stick([middle, -0.12, 0], [middle - 0.01, top + 0.15, 0], 0.176, 0.212),
      stick([middle, -0.13, 0], [0.2, -0.13, 0], 0.17, 0.172),
      ball([0.24, -0.13, 0], [0.2, 0.16, 0.185]),
    ),
    (_, y) => FLOOR + 0.05 - y,
  );
  const hollow = stick([middle, top - 0.12, 0], [middle - 0.01, top + 0.15, 0], 0.158, 0.18);
  const rim = keep(
    (x, y, z) => outside(x, y, z) - 0.018,
    (_, y) => Math.abs(y - top + 0.015) - 0.03,
  );
  const shine = (name: string, spot: Field) =>
    painted(
      shape(
        name,
        keep((x, y, z) => outside(x, y, z) - 0.006, spot),
        undefined,
        0.012,
      ),
      light,
    );
  const both = [-1, 1] as const;
  return {
    parts: [
      painted(shape('rain boot', cut(0.012, keep(outside, level), hollow)), rubber),
      painted(shape('rain boot rim', cut(0.012, rim, hollow), [top - 0.1, top + 0.06], 0.012), dark),
      painted(shape('rain boot sole', slab(0.022, FLOOR + 0.03, FLOOR + 0.085), [-0.33, -0.14]), dark),
      painted(
        shape(
          'rain boot heel',
          keep(slab(0.016, FLOOR - 0.03, FLOOR + 0.05), (x) => x + 0.12),
          [-0.35, -0.18],
        ),
        dark,
      ),
      painted(
        shape(
          'rain boot front',
          keep(slab(0.016, FLOOR - 0.03, FLOOR + 0.05), (x) => 0.02 - x),
          [-0.35, -0.18],
        ),
        dark,
      ),
      ...both.map((side) =>
        painted(new THREE.TorusGeometry(0.05, 0.015, 8, 16, Math.PI).translate(middle, top + 0.01, side * 0.19), dark),
      ),
      ...both.flatMap((side) => [
        shine(`rain boot shine ${side}`, stick([-0.1, 0.14, side * 0.165], [-0.1, 0.3, side * 0.172], 0.034, 0.034)),
        shine(`rain boot toe shine ${side}`, stick([0.26, 0.0, side * 0.1], [0.33, -0.03, side * 0.11], 0.034, 0.03)),
      ]),
      painted(new THREE.CylinderGeometry(0.165, 0.16, 0.02, 24).translate(middle, top - 0.1, 0), DARK),
    ],
    loose: [],
    solid: outside,
  };
}

/** The names in `nameOf` are in the same order. */
export const makeShoe = (style: number) => pick([oldBoot, rainBoot, sneaker], style)(Math.floor(style / 3));

/** Sculpts all of them ahead of time, one by one, as a catch shouldn't make the game stop for a moment. */
export function prepareShoes() {
  for (const kind of [0, 1, 2]) {
    setTimeout(() => {
      for (const part of makeShoe(kind).parts) part.dispose();
    }, kind * 200);
  }
}
