import {
  beside,
  FLOWERS,
  isSeasonal,
  shelterKind,
  SHELTERS,
  smoothstep,
  SPRING,
  type Deck,
  type Land,
  type LandKind,
  type Point,
  type Prop,
  type ShelterKind,
} from '@campfire/shared';

type Color = readonly [red: number, green: number, blue: number];

const SEA = { shallow: [140, 219, 205], deep: [74, 157, 187], far: [58, 137, 171] } as const satisfies Record<
  string,
  Color
>;
const LAND = {
  sand: [240, 219, 168],
  meadow: [158, 199, 98],
  woods: [104, 164, 86],
  way: [208, 163, 112],
  flowers: [226, 164, 190],
} as const;
const PINE = { dark: '#2f6b4a', light: '#4d9160' };
const OAK = { dark: '#4b8a45', light: '#86bf5f' };
const BIRCH = { dark: '#8fb04c', light: '#cfe07c' };
const LIGHTHOUSE = { dark: '#d14b3f', light: '#fff3e0' };
const STONE = { dark: '#4f5566', light: '#8b90a3' };
const ROCK = { dark: '#7d838c', light: '#a9aeb5' };
const TENT = { dark: '#a8503c', light: '#ead6aa' };
/** Roofs from above: the side in the shadow and the one in the light. */
const ROOFS: Record<ShelterKind, { dark: string; light: string }> = {
  hut: { dark: '#8f4a36', light: '#b0614a' },
  long: { dark: '#4d6653', light: '#66846c' },
  round: { dark: '#c49a4c', light: '#e2bb68' },
  mushroom: { dark: '#b03f33', light: '#cf5344' },
  boat: { dark: '#3f7779', light: '#57989a' },
};
const WOOD = { dark: '#6f482c', light: '#b98352' };
const FIRE = { dark: '#e8622c', light: '#ffc84a' };

const mix = (a: Color, b: Color, part: number): Color => [
  a[0] + (b[0] - a[0]) * part,
  a[1] + (b[1] - a[1]) * part,
  a[2] + (b[2] - a[2]) * part,
];

const isIn = (spot: Point, radius: number, x: number, z: number) => Math.hypot(spot.x - x, spot.z - z) < radius;

/** The color of the ground or the water at a spot. */
function colorAt(land: Land, x: number, z: number): Color {
  const height = land.terrainHeight(x, z);
  if (height < 0) {
    const deep = smoothstep(0.45, 2.6, -height);
    return mix(mix(SEA.shallow, SEA.deep, deep), SEA.far, smoothstep(10, 27, land.coastDistance(x, z)));
  }
  // Lit from the top left
  const slope = land.terrainHeight(x + 1, z + 1) - land.terrainHeight(x - 1, z - 1);
  const light = Math.min(1.14, Math.max(0.78, 1 - slope * 0.16));
  const inland = smoothstep(8, 15, -land.coastDistance(x, z));
  let color: Color = height < 0.92 - 0.66 * inland ? LAND.sand : mix(LAND.meadow, LAND.woods, land.woods(x, z) * 0.75);
  if (land.spots.some((spot) => spot.kind === 'flowers' && isIn(spot, FLOWERS.reach, x, z))) color = LAND.flowers;
  if (height > 0.4 && land.bareDistance(x, z) < 0) color = LAND.way;
  if (land.springs.some((spring) => isIn(spring, SPRING.radius, x, z))) return SEA.shallow;
  return [color[0] * light, color[1] * light, color[2] * light];
}

