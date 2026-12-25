import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { beside, between, createRandom, OLD_TREE, SPRING, WRECK, wreckWidth, type Prop } from '@campfire/shared';

import { AURORA_MIRROR } from './aurora';
import { box, colored, plankColor, shaded, wooden } from './carpentry';
import { Daylight } from './daylight';
import { WOOD } from './decks';
import { FairyLights, type Bulb } from './fairy-lights';
import { land } from './here';
import { fogUniforms, LOST_IN_FOG } from './in-fog';
import { tube } from './loft';
import { seeThrough, type Air } from './scatter';
import { melting, snowy } from './settled';
import { makeOutline, outlined, toon } from './toon';
import { LANTERNS } from './trees';
import { WATER_PARTS } from './water';
import { trunk } from './wood';

const { PI, sin, cos, abs } = Math;

/** What gives way to the player, and its lines a little further around, in metres in front of them. */
const CLEARS = { closest: 1, wider: 0.02 };

/** Something out of many parts, with a line around it, that nobody has in their way. */
function solid(parts: readonly THREE.BufferGeometry[], air: Air, material = snowy(toon({ vertexColors: true }))) {
  const plain = parts.map((part) => (part.index ? part.toNonIndexed() : part));
  const line = seeThrough(makeOutline(), air, CLEARS.closest, CLEARS.wider);
  return outlined(mergeGeometries(plain), seeThrough(material, air, CLEARS.closest), line, true);
}

// ---------------------------------------------------------------- The old tree

const LANTERN = { paper: '#ffcf7a', wood: '#6b4630', string: '#4a3a30', half: 0.17, high: 0.4 };

/** The bench around its trunk, and the lanterns in its branches. */
export function makeOldTree(air: Air) {
  const random = createRandom(41);
  const { from, to, height } = OLD_TREE.bench;
  const sides = 12;
  const wood: THREE.BufferGeometry[] = [];
  for (let i = 0; i < sides; i++) {
    const turn = (i / sides) * PI * 2;
    // Two planks that get longer towards the outside
    for (const [near, far] of [
      [from - 0.04, (from + to) / 2 - 0.015],
      [(from + to) / 2 + 0.015, to],
    ] as const) {
      const plank = new THREE.BoxGeometry(1, 0.06, far - near).translate(0, height - 0.03, (near + far) / 2);
      const position = plank.getAttribute('position');
      const edge = (away: number) => away * Math.tan(PI / sides) - 0.012;
      for (let k = 0; k < position.count; k++)
        position.setX(k, Math.sign(position.getX(k)) * edge(position.getZ(k) > (near + far) / 2 ? far : near));
      wood.push(wooden(plank.rotateY(turn), plankColor(random)));
    }
    wood.push(box([0.09, height + 0.2, 0.09], [0, height / 2 - 0.13, to - 0.16], WOOD.dark, turn + PI / sides));
  }
  const bench = solid(wood, air);
  const frames: THREE.BufferGeometry[] = [];
  const paper: THREE.BufferGeometry[] = [];
  const { half, high } = LANTERN;
  const strings: THREE.BufferGeometry[] = [];
  for (const [x, y, z, long] of LANTERNS) {
    const string = new THREE.CylinderGeometry(0.012, 0.012, long, 5).translate(x, y + long / 2, z);
    strings.push(wooden(string, LANTERN.string));
    paper.push(
      wooden(new THREE.CylinderGeometry(half * 0.82, half * 0.7, high - 0.06, 8), LANTERN.paper).translate(
        x,
        y - high / 2,
        z,
      ),
    );
    for (const [up, wide] of [
      [0, half],
      [-high, half * 0.85],
    ] as const)
      frames.push(wooden(new THREE.CylinderGeometry(wide, wide * 1.06, 0.05, 8), LANTERN.wood).translate(x, y + up, z));
    frames.push(wooden(new THREE.ConeGeometry(half * 1.15, 0.12, 8), LANTERN.wood).translate(x, y + 0.08, z));
  }
  const lanterns = solid(frames, air);
  // They glow, so dark spots and lines across the trunk would only look wrong
  lanterns.castShadow = false;
  const group = new THREE.Group();
  group.add(
    bench,
    lanterns,
    new THREE.Mesh(mergeGeometries(strings), seeThrough(toon({ vertexColors: true }), air, CLEARS.closest)),
    new THREE.Mesh(mergeGeometries(paper), new THREE.MeshBasicMaterial({ vertexColors: true })),
  );
  return group;
}

