/** What the player wants to see, as chosen in the settings. Whatever makes any of it has to ask here. */
export const CHOSEN = {
  /** The share of all particles that there are, from 0 to 1, also for shaders. */
  particles: { value: 1 },
  animals: true,
  /** Whether nothing should flicker or sway the picture. */
  lessMotion: false,
  /** Up to where they hear voices, in metres. */
  hearsUntil: 0,
};

/** Whether to leave out one of many particles, for only the chosen share of them to be there. */
export const isLeftOut = () => Math.random() >= CHOSEN.particles.value;

const GOLDEN = 0.618034;
/** The same where it's always the same ones: whether that's number `i`, evenly from everywhere among them. */
export const isAmongLeftOut = (i: number) => (i * GOLDEN) % 1 >= CHOSEN.particles.value;
