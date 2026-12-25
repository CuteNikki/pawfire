import type { PickedEmote, Touch } from '@campfire/shared';

import type { Feeling } from './awareness';
import type { EyesShape, MouthShape } from './cat-paint';

/** One face, for a while, and how the head moves along with it, in radians: left, to its side and down. */
export interface Beat {
  eyes: EyesShape;
  mouth: MouthShape;
  seconds: number;
  turn?: number;
  tilt?: number;
  nod?: number;
  /** Scratches its cheek, if it has a paw free. */
  scratch?: boolean;
}

/** What a cat is up to, as far as its face goes. */
export type Mood = Feeling | PickedEmote | Touch | 'openArms' | 'patted' | 'idle' | 'walk' | 'hurt' | 'guest';

interface Faces {
  /** Seconds of just looking around calmly between two acts. Without it they follow each other. */
  pause?: readonly [min: number, max: number];
  /** Little scenes, picked at random. */
  acts: readonly (readonly Beat[])[];
}

const beat = (
  eyes: EyesShape,
  mouth: MouthShape,
  seconds: number,
  head: Pick<Beat, 'turn' | 'tilt' | 'nod' | 'scratch'> = {},
) => ({
  eyes,
  mouth,
  seconds,
  ...head,
});

const CALM = beat('open', 'smile', 0);

const LOOK_AROUND = [beat('left', 'smile', 1.3, { turn: 0.32 }), beat('right', 'smile', 1.3, { turn: -0.32 })];
const LOOK_BACK = [beat('right', 'smile', 1.1, { turn: -0.32 }), beat('left', 'blep', 1.5, { turn: 0.28 })];
const YAWN = [
  beat('sleepy', 'smile', 1.1, { nod: 0.06 }),
  beat('closed', 'yawn', 1.3, { nod: -0.16 }),
  beat('sleepy', 'smile', 0.9),
];
const BLEP = [beat('open', 'blep', 1.9, { tilt: 0.12 })];
const GLAD = [beat('happy', 'smile', 1.6, { tilt: -0.1 })];