// ---------------------------------------------------------------- The circle of stones

/** How high one is, how wide, and how far it leans, by which one it is. */
function stoneShape(shape: number) {
  const random = createRandom(shape * 17 + 5);
  return {
    random,
    high: between(random, 1.55, 2.35),
    wide: between(random, 0.36, 0.46),
    thick: between(random, 0.2, 0.26),
    lean: between(random, -0.06, 0.06),
  };
}

/** A tall stone, rough and rounded off, with moss on its foot. */
export function makeStone(air: Air, _index: number, { shape }: Prop) {
  const { random, high, wide, thick, lean } = stoneShape(shape);
  const [a, b] = [random() * PI * 2, random() * PI * 2];
  const deep = 0.3;
  const stone = tube(11, 14, (part, turn) => {
    const angle = turn * PI * 2;
    const up = part * (high + deep) - deep;
    const top = 1 - Math.max(0, (part - 0.72) / 0.28) ** 2.6 * 0.86;
    const rough = 1 + sin(angle * 2 + a + up * 1.3) * 0.05 + sin(angle * 3 + b - up * 2.1) * 0.04;
    const narrow = (1.1 - part * 0.26) * (part === 0 || part === 1 ? 0.02 : top) * rough;
    // More of a slab than a post
    const square = (value: number) => Math.sign(value) * abs(value) ** 0.62;
    return new THREE.Vector3(
      square(sin(angle)) * wide * narrow + up * lean,
      up + sin(a + angle) * 0.03 * part,
      square(cos(angle)) * thick * narrow,
    );
  });
  const grey = new THREE.Color('#8f95a1').multiplyScalar(between(random, 0.93, 1.06));
  const moss = new THREE.Color('#7f9a63');
  const body = colored(stone, ({ x, y, z }) =>
    grey.clone().lerp(moss, THREE.MathUtils.smoothstep(0.42 - y + sin(x * 7 + z * 5 + a) * 0.16, 0, 0.3) * 0.7),
  );
  return solid([body], air);
}

// ---------------------------------------------------------------- The wreck

const HULL = {
  boards: ['#8a6040', '#7c5538', '#916746', '#83593a'],
  rim: '#5d3d28',
  inside: '#5a3b28',
  sail: '#efe4cc',
};

