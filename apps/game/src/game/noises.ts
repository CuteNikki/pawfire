import { FLOAT_DEPTH, type Pose } from '@campfire/shared';
import { heardFrom } from '@/sound/hearing';
import type { SoundName } from '@/sound/recipes';
import { sounds, type HowToPlay } from '@/sound/sounds';
import type { Ears } from '@/voice/hearing';

import type { Avatar } from './avatar';
import { SINKING, splashing } from './cat-poses';
import { feltAt } from './ground';
import { land } from './here';
import { DEPTHS } from './wet';

/**
 * From how far away sounds can be heard, in metres: of steps, of whatever else someone does, of a big splash, and of a snowball
 * that lands, which is up to 27 metres from whoever threw it, and of one that flies past.
 */
const REACH = { steps: 13, usual: 18, splash: 28, snowball: 45, passing: 8, torch: 7 };
/** How loud someone's own steps are next to those of others, as they hear them all the time. */
const OWN = 0.75;
/** Someone runs this fast, in m/s. */
const RUNNING = 6.4;
/** Feet further down than this are in the water, in metres. */
const IN_WATER = 0.05;
/** Someone with a floatie who is this close to how far it lets them in, in metres, is swimming. */
const AFLOAT = 0.06;
/** Someone slower than this in the water isn't getting anywhere, in m/s. */
const DRIFTING = 0.4;
/** A little stick falls to the ground, or into a puddle, where it's a lot lighter than a foot. */
const STICK = { dry: { volume: 0.4, pitch: 1.9 }, wet: { volume: 0.18, pitch: 1.9 } };
/** How often bubbles come up from those who go under, in seconds. */
const GURGLES = 0.55;
/** When someone presses a snowball together, in seconds after they began to make it. */
const PRESSED = 0.4;
/** What's crisp still crunches between the teeth, but less and less. */
const CRUMBS = [0.55, 0.38, 0.26] as const;
/** When the rod swings forwards and when the bobber hits the water, in seconds after the cast began. */
const CAST = { whip: 0.3, lands: 0.95 };
/** Things smaller than this sound like the bobber, where 1 is a cat. */
const SMALL = 0.4;
/** How much of someone shakes: just a foot is quieter and quicker than all of them. */
const SHAKES = {
  feet: { volume: 0.4, pitch: 1.45 },
  belly: { volume: 0.7, pitch: 1.12 },
  all: { volume: 1, pitch: 0.95 },
};

/**
 * A bell that swings slower than this stays silent, and one that's this fast is at its loudest, in radians per second.
 * It rings again after so many seconds, or sooner on someone who shakes themselves.
 */
const BELL = { from: 1.2, loudest: 15, apart: 0.3, shaken: 0.13 };

/** What there is to hear of a snowball. */
const SNOW_SOUNDS = {
  scoop: 'snowScoop',
  press: 'snowPress',
  throw: 'snowThrow',
  breaks: 'snowBreaks',
  hits: 'snowHits',
} as const satisfies Record<string, SoundName>;

/** A piece is put down on a board, on another one, or falls into its place. */
const PIECES = {
  put: { volume: 0.4, pitch: 2.1 },
  takes: { volume: 0.6, pitch: 1.7 },
  falls: { volume: 0.45, pitch: 2.6 },
} as const satisfies Record<string, HowToPlay>;

type Place = Pick<Pose, 'x' | 'y' | 'z'>;

/** What someone was doing a moment ago. */
interface Before {
  emote: Avatar['cat']['currentEmote'];
  phase: Avatar['angler']['phase'];
  time: number;
  nibbles: number;
  shaking: boolean;
  burning: boolean;
  /** What they do with food on a stick, how many bites they took, how many sticks they dropped, and whether it burns. */
  meal: Avatar['skewer']['phase'];
  bites: number;
  chews: number;
  sticks: number;
  charred: boolean;
  /** What they do with a snowball, and for how long. */
  snow: Avatar['thrower']['phase'];
  snowTime: number;
  floatie: boolean;
  afloat: boolean;
  lit: boolean;
  /** How fast their bell swings, whether that's getting faster, and how long until it can ring again, in seconds. */
  bell: number;
  rises: boolean;
  silent: number;
  /** How often their paw came down on someone's head, and how often they pulled or beat the water with them. */
  pats: number;
  strokes: number;
  /** How long until the next bubbles, in seconds. */
  next: number;
}

