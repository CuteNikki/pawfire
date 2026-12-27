import {
  between,
  createRandom,
  hasRoofAbove,
  smoothstep,
  STRIKES,
  type Lightning,
  type Nature,
} from '@campfire/shared';
import { heardFrom } from '@/sound/hearing';
import { sounds } from '@/sound/sounds';
import type { Ears } from '@/voice/hearing';

import type { Creatures } from './creatures';
import { burningNear, land } from './here';
import { seedOf } from './rounds';
import { sharedTime } from './shared-time';
import type { WeatherNow } from './weather';

/** From how far away they can be heard, in metres. */
const REACH = {
  fire: 17,
  sizzle: 11,
  sea: 34,
  river: 17,
  leaves: 34,
  bird: 42,
  gull: 75,
  owl: 75,
  crickets: 26,
  grasshopper: 16,
  bee: 4.5,
};
/** Up to how far above the ground there are leaves, and owls in them, in metres. */
const TREETOPS = 6;
/** On calm days the wind is only just there, and it gets louder quicker than it gets stronger. */
const BREEZE = { least: 0.04, power: 2.5 };
/** How many of them there are in each season, from 0 to 1. */
const CRICKETS: Record<Nature, number> = { spring: 0.6, summer: 1, fall: 0.5, winter: 0 };
const BIRDS: Record<Nature, number> = { spring: 1, summer: 0.8, fall: 0.5, winter: 0.25 };
const GRASSHOPPERS: Record<Nature, number> = { spring: 0.3, summer: 1, fall: 0.4, winter: 0 };
const LEAVES: Record<Nature, number> = { spring: 0.8, summer: 1, fall: 1, winter: 0.25 };
/** One of a kind calls once in so many seconds, when there are as many as there can be: at some moment that is up to the time. */
const EVERY = { bird: 5.2, gull: 24, owl: 52, grasshopper: 6 };
type Kind = keyof typeof EVERY;
/** Whoever comes later than this, in seconds, has missed it. */
const MISSED = 0.5;
/** Seconds between two drops that hit the fire. */
const SIZZLES = [0.05, 0.5] as const;
/** How wide the squares are in each of which a grasshopper lives, in metres. */
const MEADOW = 8;
/** How likely another bird answers, and after how long, in seconds. */
const ANSWER = { chance: 0.4, after: 1.6 };
/**
 * Thunder comes this long after its lightning, in seconds, and whoever comes after `missed` hasn't seen it.
 * Off the beach, the strike itself is heard, and only its rumbling from further away, down to `faint`.
 */
const THUNDER = { first: 0.15, last: 6, missed: 1, faint: 0.6 };
/** Wind gets rough from here on, up to where it's a storm, and then waves break. */
const ROUGH = { from: 0.3, full: 1 };
/** How much of the breeze and of the usual waves is left in one. */
const LEFT = { breeze: 0.2, waves: 0.35 };
/** How often it looks for the beach, in seconds, how far away and in how many directions. */
const LOOKS = { every: 0.25, distances: [1.5, 3, 6, 10, 15, 21, 28], ways: 10 };
/** Further inland than this, in metres, water is that of the river. */
const INLAND = 4;
/** How much further inland the river is heard as it is everywhere: towards the sea it slows down and gets quiet. */
const CALMS = 8;
/** What's left of the waves for someone far out, as they break at the beach. */
const OUT_AT_SEA = 0.25;
/** How quickly the sea and the river get louder and quieter, as a share of the rest of the way per second. */
const EASE = 2.5;

interface Surroundings {
  ears: Ears;
  /** From 0 by day to 1 at night. */
  dark: number;
  weather: WeatherNow['now'];
  nature: Nature;
  lightning: Lightning | null;
  creatures: Creatures;
}

/** What the island sounds like around the player: wind and rain, the sea, the fire, and its animals. */
export class Ambience {
  private loops = {
    wind: sounds.loop('wind'),
    gale: sounds.loop('gale'),
    blizzard: sounds.loop('blizzard'),
    leaves: sounds.loop('leaves'),
    rain: sounds.loop('rain'),
    rainOnTent: sounds.loop('rainOnTent'),
    waves: sounds.loop('waves'),
    surf: sounds.loop('surf'),
    river: sounds.loop('river'),
    crickets: sounds.loop('crickets'),
    bee: sounds.loop('bee'),
    fire: sounds.loop('fire'),
  };
  /** The last call of each kind that was due. */
  private called: Partial<Record<Kind, number>> = {};
  private nextDrop = 0;
  private sea = { volume: 0, side: 0 };
  private shore = { volume: 0, side: 0 };
  private river = { volume: 0, side: 0 };
  private bank = { volume: 0, side: 0 };
  private nextLook = 0;
  private tented = 0;
  /** The last lightning that was seen, and the thunder that's on its way, with the seconds until it's there. */
  private struck: number | null = null;
  private coming: { left: number; far: number; turn: number }[] = [];