/** A small ship that lies on the sand, leaning over, with a broken mast and a hole in its side. */
export function makeWreck(air: Air, index: number) {
  const random = createRandom(index + 61);
  const { half, deck, tilt } = WRECK;
  /** How high its sides are above its deck, more at both ends. */
  const side = (along: number) => 0.2 + along ** 2 * 0.3;
  const deep = 1;
  const corners = 24;
  const spot = (along: number, turn: number) => {
    // From one side below it to the other one
    const angle = (turn - 0.5) * PI;
    const wide = wreckWidth(along) * abs(sin(angle)) ** 0.55 * Math.sign(sin(angle));
    const high = deck + side(along);
    return new THREE.Vector3(wide, high - (high + deep) * cos(angle) ** 0.9, along * half);
  };
  const boards = HULL.boards.map((color) => new THREE.Color(color));
  const shape = tube(28, corners, (part, turn) => spot((part * 2 - 1) * 0.999, turn));
  // Each board goes along all of it, and a new one begins here and there
  const flat = shape.toNonIndexed();
  shape.dispose();
  const hull = colored(flat, (_at, i) => {
    const quad = Math.floor(i / 6);
    const board = quad % corners;
    const piece = Math.floor((Math.floor(quad / corners) + board * 5) / 13);
    return boards[(board + piece * 2) % boards.length] as THREE.Color;
  });
  hull.computeVertexNormals();
  const parts: THREE.BufferGeometry[] = [];
  // The inside of its sides, and their edge
  const wall = tube(28, 1, (part, turn) => {
    const along = (part * 2 - 1) * 0.99;
    return new THREE.Vector3(wreckWidth(along) - 0.05, turn ? deck - 0.05 : deck + side(along), along * half);
  });
  const other = wall.clone().scale(-1, 1, 1);
  parts.push(wooden(wall, HULL.inside), wooden(other, HULL.inside));
  for (const way of [-1, 1]) {
    const edge = tube(28, 6, (part, turn) => {
      const along = (part * 2 - 1) * 0.995;
      const angle = turn * PI * 2 * way;
      return new THREE.Vector3(
        way * (wreckWidth(along) - 0.02) + sin(angle) * 0.055,
        deck + side(along) + cos(angle) * 0.045,
        along * half,
      );
    });
    parts.push(wooden(edge, HULL.rim));
  }
  // Its stern is flat
  const stern = tube(1, corners, (part, turn) => {
    const edge = spot(-0.999, turn);
    return edge.lerp(new THREE.Vector3(0, deck, edge.z), 1 - part);
  });
  parts.push(wooden(stern, '#7c5538'));
  // Planks across its deck, and a few that are gone
  const count = 21;
  const gone = new Set([5, 13, 14]);
  for (let i = 0; i < count; i++) {
    const along = ((i + 0.5) / count) * 2 - 1;
    const wide = Math.min(wreckWidth(along - 1 / count), wreckWidth(along + 1 / count)) * 2 - 0.08;
    if (wide < 0.2) continue;
    const size = (half * 2) / count - 0.025;
    const left = gone.has(i) ? wide * between(random, 0.3, 0.45) : wide;
    parts.push(box([left, 0.05, size], [(left - wide) / 2, deck - 0.025, along * half], shaded(random, '#a9774c')));
  }
  // What's below it, for nobody to look through to the sand
  const below = tube(20, 1, (part, turn) => {
    const along = (part * 2 - 1) * 0.98;
    return new THREE.Vector3((turn * 2 - 1) * (wreckWidth(along) - 0.05), deck - 0.16, along * half);
  });
  parts.push(wooden(below, '#38261c'));
  // Its mast broke off, and lies over its side
  const mast = trunk({ length: 1.5, radius: 0.1, seed: 5, taper: 0.1, sides: 9 }).rotateZ(PI / 2);
  parts.push(mast.translate(0, deck + 0.7, 0.55));
  const fallen = trunk({ length: 3.4, radius: 0.085, seed: 8, taper: 0.35, sides: 9 });
  parts.push(
    fallen
      .rotateZ(-0.42)
      .rotateY(0.35)
      .translate(-1.35, deck + 0.42, 0.95),
  );
  const yard = trunk({ length: 1.9, radius: 0.05, seed: 9, taper: 0.1, sides: 7 });
  parts.push(
    yard
      .rotateY(1.45)
      .rotateX(0.3)
      .translate(-1.5, deck + 0.52, 0.95),
  );
  parts.push(box([0.09, 0.5, 0.32], [0, deck + 0.35, -half + 0.05], HULL.rim));
  const tilted = (geometry: THREE.BufferGeometry) => geometry.rotateZ(tilt);

  // What's left of the sail hangs from the yard, torn at its lower edge
  const sail = new THREE.PlaneGeometry(1.7, 1.15, 14, 6).translate(0, -0.55, 0);
  const position = sail.getAttribute('position');
  for (let i = 0; i < position.count; i++) {
    const [x, y] = [position.getX(i), position.getY(i)];
    const torn = y < -1 ? Math.abs(sin(x * 9 + 1)) * 0.34 + Math.abs(sin(x * 4)) * 0.2 : 0;
    position.setXYZ(i, x * (1 + y * 0.12), y + torn, sin(x * 4.2 + y) * 0.09 * -y);
  }
  sail.computeVertexNormals();
  sail.rotateY(1.45 + PI / 2).translate(-1.5, deck + 0.5, 0.95);

  // A barrel and a crate that fell off it
  const barrel = new THREE.LatheGeometry(
    [
      [0, 0],
      [0.2, 0],
      [0.27, 0.3],
      [0.2, 0.6],
      [0, 0.6],
    ].map(([x = 0, y = 0]) => new THREE.Vector2(x, y)),
    12,
  );
  const loose = [
    wooden(barrel, '#a06d43')
      .rotateX(PI / 2)
      .rotateY(0.7)
      .translate(1.75, 0.2, -0.9),
    ...[0.12, 0.45].map((along) =>
      wooden(new THREE.TorusGeometry(0.245, 0.02, 6, 16), '#5c5560')
        .translate(0, 0, along)
        .rotateY(0.7)
        .translate(1.75, 0.2, -0.9),
    ),
    box([0.5, 0.46, 0.5], [0, 0.16, 0], '#b28254', 0.4).translate(1.55, 0, 0.7),
    ...[-1, 1].map((way) => box([0.54, 0.07, 0.54], [0, 0.16 + way * 0.2, 0], '#8f6440', 0.4).translate(1.55, 0, 0.7)),
  ];
  const group = new THREE.Group();
  const both = toon({ vertexColors: true, side: THREE.DoubleSide });
  group.add(
    solid([tilted(hull), ...parts.map(tilted)], air, snowy(both)),
    solid(loose, air),
    outlined(tilted(sail), toon({ color: HULL.sail, side: THREE.DoubleSide })),
  );
  return group;
}