/** How loud someone is for how fast they are. */
const effort = ({ speed }: Pose) => 0.4 + 0.6 * Math.min(1, speed / RUNNING);

const isInWater = (pose: Pose) =>
  (pose.y < -IN_WATER && land.terrainHeight(pose.x, pose.z) < 0) || land.inSpring(pose) > 0;

const isAfloat = ({ cat, pose }: Avatar) =>
  cat.hasFloatie && pose.y < AFLOAT - FLOAT_DEPTH && land.terrainHeight(pose.x, pose.z) < -FLOAT_DEPTH;

/** What everyone sounds like, from where they are. */
export class Noises {
  private ears: Ears = { x: 0, y: 0, z: 0, yaw: 0 };
  private before = new Map<string, Before>();
  private torch = sounds.loop('fire');

  /** Something at a spot, heard from there. */
  private at(place: Place, name: SoundName, reach = REACH.usual, { volume = 1, ...how }: HowToPlay = {}) {
    const heard = heardFrom(this.ears, place, reach);
    sounds.play(name, { ...how, side: heard.side, volume: heard.volume * volume });
  }

  /** A foot comes down, harder the faster they are. `extra` is for those who come down on both. */
  step(pose: Pose, id: string, isMe: boolean, extra = 1) {
    const { x, y, z } = pose;
    if (isInWater(pose)) {
      // Those with a floatie don't reach the ground
      if (!this.before.get(id)?.afloat) this.at(pose, 'wade', REACH.usual, { volume: effort(pose) });
      return;
    }
    // Nothing comes off cloth, such as what's in a tent and what it's made of
    const ground = feltAt(x, y, z) ?? 'tentFloor';
    const volume = effort(pose) * extra * (isMe ? OWN : 1);
    if (ground === 'puddle') {
      this.at(pose, 'splat', REACH.steps, { volume });
      return;
    }
    this.at(pose, ground, REACH.steps, { volume });
  }

  jump(pose: Pose, isMe: boolean) {
    this.at(pose, 'jump', REACH.steps, { volume: isMe ? OWN : 1 });
  }

  /** Back on the ground, up to 1 for the hardest landing. */
  land(pose: Pose, strength: number, id: string, isMe: boolean) {
    if (isInWater(pose)) return;
    this.at(pose, 'landing', REACH.usual, { volume: 0.25 + 0.75 * strength, pitch: 1.15 - 0.3 * strength });
    // The splash of both feet has all there is to hear of a step
    if (feltAt(pose.x, pose.y, pose.z) === 'puddle')
      this.at(pose, 'puddle', REACH.usual, { volume: 0.6 + 0.4 * strength });
    else this.step(pose, id, isMe, 1.2);
    if (this.before.get(id)?.bell) this.at(pose, 'bell', REACH.steps, { volume: strength });
  }

  /** Plants that someone walks through, up to 1 for the loudest. */
  brush(pose: Pose, amount: number) {
    this.at(pose, 'rustle', REACH.steps, { volume: amount * (0.35 + 0.65 * Math.min(1, pose.speed / RUNNING)) });
  }

  /** Something falls into the water, as big as `size`, where 1 is a cat. */
  plop(at: Place, size: number) {
    this.at(at, size > SMALL ? 'plop' : 'bobber', REACH.splash, { volume: 0.4 + 0.6 * size });
  }

  /** Someone jumps into water that is so deep, up to 1 for the hardest. Only where all of them gets wet do they dive in. */
  jumpIn(at: Place, depth: number, strength: number) {
    this.at(at, depth > DEPTHS.all ? 'splash' : 'splashShallow', REACH.splash, { volume: 0.4 + 0.6 * strength });
  }

