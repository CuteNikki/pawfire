/** What tools/compare/pictures/take.ts takes a picture of, in both games. */
export interface Moment {
  name: string;
  camera: [number, number, number];
  at: [number, number, number];
  /** Where the player looks at, whom the shadows are around. */
  eyes: [number, number, number];
  fov: number;
  hour: number;
  weather: string;
  season: string;
  aurora: 'none' | 'clear' | 'always';
  lightning: { ago: number; turn: number; far: number; shape: number } | null;
  /** How long it has been going on. */
  seconds: number;
  clouds: boolean;
  /** Whether rain and snow fall, and whether there are fireflies. */
  falls: boolean;
  flies: boolean;
  /** The server's clock in ms, for fireworks. */
  now: number;
  /** Snowballs that just broke apart, only in Godot: x, y, z and how much of them. */
  dust: number[][];
  /** What someone runs in a circle on, such as "sand", only in Godot, or nothing for nobody. */
  walks: string;
  /** Trees and roofs that are only there for rain and leaves, and only in Godot: kind, x, z, turn, shape. */
  props: (string | number)[][];
  shadows: 'off' | 'static' | 'simple' | 'fine';
  distance: 'near' | 'usual' | 'far';
  /** Whether there's a ground, and boxes (width, height, depth, x, y, z, turn) and balls (radius, x, y, z, whether it's soft as
   * characters are) and trunks (radius, height, x, z) on it. */
  ground: boolean;
  boxes: number[][];
  balls: number[][];
  trunks: number[][];
  width: number;
  height: number;
  /** For the scene in Godot, in seconds. */
  wait: number;
}
export const USUAL: Omit<Moment, 'name'> = {
  camera: [0, 2.4, 5], at: [0, 0.85, 0], eyes: [0, 0.85, 0], fov: 50, hour: 12, weather: 'clear', season: 'summer', aurora: 'none',
  lightning: null, seconds: 1, clouds: true, falls: false, flies: false, now: 0, dust: [], walks: '', props: [], shadows: 'fine', distance: 'usual', ground: true,
  boxes: [[0.5, 1.2, 0.5, 0, 0.6, 0, 0.4], [0.1, 2.5, 0.1, 1.5, 1.25, -1, 0], [2, 0.15, 1, -2, 0.9, -0.5, 0.2], [3, 3, 3, 6, 1.5, -8, 0.5], [0.4, 6, 0.4, -7, 3, -10, 0], [2, 4, 2, 18, 2, -20, 0]],
  balls: [[0.4, -0.9, 0.4, 1.2, 1], [0.3, 1.1, 0.3, 1, 1], [2, -5, 5, -6, 0], [0.6, -2.5, 0.6, 1.5, 0]], trunks: [[0.25, 2, 2.6, 0.2], [0.5, 5, 0, -7]],
  width: 1280, height: 720, wait: 0.5,
};