// ---------------------------------------------------------------- The lighthouse

const TOWER = { low: 1.28, high: 0.86, top: 6.2, lamp: 7.05, white: '#fbf4e6', red: '#d8574a', stone: '#9a9da6' };

/** A tower with stripes, which shows everyone out at sea where the island is. */
export function makeLighthouse(air: Air) {
  const { low, high, top, white, red, stone } = TOWER;
  const ring = (radius: number, height: number, up: number, color: string, wider = radius, sides = 28) =>
    wooden(new THREE.CylinderGeometry(radius, wider, height, sides).translate(0, up + height / 2, 0), color);
  const at = (up: number) => low + ((high - low) * up) / top;
  const bands = 5;
  const parts = Array.from({ length: bands }, (_, i) => {
    const [from, to] = [(i / bands) * top, ((i + 1) / bands) * top];
    return ring(at(to), to - from, from, i % 2 ? red : white, at(from));
  });
  parts.push(
    ring(low + 0.22, 0.75, -0.5, stone, low + 0.3, 20),
    // The balcony around its lamp, on what holds it up
    ring(high + 0.42, 0.12, top + 0.1, '#6a5560', high + 0.36),
    ring(high + 0.36, 0.2, top - 0.1, white, high),
    ring(0.6, 0.16, top + 0.22, '#6a5560'),
    ring(0.66, 0.1, top + 1.38, '#6a5560'),
    wooden(new THREE.ConeGeometry(0.86, 0.62, 28).translate(0, top + 1.78, 0), red),
    wooden(new THREE.SphereGeometry(0.1, 14, 10).translate(0, top + 2.14, 0), '#ffd45c'),
  );
  const posts = 14;
  for (let i = 0; i < posts; i++) {
    const turn = (i / posts) * PI * 2;
    parts.push(box([0.035, 0.46, 0.035], [0, top + 0.43, high + 0.36], '#6a5560', turn));
  }
  parts.push(
    wooden(new THREE.TorusGeometry(high + 0.36, 0.03, 6, 40).rotateX(PI / 2).translate(0, top + 0.67, 0), '#6a5560'),
  );
  for (let i = 0; i < 6; i++) parts.push(box([0.06, 1.05, 0.06], [0, top + 0.87, 0.58], '#6a5560', (i / 6) * PI * 2));
  // A door with a round top, a step in front of it, and windows
  const front = at(0.7);
  parts.push(
    box([0.78, 1.05, 0.16], [0, 0.72, front - 0.02], '#8d5f3e'),
    wooden(
      new THREE.CylinderGeometry(0.39, 0.39, 0.16, 20, 1, false, -PI / 2, PI)
        .rotateX(PI / 2)
        .rotateZ(PI)
        .translate(0, 1.24, front - 0.02),
      '#8d5f3e',
    ),
    box([0.6, 0.98, 0.18], [0, 0.72, front], '#4f8a8c'),
    wooden(
      new THREE.CylinderGeometry(0.3, 0.3, 0.18, 20, 1, false, -PI / 2, PI)
        .rotateX(PI / 2)
        .rotateZ(PI)
        .translate(0, 1.2, front),
      '#4f8a8c',
    ),
    wooden(new THREE.SphereGeometry(0.035, 10, 8).translate(0.2, 0.75, front + 0.11), '#ffd45c'),
    box([0.95, 0.5, 0.5], [0, 0, low + 0.36], stone),
  );
  for (const [up, turn] of [
    [2.9, 0],
    [4.3, 2.1],
    [2.6, PI],
    [4.9, 4.4],
  ] as const) {
    parts.push(box([0.42, 0.52, 0.12], [0, up, at(up) - 0.02], '#8d5f3e', turn));
    parts.push(box([0.3, 0.4, 0.14], [0, up, at(up)], '#ffe2a0', turn));
  }
  const group = new THREE.Group();
  const glass = new THREE.Mesh(
    new THREE.CylinderGeometry(0.55, 0.55, 1.08, 20, 1, true).translate(0, top + 0.86, 0),
    new THREE.MeshBasicMaterial({ color: '#fff0c4', transparent: true, opacity: 0.45, depthWrite: false }),
  );
  group.add(solid(parts, air), glass);
  return group;
}