  /** Someone's paws in the snow, a ball that leaves them, and one that breaks apart, on someone or on something. */
  snow(place: Place, what: keyof typeof SNOW_SOUNDS) {
    this.at(place, SNOW_SOUNDS[what], what === 'breaks' || what === 'hits' ? REACH.snowball : REACH.usual);
  }

  /** Someone else's snowball comes `from` somewhere, and is `closest` in a moment. The first `skip` seconds of it are over. */
  comes(closest: Place, from: Place, skip: number) {
    const { volume } = heardFrom(this.ears, closest, REACH.passing);
    sounds.play('snowComes', { volume, side: heardFrom(this.ears, from, REACH.passing).side, skip });
  }

  piece(at: Place, how: keyof typeof PIECES) {
    this.at(at, 'wood', REACH.steps, PIECES[how]);
  }

  /** A bird flies off. */
  takeOff(at: Place) {
    this.at(at, 'wings', REACH.usual);
  }

  /** A campfire is lit, or goes out. */
  fire(at: Place, lit: boolean) {
    this.at(at, lit ? 'flare' : 'out', REACH.usual);
  }

  update(seconds: number, everyone: ReadonlyMap<string, Avatar>, ears: Ears, me: Avatar) {
    this.ears = ears;
    for (const id of this.before.keys()) if (!everyone.has(id)) this.before.delete(id);
    let torch = { volume: 0, side: 0 };
    for (const [id, avatar] of everyone) {
      const { cat, angler, lamp, skewer, thrower, pose } = avatar;
      // A tail that burns crackles as well
      const burns = lamp.glow > 0 && lamp.kind === 'torch' ? lamp.middle : cat.isBurning && pose;
      if (burns) {
        const heard = heardFrom(ears, burns, REACH.torch);
        if (heard.volume > torch.volume) torch = heard;
      }
      const now: Before = {
        emote: cat.currentEmote,
        phase: angler.phase,
        time: angler.time,
        nibbles: angler.nibbles,
        shaking: cat.shaking > 0.15,
        burning: cat.isBurning,
        meal: skewer.phase,
        bites: skewer.bites,
        chews: skewer.chews,
        sticks: skewer.landed,
        charred: skewer.isBurning,
        snow: thrower.phase,
        snowTime: thrower.time,
        floatie: cat.hasFloatie,
        afloat: isAfloat(avatar),
        lit: lamp.glow > 0,
        bell: cat.bellSpeed,
        rises: false,
        silent: 0,
        pats: cat.pats?.count ?? 0,
        strokes: cat.strokes,
        next: 0,
      };
      const last = this.before.get(id);
      this.before.set(id, now);
      if (!last) continue;
      now.next = last.next - seconds;
      const pulls = now.strokes !== last.strokes;
      if (pulls && now.afloat && !now.emote && pose.speed > DRIFTING)
        this.at(pose, 'swim', REACH.usual, { volume: effort(pose) });
      this.ring(avatar, last, now, seconds);
      this.fish(avatar, last, now, avatar === me);
      this.cook(avatar, last, now, avatar === me);
      if (now.snow === 'scoop') {
        if (last.snow !== 'scoop') this.snow(pose, 'scoop');
        else if (last.snowTime < PRESSED && now.snowTime >= PRESSED) this.snow(pose, 'press');
      }
      if (now.shaking && !last.shaking) this.at(pose, 'shake', REACH.usual, SHAKES[cat.soaked ?? 'all']);
      if (now.burning && !last.burning) this.at(pose, 'flare');
      if (now.floatie !== last.floatie) this.at(pose, now.floatie ? 'floatie' : 'floatieOff');
      if (now.lit !== last.lit) this.at(pose, now.lit ? lamp.kind : 'out');
      if (now.emote && now.emote !== last.emote && now.emote !== 'pat')
        this.at(pose, 'clothes', REACH.steps, { volume: now.emote === 'hug' ? 1 : 0.5 });
      if (cat.pats && now.pats !== last.pats) this.at(cat.headTop(), cat.pats.how, REACH.steps);
      this.sink(pose, cat.sinking, now, pulls);
    }
    this.torch.set(torch.volume * 0.4, torch.side);
  }