const FACES: Record<Mood, Faces> = {
  idle: {
    pause: [3, 7],
    acts: [
      LOOK_AROUND,
      LOOK_BACK,
      YAWN,
      BLEP,
      GLAD,
      [beat('cozy', 'smile', 1.5)],
      [beat('open', 'grin', 1.4, { tilt: 0.1 })],
      [beat('winkLeft', 'smile', 0.8, { tilt: 0.1 })],
      [beat('open', 'pout', 1.5, { tilt: -0.12 })],
    ],
  },
  // A butterfly on its head
  guest: {
    pause: [1.5, 4],
    acts: [
      [beat('up', 'oh', 1.7, { nod: -0.24 }), beat('happy', 'grin', 1.8, { nod: -0.08, tilt: 0.1 })],
      // Trying to see it from one side, and then from the other
      [
        beat('up', 'smile', 1.3, { nod: -0.18, tilt: 0.24 }),
        beat('up', 'smile', 1.3, { nod: -0.18, tilt: -0.24 }),
        beat('cozy', 'smile', 1.5),
      ],
      // It tickles
      [
        beat('up', 'pout', 1, { nod: -0.14 }),
        beat('squeezed', 'smile', 1.9, { tilt: 0.22, nod: 0.02, scratch: true }),
        beat('open', 'blep', 1.3),
      ],
      [beat('up', 'grin', 1.5, { nod: -0.2, turn: 0.16 }), beat('stars', 'grin', 1.5, { nod: -0.1 })],
    ],
  },
  walk: {
    pause: [3, 6],
    acts: [[beat('happy', 'smile', 1.4)], [beat('open', 'grin', 1.8)], [beat('open', 'blep', 1.8)]],
  },
  sit: {
    pause: [1, 2.8],
    acts: [
      LOOK_AROUND,
      LOOK_BACK,
      YAWN,
      BLEP,
      GLAD,
      [beat('cozy', 'smile', 2.2, { nod: 0.05 })],
      // Something up in the sky
      [beat('wide', 'oh', 1.4, { nod: -0.2, turn: 0.15 }), beat('stars', 'grin', 1.3, { nod: -0.2, turn: 0.15 })],
      // Nods off, and wakes up with a start
      [
        beat('sleepy', 'smile', 1.2, { nod: 0.05 }),
        beat('closed', 'smile', 1.7, { nod: 0.16, tilt: 0.08 }),
        beat('wide', 'oh', 0.7, { nod: -0.05 }),
      ],
      [beat('wink', 'smile', 0.8, { tilt: -0.1 })],
      [beat('open', 'pout', 1.6, { tilt: 0.12 }), beat('happy', 'grin', 1.2)],
    ],
  },
  lie: {
    pause: [0.6, 2],
    acts: [
      YAWN,
      YAWN,
      BLEP,
      GLAD,
      [beat('left', 'smile', 1.6, { turn: 0.35 }), beat('sleepy', 'smile', 1.4, { turn: 0.2 })],
      [beat('cozy', 'smile', 3.2, { tilt: 0.12 })],
      // A nap
      [beat('sleepy', 'smile', 1.6), beat('closed', 'smile', 5, { nod: 0.12, tilt: 0.1 }), beat('sleepy', 'smile', 1)],
      [beat('sleepy', 'blep', 1.4), beat('closed', 'blep', 3.4, { nod: 0.1, tilt: -0.1 })],
      [beat('open', 'pout', 1.4, { tilt: -0.15 })],
    ],
  },
  dance: {
    acts: [
      [beat('happy', 'grin', 1.6)],
      [beat('open', 'laugh', 1.4)],
      [beat('stars', 'grin', 1.6)],
      [beat('squeezed', 'laugh', 1.2)],
      [beat('wink', 'grin', 0.7), beat('winkLeft', 'grin', 0.7)],
      [beat('left', 'smile', 0.6), beat('right', 'smile', 0.6), beat('happy', 'laugh', 1)],
      [beat('open', 'blep', 1.3)],
    ],
  },
  // What others do makes them feel
  curious: {
    acts: [
      [beat('open', 'smile', 2.4), beat('happy', 'smile', 1.2)],
      [beat('open', 'smile', 1.6, { tilt: 0.12 }), beat('open', 'grin', 1.6)],
      [beat('open', 'oh', 0.5), beat('open', 'smile', 2.2, { tilt: -0.1 })],
    ],
  },
  glad: {
    acts: [
      [beat('happy', 'smile', 2), beat('open', 'grin', 1.4)],
      [beat('open', 'grin', 1.2), beat('happy', 'grin', 1.8)],
      [beat('cozy', 'smile', 1.4, { tilt: 0.1 }), beat('happy', 'smile', 1.6)],
    ],
  },
  delighted: {
    acts: [
      [beat('wide', 'oh', 0.35), beat('happy', 'laugh', 1.7), beat('happy', 'smile', 1.4)],
      [beat('stars', 'grin', 1.4), beat('happy', 'laugh', 1.6)],
      [beat('open', 'laugh', 1.2), beat('happy', 'grin', 2)],
    ],
  },
  thrilled: {
    acts: [
      [beat('wide', 'oh', 0.6), beat('stars', 'laugh', 2.6)],
      [beat('stars', 'laugh', 1.8), beat('squeezed', 'laugh', 1), beat('stars', 'grin', 1.4)],
    ],
  },
  amused: {
    acts: [
      [beat('wide', 'oh', 0.4), beat('squeezed', 'laugh', 1.8), beat('happy', 'grin', 1.4)],
      [beat('happy', 'laugh', 1.5), beat('wink', 'grin', 0.8), beat('happy', 'smile', 1.2)],
    ],
  },
  hopeful: {
    acts: [
      [beat('wide', 'smile', 1.4), beat('open', 'oh', 0.9)],
      [beat('open', 'oh', 0.8), beat('wide', 'grin', 1.4)],
    ],
  },
  hungry: {
    acts: [
      [beat('stars', 'grin', 1.6), beat('open', 'blep', 1.2)],
      [beat('wide', 'oh', 0.4), beat('stars', 'smile', 1.6), beat('happy', 'blep', 1.2)],
      [beat('open', 'blep', 1), beat('stars', 'laugh', 1.6)],
    ],
  },
  worried: {
    acts: [
      [beat('wide', 'oh', 1.4), beat('teary', 'pout', 1.6)],
      [beat('scared', 'oh', 1.2), beat('wide', 'pout', 1.6)],
    ],
  },
  sorry: {
    acts: [
      [beat('teary', 'pout', 1.4, { tilt: 0.14 }), beat('cozy', 'smile', 1.6)],
      [beat('open', 'pout', 1.3, { tilt: -0.14 }), beat('happy', 'smile', 1.6)],
    ],
  },
  startled: {
    acts: [
      [beat('scared', 'oh', 0.7), beat('squeezed', 'ouch', 0.6), beat('wide', 'smile', 1)],
      [beat('wide', 'yawn', 0.8), beat('scared', 'oh', 1.2)],
    ],
  },
  // Out of the fire, tail first
  hurt: {
    acts: [
      [beat('wide', 'oh', 0.25), beat('squeezed', 'ouch', 3), beat('teary', 'pout', 2.5, { nod: 0.08 })],
      [
        beat('squeezed', 'yawn', 0.8, { nod: -0.15 }),
        beat('squeezed', 'ouch', 1.4),
        beat('wide', 'oh', 0.5),
        beat('squeezed', 'ouch', 0.7),
        beat('teary', 'ouch', 2.5),
      ],
      [beat('wide', 'yawn', 0.6), beat('squeezed', 'ouch', 2.7), beat('teary', 'pout', 2.5, { tilt: 0.12 })],
    ],
  },
  pat: {
    acts: [
      [beat('happy', 'smile', 1.6), beat('open', 'grin', 1.6)],
      [beat('cozy', 'smile', 1.8), beat('happy', 'grin', 1.4)],
      [beat('open', 'grin', 1.2), beat('wink', 'smile', 0.8), beat('happy', 'smile', 1.2)],
    ],
  },
  patted: {
    acts: [
      [beat('happy', 'smile', 1.8), beat('squeezed', 'grin', 1.4)],
      [beat('cozy', 'smile', 1.5), beat('happy', 'blep', 1.8)],
      [beat('squeezed', 'smile', 1.4), beat('happy', 'grin', 1.8)],
    ],
  },
  openArms: {
    acts: [
      [beat('wide', 'grin', 1.6), beat('happy', 'smile', 1.2)],
      [beat('open', 'smile', 1.4), beat('stars', 'grin', 1.6)],
      [beat('happy', 'grin', 1.4), beat('teary', 'smile', 1.6)],
    ],
  },
  hug: {
    acts: [
      [beat('happy', 'smile', 2.6), beat('squeezed', 'smile', 1.8)],
      [beat('cozy', 'smile', 2), beat('happy', 'grin', 2.4)],
      [beat('squeezed', 'grin', 1.4), beat('happy', 'smile', 3)],
    ],
  },
  wave: {
    acts: [
      [beat('open', 'grin', 0.8), beat('wink', 'grin', 1.6)],
      [beat('happy', 'grin', 2.4)],
      [beat('wide', 'oh', 0.4), beat('happy', 'laugh', 2)],
      [beat('winkLeft', 'smile', 0.9), beat('open', 'grin', 1.5)],
    ],
  },
  cheer: {
    acts: [
      [beat('stars', 'laugh', 2.4)],
      [beat('squeezed', 'laugh', 1.1), beat('stars', 'grin', 1.3)],
      [beat('wide', 'oh', 0.4), beat('stars', 'laugh', 2)],
      [beat('happy', 'laugh', 1.2), beat('open', 'laugh', 1.2)],
    ],
  },
  bow: {
    acts: [[beat('closed', 'smile', 2.2)], [beat('cozy', 'smile', 1.5), beat('wink', 'smile', 0.9)]],
  },
  yes: {
    acts: [[beat('happy', 'grin', 1.8)], [beat('open', 'grin', 0.8), beat('happy', 'smile', 1)]],
  },
  no: {
    acts: [[beat('closed', 'pout', 2)], [beat('open', 'pout', 1), beat('squeezed', 'pout', 1)]],
  },
  shrug: {
    acts: [[beat('up', 'pout', 1.9)], [beat('left', 'pout', 0.9), beat('right', 'smile', 1)]],
  },
  kiss: {
    acts: [
      [beat('closed', 'oh', 0.85), beat('wink', 'grin', 1.4)],
      [beat('happy', 'oh', 0.85), beat('winkLeft', 'smile', 1.4)],
    ],
  },
  love: {
    acts: [
      [beat('stars', 'grin', 2.8)],
      [beat('happy', 'smile', 1.5), beat('stars', 'laugh', 1.4)],
      [beat('cozy', 'smile', 1.3), beat('happy', 'grin', 1.6)],
    ],
  },
  shy: {
    acts: [
      [beat('left', 'smile', 1), beat('happy', 'smile', 0.9), beat('right', 'smile', 1)],
      [beat('squeezed', 'smile', 1.1), beat('wide', 'smile', 0.8), beat('happy', 'smile', 1)],
    ],
  },
  gasp: {
    acts: [[beat('wide', 'oh', 2)], [beat('wide', 'yawn', 1.1), beat('wide', 'oh', 0.9)]],
  },
  cry: {
    acts: [
      [beat('teary', 'wail', 1.2), beat('squeezed', 'wail', 2.1)],
      [beat('squeezed', 'wail', 1.6), beat('teary', 'pout', 0.6), beat('teary', 'wail', 1.1)],
    ],
  },
  grumpy: {
    acts: [
      [beat('squeezed', 'pout', 1.2), beat('open', 'pout', 1.5)],
      [beat('closed', 'pout', 1.4), beat('left', 'pout', 1.3)],
    ],
  },
  stretch: {
    acts: [
      [beat('sleepy', 'smile', 0.7), beat('closed', 'yawn', 1.4), beat('happy', 'smile', 0.8)],
      [beat('squeezed', 'smile', 1.9), beat('cozy', 'smile', 1)],
    ],
  },
  sleep: {
    acts: [
      [beat('closed', 'smile', 9)],
      [beat('closed', 'smile', 6), beat('closed', 'blep', 5)],
      // Something to eat, in its dream
      [beat('closed', 'smile', 5), beat('closed', 'grin', 1.2), beat('happy', 'smile', 2)],
    ],
  },
  laugh: {
    acts: [
      [beat('squeezed', 'laugh', 2.6)],
      [beat('happy', 'laugh', 1.2), beat('squeezed', 'laugh', 1.4)],
      [beat('squeezed', 'laugh', 1.5), beat('open', 'grin', 0.4), beat('squeezed', 'laugh', 0.7)],
    ],
  },
};