/** Two beams that go around at night: how long and wide they are in metres, how bright, and how long one turn takes. */
const BEAM = { long: 34, near: 0.3, far: 3.4, bright: 0.05, turns: 14 };

function makeBeams(uniforms: Record<string, THREE.IUniform>) {
  const beam = new THREE.CylinderGeometry(BEAM.far, BEAM.near, BEAM.long, 28, 1, true)
    .rotateX(PI / 2)
    .translate(0, 0, BEAM.long / 2);
  const shape = mergeGeometries([beam, beam.clone().rotateY(PI)]);
  return new THREE.Mesh(
    shape,
    new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      side: THREE.DoubleSide,
      blending: THREE.AdditiveBlending,
      fog: true,
      uniforms,
      vertexShader: `
        varying float along;
        varying vec3 facing;
        varying vec3 view;
        #include <fog_pars_vertex>
        void main() {
          along = abs(position.z) / ${BEAM.long.toFixed(1)};
          facing = normalize(normalMatrix * normal);
          vec4 mvPosition = modelViewMatrix * vec4(position, 1.0);
          view = -mvPosition.xyz;
          gl_Position = projectionMatrix * mvPosition;
          #include <fog_vertex>
        }`,
      fragmentShader: `
        uniform float dark;
        varying float along;
        varying vec3 facing;
        varying vec3 view;
        #include <fog_pars_fragment>
        void main() {
          // Softer towards its sides and its end
          float soft = pow(abs(dot(normalize(facing), normalize(view))), 1.6);
          float shows = soft * pow(1.0 - along, 1.7) * dark * ${BEAM.bright.toFixed(2)};
          gl_FragColor = vec4(vec3(1.0, 0.9, 0.62) * shows, 1.0);
          #include <colorspace_fragment>
          ${LOST_IN_FOG}
        }`,
    }),
  );
}

// ---------------------------------------------------------------- The hot spring

/** How far around its middle the water is drawn, which the ground hides the rest of, and how much snow melts around it, in metres. */
const WATER = { reach: SPRING.radius + 0.45, melts: SPRING.radius + 2 };
/** The steam above it: how much, how far up it goes in metres, and how long that takes in seconds. */
const STEAM = { puffs: 26, high: 2.4, lasts: 6.5 };