/** Draws a map of an island up to `half` metres from its middle, with north up, as wide as the canvas. */
export function drawMap(context: OffscreenCanvasRenderingContext2D, land: Land, half: number) {
  const { width } = context.canvas;
  const scale = width / (half * 2);
  const picture = context.createImageData(width, width);
  for (let row = 0; row < width; row++) {
    for (let column = 0; column < width; column++) {
      const color = colorAt(land, (column + 0.5) / scale - half, (row + 0.5) / scale - half);
      const i = (row * width + column) * 4;
      picture.data.set(color, i);
      picture.data[i + 3] = 255;
    }
  }
  context.putImageData(picture, 0, 0);

  // From here on in metres, around the fire
  context.setTransform(scale, 0, 0, scale, width / 2, width / 2);
  context.lineJoin = context.lineCap = 'round';
  const round = ({ x, z }: Point, radius: number, { dark, light }: { dark: string; light: string }) => {
    context.fillStyle = dark;
    context.beginPath();
    context.arc(x, z, radius, 0, Math.PI * 2);
    context.fill();
    context.fillStyle = light;
    context.beginPath();
    context.arc(x - radius * 0.22, z - radius * 0.26, radius * 0.62, 0, Math.PI * 2);
    context.fill();
  };
  /** From one end to the other, as wide as it is. */
  const bar = (from: Point, to: Point, wide: number, color: string) => {
    context.strokeStyle = color;
    context.lineWidth = wide;
    context.beginPath();
    context.moveTo(from.x, from.z);
    context.lineTo(to.x, to.z);
    context.stroke();
  };
  const deck = (one: Deck) => {
    const end = beside(one, one.rotation, one.length);
    context.lineCap = 'butt';
    bar(one, end, one.half * 2 + 0.9, WOOD.dark);
    bar(one, end, one.half * 2, WOOD.light);
    context.lineCap = 'round';
  };
  const log = ({ x, z, rotation }: Prop) => {
    const [from, to] = [-0.9, 0.9].map((across) => beside({ x, z }, rotation, 0, across)) as [Point, Point];
    bar(from, to, 0.9, WOOD.dark);
  };
  const wreck = ({ x, z, rotation }: Prop) => {
    const [from, to] = [-2.3, 2.3].map((along) => beside({ x, z }, rotation, along)) as [Point, Point];
    bar(from, to, 2.4, WOOD.dark);
    bar(from, to, 1.2, WOOD.light);
  };
  const tent = ({ x, z, rotation }: Prop) => {
    context.save();
    context.translate(x, z);
    context.rotate(-rotation);
    context.fillStyle = TENT.light;
    context.fillRect(-1.8, -1.9, 3.6, 3.8);
    context.fillStyle = TENT.dark;
    context.fillRect(-0.3, -1.9, 0.6, 3.8);
    context.restore();
  };

  const shelter = ({ x, z, rotation, shape }: Prop) => {
    const kind = shelterKind(shape);
    const { half, depth, falls } = SHELTERS[kind].roof;
    const { dark, light } = ROOFS[kind];
    context.save();
    context.translate(x, z);
    context.rotate(-rotation);
    // One half of it, and then the other one
    for (const [color, from] of [
      [dark, 0],
      [light, Math.PI],
    ] as const) {
      context.fillStyle = color;
      context.beginPath();
      if (falls === 'around') context.ellipse(0, 0, half, depth, 0, from, from + Math.PI);
      else if (falls === 'sides') context.rect(from ? -half : 0, -depth, half, depth * 2);
      else context.rect(-half, from ? -depth : 0, half * 2, depth);
      context.fill();
    }
    context.restore();
  };

  /** What each thing looks like from above, or null for what's too small to see. */
  const drawn: Record<LandKind, ((prop: Prop) => void) | null> = {
    pine: (prop) => round(prop, 1.5 * prop.scale, PINE),
    oak: (prop) => round(prop, 2 * prop.scale, OAK),
    birch: (prop) => round(prop, 1.1 * prop.scale, BIRCH),
    oldTree: (prop) => round(prop, 4.6, OAK),
    stone: (prop) => round(prop, 0.8, STONE),
    lighthouse: (prop) => round(prop, 2.1, LIGHTHOUSE),
    wreck,
    rock: (prop) => round(prop, 0.95 * prop.scale, ROCK),
    log,
    tent,
    shelter,
    campfire: (prop) => round(prop, 1.5, FIRE),
    table: null,
    sign: null,
    rack: null,
    rail: null,
    post: null,
  };

  land.decks.forEach(deck);
  // Those in the back first
  for (const prop of land.props.toSorted((a, b) => a.z - b.z)) {
    if (!isSeasonal(prop.kind)) drawn[prop.kind]?.(prop);
  }
}