  update(seconds: number, { ears, dark, weather, nature, lightning, creatures }: Surroundings) {
    const { rain, snow, wind } = weather;
    const { loops } = this;
    // Snow swallows a lot of it
    const clear = 1 - 0.4 * snow;
    // Nor is there much to hear of it in the rain, unless it's a storm
    const drowned = (1 - rain * (1 - wind)) ** 2;
    // Whoever doesn't see them doesn't want to hear them either
    const animals = Number(creatures.areOut);
    const rough = smoothstep(ROUGH.from, ROUGH.full, wind);
    const usual = (left: number) => 1 - (1 - left) * rough;
    // Cloth keeps some of it out
    const outside = 1 - 0.4 * this.tented;
    loops.gale.set(rough * outside);
    loops.blizzard.set(rough * snow * outside);
    loops.wind.set(usual(LEFT.breeze) * (BREEZE.least + (1 - BREEZE.least) * wind ** BREEZE.power) * clear * drowned);
    loops.leaves.set(
      LEAVES[nature] *
        (0.3 + 0.7 * wind) *
        (0.35 + 0.65 * land.woods(ears.x, ears.z)) *
        heardFromLand(ears, REACH.leaves, TREETOPS) *
        clear *
        drowned,
    );
    this.tented += (Number(hasRoofAbove(land, ears)) - this.tented) * (1 - Math.exp(-6 * seconds));
    loops.rain.set(rain * (1 - 0.7 * this.tented));
    loops.rainOnTent.set(rain * this.tented);
    loops.crickets.set(
      animals *
        CRICKETS[nature] *
        Math.max(0, dark * 2 - 1) *
        (1 - Math.max(rain, snow)) *
        heardFromLand(ears, REACH.crickets),
    );

    const bee = creatures.closestBee(ears);
    const buzz = bee ? heardFrom(ears, bee, REACH.bee) : { volume: 0, side: 0 };
    loops.bee.set(buzz.volume, buzz.side);

    const { x, z } = burningNear(ears.x, ears.z);
    const flames = { x, y: land.terrainHeight(x, z), z };
    const fire = heardFrom(ears, flames, REACH.fire);
    loops.fire.set(fire.volume, fire.side);
    // Most drops are small
    this.nextDrop -= seconds * rain;
    if (rain > 0 && this.nextDrop <= 0) {
      this.nextDrop = between(Math.random, ...SIZZLES);
      const { volume, side } = heardFrom(ears, flames, REACH.sizzle);
      sounds.play('sizzle', { volume: volume * (0.2 + 0.8 * Math.random() ** 2), side });
    }

    this.nextLook -= seconds;
    if (this.nextLook <= 0) {
      this.nextLook = LOOKS.every;
      this.shore = lookForSea(ears);
      this.bank = lookForRiver(ears);
    }
    const ease = 1 - Math.exp(-EASE * seconds);
    for (const [now, soon] of [
      [this.sea, this.shore],
      [this.river, this.bank],
    ] as const) {
      now.volume += (soon.volume - now.volume) * ease;
      now.side += (soon.side - now.side) * ease;
    }
    loops.waves.set(this.sea.volume * (0.75 + 0.25 * wind) * usual(LEFT.waves), this.sea.side);
    loops.surf.set(this.sea.volume * rough, this.sea.side);
    loops.river.set(this.river.volume, this.river.side);
    this.thunder(seconds, ears, lightning);

    const day = animals * (1 - dark);
    const dry = 1 - Math.max(rain, snow);
    this.now('bird', BIRDS[nature] * day * (0.15 + 0.85 * dry), (random) => {
      this.sing(ears, creatures, random);
      if (random() < ANSWER.chance) this.sing(ears, creatures, random, ANSWER.after * (0.6 + random()));
    });
    this.now('gull', day * (0.3 + 0.7 * dry), (random) => {
      const gull = any(creatures.gullsAwake, random);
      if (gull) sounds.play('gull', heardFrom(ears, gull, REACH.gull));
    });
    // Somewhere in the woods, wherever that is
    this.now('owl', dark > 0.7 ? animals * dry : 0, (random) =>
      sounds.play('owl', {
        volume: (0.4 + random() * 0.6) * heardFromLand(ears, REACH.owl, TREETOPS),
        side: random() * 1.4 - 0.7,
      }),
    );
    this.now('grasshopper', GRASSHOPPERS[nature] * day * dry, (random, count) => {
      // The one in some square around the player, the same one for everyone who is close to it
      const [across, down] = [Math.floor(random() * 3), Math.floor(random() * 3)];
      const squareOf = (at: number, one: number) => {
        const first = Math.floor(at / MEADOW) - 1;
        return first + ((((one - first) % 3) + 3) % 3);
      };
      const [column, row] = [squareOf(ears.x, across), squareOf(ears.z, down)];
      const lives = createRandom(seedOf('grasshopper', count, column, row));
      const [x, z] = [(column + lives()) * MEADOW, (row + lives()) * MEADOW];
      const y = land.terrainHeight(x, z);
      // They live in the grass
      if (y > 1) sounds.play('grasshopper', heardFrom(ears, { x, y, z }, REACH.grasshopper));
    });
  }