function makeWater(springs: typeof land.springs, uniforms: Record<string, THREE.IUniform>) {
  const [around, out] = [96, 28];
  const shapes = springs.map(({ x, z, water }) => {
    const disc = new THREE.RingGeometry(0.001, WATER.reach, around, out).rotateX(-PI / 2).translate(x, water, z);
    const position = disc.getAttribute('position');
    const depths = Array.from(
      { length: position.count },
      (_, i) => water - land.terrainHeight(position.getX(i), position.getZ(i)),
    );
    return disc.setAttribute('depth', new THREE.Float32BufferAttribute(depths, 1));
  });
  const mesh = new THREE.Mesh(
    mergeGeometries(shapes),
    new THREE.ShaderMaterial({
      transparent: true,
      fog: true,
      uniforms: {
        ...uniforms,
        daylight: Daylight.tint,
        overcast: Daylight.overcast,
        shallow: { value: new THREE.Color(WATER_PARTS.colors.shallow) },
        deep: { value: new THREE.Color(WATER_PARTS.colors.deep) },
        foam: { value: new THREE.Color(WATER_PARTS.colors.foam) },
        ...AURORA_MIRROR.uniforms,
      },
      vertexShader: `
        attribute float depth;
        varying float under;
        varying vec3 place;
        varying float away;
        #include <fog_pars_vertex>
        void main() {
          under = depth;
          place = position;
          vec4 mvPosition = modelViewMatrix * vec4(position, 1.0);
          away = -mvPosition.z;
          gl_Position = projectionMatrix * mvPosition;
          #include <fog_vertex>
        }`,
      // The sea, only smaller and calmer
      fragmentShader: `
        uniform float time;
        uniform vec3 daylight;
        uniform float overcast;
        uniform vec3 shallow;
        uniform vec3 deep;
        uniform vec3 foam;
        varying float under;
        varying vec3 place;
        varying float away;
        #include <common>
        #include <fog_pars_fragment>
        ${WATER_PARTS.pars}
        void main() {
          vec2 spot = place.xz;
          float ripple = noise(spot * 1.6 + time * 0.25) + noise(spot * 2.6 - time * 0.2);
          vec3 color = mix(shallow, deep, smoothstep(0.02, 0.5, under + (ripple - 1.0) * 0.07));
          float glint = noise(vec2(spot.x * 1.1 + time * 0.16, spot.y * 5.0 - time * 0.2));
          color = mix(color, foam, smoothstep(0.8, 0.85, glint) * 0.4 * smoothstep(1.5, 5.0, away) * (1.0 - smoothstep(25.0, 70.0, away)));
          float ends = under + (ripple - 1.0) * 0.022;
          float soft = fwidth(ends);
          float edge = 1.0 - smoothstep(0.032 - soft, 0.032 + soft, ends);
          color = mix(underClouds(color, overcast), foam, edge) * daylight;
          color += auroraIn(place, time) * (1.0 - edge);
          gl_FragColor = vec4(color, max(edge, smoothstep(0.0, 0.3, under) * 0.25 + 0.6) * smoothstep(-0.01, 0.01, under));
          #include <colorspace_fragment>
          #include <fog_fragment>
        }`,
    }),
  );
  mesh.renderOrder = -0.5;
  return mesh;
}