  /** The ball in a bell hits it whenever that's at its fastest. */
  private ring({ pose, cat }: Avatar, last: Before, now: Before, seconds: number) {
    now.rises = now.bell > last.bell;
    now.silent = last.silent - seconds;
    // Not for a foot, which is far away from it
    if (now.bell && now.shaking && cat.soaked !== 'feet') {
      if (now.silent > 0) return;
      now.silent = BELL.shaken;
      this.at(pose, 'bell', REACH.steps, { volume: cat.shaking });
      return;
    }
    if (now.rises || !last.rises || now.silent > 0 || last.bell < BELL.from) return;
    now.silent = BELL.apart;
    const strength = Math.min(1, last.bell / BELL.loudest);
    this.at(pose, 'bell', REACH.steps, { volume: strength ** 1.5 });
  }

  /** Goes under, `beats` the water in this moment. */
  private sink(pose: Pose, sinking: number | null, now: Before, beats: boolean) {
    if (sinking === null) return;
    if (sinking <= SINKING.down) {
      if (beats && splashing(sinking) > 0.2) this.at(pose, 'struggle');
    } else if (now.next <= 0) {
      now.next = GURGLES * (0.85 + Math.random() * 0.3);
      this.at(pose, 'gurgle');
    }
  }

  /** The water is heard by itself, with whatever falls into it. */
  private fish({ pose, angler, news }: Avatar, last: Before, now: Before, isMe: boolean) {
    const passes = (moment: number) => now.phase === 'cast' && last.time < moment && now.time >= moment;
    if (passes(CAST.whip)) this.at(pose, 'whip');
    if (passes(CAST.lands)) this.at(angler.spot, 'bobber');
    if (now.nibbles > last.nibbles) this.at(angler.spot, 'nibble');
    if (now.phase === last.phase) return;
    if (now.phase === 'bite') this.at(pose, 'bite');
    if (now.phase === 'reel') this.at(pose, 'reel');
    if (now.phase === 'toss') this.at(pose, 'whip', REACH.usual, { volume: 0.6 });
    // Whoever has it for longer already carries it from the start
    if (now.phase === 'carry' && last.phase === 'pull')
      this.at(pose, isMe && news ? 'special' : 'caught', REACH.steps, { volume: isMe ? 1 : 0.6 });
    if (last.phase === 'reel' && now.phase === null && isMe) sounds.play('missed');
  }

  private cook({ pose, skewer }: Avatar, last: Before, now: Before, isMe: boolean) {
    // With the teeth coming together
    if (now.bites > last.bites) this.at(pose, skewer.isCrisp ? 'crunch' : 'munch', REACH.steps);
    if (now.chews > last.chews) {
      this.at(pose, 'chew', REACH.steps);
      if (skewer.isCrisp) this.at(pose, 'crunch', REACH.steps, { volume: CRUMBS[last.chews % CRUMBS.length] ?? 0 });
    }
    if (now.sticks > last.sticks) {
      if (skewer.landedWet) this.at(pose, 'splat', REACH.steps, STICK.wet);
      else this.at(pose, 'wood', REACH.steps, STICK.dry);
    }
    if (now.charred && !last.charred) this.at(pose, 'flare', REACH.usual, { volume: 0.45, pitch: 1.3 });
    if (now.meal === last.meal) return;
    if (now.meal === 'roast' || last.meal === 'get') this.at(pose, 'clothes', REACH.steps, { volume: 0.7 });
    if (last.meal !== 'roast' || now.meal !== 'hold') return;
    if (skewer.stage === 'burning') this.at(pose, 'out');
    else this.at(pose, 'whip', REACH.usual, { volume: 0.4 });
    if (skewer.stage === 'golden') this.at(pose, 'caught', REACH.steps, { volume: isMe ? 0.8 : 0.4 });
  }

  dispose() {
    this.torch.stop();
  }
}
