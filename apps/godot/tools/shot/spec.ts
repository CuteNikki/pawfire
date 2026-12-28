/** A picture to take of both games, from the same spot at the same moment, to put them side by side. */
export interface Spec {
  /** Where the camera is and what it looks at, in metres: seen from the player's feet with `near`, or else in the world. */
  camera: [number, number, number];
  at: [number, number, number];
  near?: boolean;
  fov?: number;
  time?: 'sunrise' | 'noon' | 'evening' | 'sunset' | 'night';
  weather?: string;
  season?: string;
  /** Where the player stands, on the ground unless there's a `y`. Everyone's camp has its fire at 0, 0. */
  me?: { x: number; y?: number; z: number; yaw: number };
  /** What the player looks like, as in packages/shared/src/looks.ts. A plain cat without it. */
  look?: Record<string, string>;
  /** What the player does. */
  emote?: string;
  /** What else happens in Pawfire, as code that knows `game`, such as `game.me.lamp.hold()`. Scenes have their own ways. */
  run?: string;
  /** How long to wait for everything to be there, in seconds. */
  wait?: number;
  width?: number;
  height?: number;
}
export const LOOK = {
  species: 'cat', coat: 'ginger', pattern: 'tabby', mark: 'cinnamon', eyes: 'leaf', otherEye: 'leaf', eyeShape: 'round', lashes: 'none', brows: 'none', nose: 'coral', mouth: 'cat', beans: 'coral', cheeks: 'blush', blush: 'pink', whiskers: 'short', neck: 'none', neckColor: 'cherry', neckPattern: 'plain', neckMark: 'chalk', hat: 'none', hatColor: 'pumpkin', hatPattern: 'plain', hatMark: 'chalk', glasses: 'none', glassesColor: 'coal', face: 'none', faceColor: 'lagoon', back: 'none', backColor: 'pine', backPattern: 'plain', backMark: 'sun', clothes: 'none', clothesColor: 'lagoon', clothesPattern: 'stripes', clothesMark: 'chalk', floatie: 'cherry', light: 'lantern', lightColor: 'cherry',
};
export const ROOT = `${import.meta.dir}/../..`;
export const PAWFIRE = `${ROOT}/../pawfire`;
const { EVERYONES_CAMP, Land, landOf } = await import(`${PAWFIRE}/packages/shared/src/index.ts`);
let land: { floorHeight(x: number, z: number): number } | null = null;

/** Everything a picture needs, with places in the world. */
export function complete(spec: Spec) {
  const { x, z, y, yaw } = spec.me ?? { x: 3, z: 3, yaw: 0 };
  const me = { x, z, yaw, y: y ?? (land ??= new Land(landOf(EVERYONES_CAMP)) as NonNullable<typeof land>).floorHeight(x, z) };
  const place = ([a, b, c]: [number, number, number]) => (spec.near ? [a + me.x, b + me.y, c + me.z] : [a, b, c]);
  const all = { fov: 50, time: 'noon' as const, weather: 'clear', season: 'summer', emote: '', run: '', wait: 3, width: 1280, height: 720 };
  return { ...all, ...spec, me, camera: place(spec.camera), at: place(spec.at), look: { ...LOOK, ...spec.look } };
}

const given = process.argv[2] ?? '{}';
/** The first argument, as JSON or as the name of a file with it. A list of them takes several. */
export const read = async (): Promise<(Spec & { name: string })[]> => {
  const all = JSON.parse(/^\s*[[{]/.test(given) ? given : await Bun.file(given).text());
  return [all].flat();
};