function makeSteam(springs: typeof land.springs, uniforms: Record<string, THREE.IUniform>) {
  const random = createRandom(3);
  const places: number[] = [];
  const beats: number[] = [];
  for (const { x, z, water } of springs) {
    for (let i = 0; i < STEAM.puffs; i++) {
      const { x: atX, z: atZ } = beside({ x, z }, random() * PI * 2, Math.sqrt(random()) * SPRING.radius * 0.9);
      places.push(atX, water, atZ);
      beats.push((i + random()) / STEAM.puffs);
    }
  }
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(places, 3));
  geometry.setAttribute('beat', new THREE.Float32BufferAttribute(beats, 1));
  const steam = new THREE.Points(
    geometry,
    new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      fog: true,
      uniforms: { ...uniforms, daylight: Daylight.tint },
      vertexShader: `
        attribute float beat;
        uniform float time;
        uniform float pixels;
        varying float shows;
        #include <fog_pars_vertex>
        void main() {
          float age = fract(time / ${STEAM.lasts.toFixed(1)} + beat);
          vec3 at = position;
          at.y += 0.1 + age * ${STEAM.high.toFixed(1)};
          at.x += sin(time * 0.5 + beat * 40.0) * 0.25 * age + age * age * 0.7;
          at.z += cos(time * 0.4 + beat * 30.0) * 0.25 * age + age * age * 0.4;
          shows = smoothstep(0.0, 0.18, age) * pow(1.0 - age, 1.4);
          vec4 mvPosition = modelViewMatrix * vec4(at, 1.0);
          // Not right in front of someone's eyes
          shows *= smoothstep(0.8, 2.4, -mvPosition.z);
          gl_Position = projectionMatrix * mvPosition;
          gl_PointSize = pixels * (0.7 + age * 1.5) * projectionMatrix[1][1] / max(0.5, -mvPosition.z);
          #include <fog_vertex>
        }`,
      fragmentShader: `
        uniform vec3 daylight;
        varying float shows;
        #include <fog_pars_fragment>
        void main() {
          float away = min(1.0, length(gl_PointCoord - 0.5) * 2.0);
          gl_FragColor = vec4(mix(daylight, vec3(1.0), 0.25), shows * pow(1.0 - away * away, 2.0) * 0.36);
          #include <colorspace_fragment>
          #include <fog_fragment>
        }`,
    }),
  );
  steam.renderOrder = 2;
  return steam;
}

// ---------------------------------------------------------------- What moves and shines

/** Everything at the island's special places that shines or moves by itself. */
export class Spots {
  readonly root = new THREE.Group();
  private uniforms = { ...fogUniforms(), time: { value: 0 }, dark: { value: 0 }, pixels: { value: 1 } };
  private lights: FairyLights | null;
  private beams: THREE.Object3D[] = [];

  constructor() {
    const { uniforms } = this;
    const bulbs: Bulb[] = [];
    for (const prop of land.props) {
      const on = (x: number, y: number, z: number) => {
        const spot = beside(prop, prop.rotation, z, x);
        return new THREE.Vector3(spot.x, prop.y + y, spot.z);
      };
      if (prop.kind === 'oldTree') {
        for (const [x, y, z] of LANTERNS)
          bulbs.push({ at: on(x, y - LANTERN.high / 2, z), color: '#ffd68a', size: 0.09, glow: 1.7 });
      } else if (prop.kind === 'lighthouse') {
        bulbs.push({ at: on(0, TOWER.lamp, 0), color: '#ffe6a3', size: 0.24, glow: 5 });
        const beams = makeBeams(uniforms);
        beams.position.copy(on(0, TOWER.lamp, 0));
        // After the sea and the islands far away, which would be painted over them otherwise
        beams.renderOrder = 2;
        this.beams.push(beams);
      }
    }
    this.lights = bulbs.length ? new FairyLights(createRandom(12), bulbs) : null;
    if (this.lights) this.root.add(this.lights.root);
    for (const beams of this.beams) this.root.add(beams);
    if (land.springs.length) this.root.add(makeWater(land.springs, uniforms), makeSteam(land.springs, uniforms));
    for (const spring of land.springs) melting(spring, WATER.melts);
  }

  /** `dark` goes from 0 by day to 1 at night, and `height` is how many pixels high the picture is. */
  update(seconds: number, dark: number, height: number) {
    const { uniforms } = this;
    uniforms.time.value += seconds;
    uniforms.dark.value = dark;
    uniforms.pixels.value = height / 2;
    this.lights?.update(seconds, dark, height);
    for (const beams of this.beams) {
      beams.visible = dark > 0;
      beams.rotation.y = (uniforms.time.value / BEAM.turns) * PI * 2;
    }
  }

  dispose() {
    this.lights?.dispose();
  }
}