  /**
   * Does something every now and then, as often as there are `many` of a kind, from 0 to 1. When it does, and everything
   * about it, is up to the time, so that everyone hears the same.
   */
  private now(kind: Kind, many: number, run: (random: () => number, count: number) => void) {
    const count = Math.floor(sharedTime.exact / EVERY[kind]);
    const random = createRandom(seedOf(kind, count));
    const since = sharedTime.exact - (count + random()) * EVERY[kind];
    if (since < 0 || since > MISSED || this.called[kind] === count) return;
    this.called[kind] = count;
    if (random() < many) run(random, count);
  }

  /** One of the birds that are there, close by or in the distance. */
  private sing(ears: Ears, creatures: Creatures, random: () => number, after = 0) {
    const bird = any(creatures.birdsAwake, random);
    if (bird) sounds.play('bird', { ...heardFrom(ears, bird, REACH.bird), after });
  }

  /** Everyone hears it as late and as loud as they see it far away. */
  private thunder(seconds: number, { yaw }: Ears, lightning: Lightning | null) {
    if (lightning && lightning.shape !== this.struck) {
      this.struck = lightning.shape;
      const { far, turn } = lightning;
      const ago = lightning.ago / 1000;
      const late = THUNDER.first + (THUNDER.last - THUNDER.first) * far ** 2;
      if (ago < THUNDER.missed) this.coming.push({ left: late - ago, far, turn });
    }
    for (const one of this.coming) one.left -= seconds;
    for (const { far, turn } of this.coming.filter(({ left }) => left <= 0))
      sounds.play(far < STRIKES.close ? 'strike' : 'thunder', {
        volume: far < STRIKES.close ? 1 : 1 - (1 - THUNDER.faint) * far,
        side: Math.sin(turn - yaw) * 0.6,
      });
    this.coming = this.coming.filter(({ left }) => left > 0);
  }

  dispose() {
    for (const loop of Object.values(this.loops)) loop.stop();
  }
}

/** How loud something is that's all over the island, up to `tall` metres above the ground, for someone in the air or out at sea. */
function heardFromLand(ears: Ears, reach: number, tall = 0) {
  const { x, y, z } = ears;
  const out = Math.max(0, land.outAtSea(x, z));
  const up = Math.max(0, y - Math.max(0, land.terrainHeight(x, z)) - tall);
  return heardFrom(ears, { x: x + out, y: y - up, z }, reach).volume;
}

/** The closer the beach is, the louder, and from where the water is, or the land for someone out on it. */
function lookForSea(ears: Ears) {
  const isSea = (x: number, z: number) => land.terrainHeight(x, z) < 0 && land.coastDistance(x, z) > -INLAND;
  const isOut = isSea(ears.x, ears.z);
  const least = isOut ? OUT_AT_SEA * heardFrom(ears, { ...ears, y: 0 }, REACH.sea).volume : 0;
  for (const distance of LOOKS.distances) {
    const beach = Array.from({ length: LOOKS.ways }, (_, way) => {
      const turn = (way / LOOKS.ways) * Math.PI * 2;
      return { x: ears.x + Math.sin(turn) * distance, y: 0, z: ears.z + Math.cos(turn) * distance };
    }).filter(({ x, z }) => isSea(x, z) !== isOut);
    if (!beach.length) continue;
    const heard = beach.map((spot) => heardFrom(ears, spot, REACH.sea));
    const side = heard.reduce((sum, one) => sum + one.side, 0) / heard.length;
    return { volume: Math.max(least, heard[0]?.volume ?? 0), side };
  }
  return { volume: least, side: 0 };
}

/** Where the river is the closest. */
function lookForRiver(ears: Ears) {
  let loudest = { volume: 0, side: 0 };
  for (const { x, z } of land.river?.bends ?? []) {
    if (Math.hypot(x - ears.x, z - ears.z) > REACH.river) continue;
    const { volume, side } = heardFrom(ears, { x, y: 0, z }, REACH.river);
    const flows = Math.min(1, Math.max(0, (-land.coastDistance(x, z) - INLAND) / CALMS));
    if (volume * flows > loudest.volume) loudest = { volume: volume * flows, side };
  }
  return loudest;
}

const any = <Item>(items: readonly Item[], random: () => number) => items[Math.floor(random() * items.length)];
