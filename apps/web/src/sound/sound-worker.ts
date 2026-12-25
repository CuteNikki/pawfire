import { cook, filesOf, recipeOf, SOUND_NAMES, type SoundName } from './recipes';

/** One variant of a sound, for one ear or both. */
export interface Cooked {
  name: SoundName;
  ears: ReturnType<typeof cook>;
}

// Makes every sound while the game goes on, and hands over each as soon as it's done. What goes on and on takes the longest.
const inOrder = SOUND_NAMES.filter((name) => !filesOf(name)).toSorted(
  (a, b) => Number(recipeOf(a).loops ?? false) - Number(recipeOf(b).loops ?? false),
);
for (const name of inOrder) {
  for (let variant = 0; variant < (recipeOf(name).variants ?? 1); variant++) {
    const cooked: Cooked = { name, ears: cook(name, variant, Math.random) };
    self.postMessage(cooked, { transfer: cooked.ears.map(({ buffer }) => buffer) });
  }
}
self.postMessage(null);