/** Decides which face a cat makes, one little scene after another. */
export class Expressions {
  private mood: Mood = 'idle';
  private queue: Beat[] = [CALM];
  private left = 2;
  private last: readonly Beat[] | null = null;

  constructor(private random: () => number = Math.random) {}

  /** Starts on a mood, also when it's the one the cat is already in. */
  start(mood: Mood) {
    this.mood = mood;
    this.queue = [];
    // Emotes show at once, everything else comes along by itself
    if (mood === 'idle' || mood === 'walk') this.rest();
    else this.act();
  }

  update(mood: Mood, seconds: number): Beat {
    if (mood !== this.mood) this.start(mood);
    this.left -= seconds;
    if (this.left <= 0) {
      const done = this.queue.shift();
      if (this.queue[0]) this.left = this.queue[0].seconds;
      else if (done !== CALM && FACES[this.mood].pause) this.rest();
      else this.act();
    }
    return this.queue[0] ?? CALM;
  }

  private rest() {
    const [min, max] = FACES[this.mood].pause ?? [0, 0];
    this.queue = [CALM];
    this.left = min + this.random() * (max - min);
  }

  private act() {
    // Never the same one twice in a row
    const acts = FACES[this.mood].acts.filter((act) => act !== this.last);
    this.last = acts[Math.floor(this.random() * acts.length)] ?? [CALM];
    this.queue = [...this.last];
    this.left = this.queue[0]?.seconds ?? 0;
  }
}
