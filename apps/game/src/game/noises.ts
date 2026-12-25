import { FLOAT_DEPTH, type Pose } from '@campfire/shared';
import { heardFrom } from '@/sound/hearing';
import type { SoundName } from '@/sound/recipes';
import { sounds, type HowToPlay } from '@/sound/sounds';
import type { Ears } from '@/voice/hearing';

import type { Avatar } from './avatar';
import { SINKING, splashing } from './cat-poses';
import { feltAt } from './ground';
import { land } from './here';

/** From how far away sounds can be heard, in metres: of steps, of whatever else someone does, and of a big splash. */
const REACH = { steps: 13, usual: 18, splash: 28, torch: 7 };
/** How loud someone's own steps are next to those of others, as they hear them all the time. */
const OWN = 0.75;
/** Someone runs this fast, in m/s. */
const RUNNING = 6.4;
/** Feet further down than this are in the water, in metres. */
const IN_WATER = 0.05;
/** Someone with a floatie who is this close to how far it lets them in, in metres, is swimming. */
const AFLOAT = 0.06;
/** Steps in a puddle are lighter than those of someone who wades. */
const PUDDLE = { volume: 0.7, pitch: 1.25 };
/** Someone jumps into one: a splash, but of much less water than the sea has. */
const JUMPED = { volume: 0.45, harder: 0.3, pitch: 1.4 };
/** Someone slower than this in the water isn't getting anywhere, in m/s. */
const DRIFTING = 0.4;
/**
 * How often paws pull through the water, however fast someone swims, and how often they beat it and bubbles come up for
 * those who go under, in seconds.
 */
const EVERY = { stroke: 0.85, struggle: 0.24, gurgle: 0.55 };
/** When someone chews after the last bite, in seconds after that. */
const CHEWS = [0.72, 1.08, 1.5] as const;
/** When the rod swings forwards and when the bobber hits the water, in seconds after the cast began. */
const CAST = { whip: 0.3, lands: 0.95 };
/** Things smaller than this sound like the bobber, and those larger than the other one make a big splash. */
const SIZES = { plop: 0.4, splash: 0.75 };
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

type Place = Pick<Pose, 'x' | 'y' | 'z'>;

/** What someone was doing a moment ago. */
interface Before {
  emote: Avatar['cat']['currentEmote'];
  phase: Avatar['angler']['phase'];
  time: number;
  nibbles: number;
  shaking: boolean;
  burning: boolean;
  /** What they do with food on a stick, how many bites they took, and whether it's on fire. */
  meal: Avatar['skewer']['phase'];
  bites: number;
  charred: boolean;
  floatie: boolean;
  afloat: boolean;
  lit: boolean;
  /** How fast their bell swings, whether that's getting faster, and how long until it can ring again, in seconds. */
  bell: number;
  rises: boolean;
  silent: number;
  /** How often their paw came down on someone's head. */
  pats: number;
  /** How long until the next splash, in seconds. */
  next: number;
}

/** How loud someone is for how fast they are. */
const effort = ({ speed }: Pose) => 0.4 + 0.6 * Math.min(1, speed / RUNNING);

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
    if (y < -IN_WATER && land.terrainHeight(x, z) < 0) {
      // Those with a floatie don't reach the ground
      if (!this.before.get(id)?.afloat) this.at(pose, 'wade', REACH.usual, { volume: effort(pose) });
      return;
    }
    // Nothing comes off cloth, such as what's in a tent and what it's made of
    const ground = feltAt(x, y, z) ?? 'tentFloor';
    const volume = effort(pose) * extra * (isMe ? OWN : 1);
    if (ground === 'puddle') {
      this.at(pose, 'wade', REACH.steps, { ...PUDDLE, volume: volume * PUDDLE.volume });
      return;
    }
    this.at(pose, ground, REACH.steps, { volume });
  }

  jump(pose: Pose, isMe: boolean) {
    this.at(pose, 'jump', REACH.steps, { volume: isMe ? OWN : 1 });
  }

  /** Back on the ground, up to 1 for the hardest landing. */
  land(pose: Pose, strength: number, id: string, isMe: boolean) {
    if (pose.y < -IN_WATER && land.terrainHeight(pose.x, pose.z) < 0) return;
    if (feltAt(pose.x, pose.y, pose.z) === 'puddle')
      this.at(pose, 'splash', REACH.usual, { volume: JUMPED.volume + JUMPED.harder * strength, pitch: JUMPED.pitch });
    this.at(pose, 'landing', REACH.usual, { volume: 0.25 + 0.75 * strength, pitch: 1.15 - 0.3 * strength });
    this.step(pose, id, isMe, 1.2);
    if (this.before.get(id)?.bell) this.at(pose, 'bell', REACH.steps, { volume: strength });
  }

  /** Plants that someone walks through, up to 1 for bushes. */
  brush(pose: Pose, amount: number) {
    this.at(pose, 'rustle', REACH.steps, { volume: amount * (0.35 + 0.65 * Math.min(1, pose.speed / RUNNING)) });
  }

  /** Something falls into the water, as big as `size`, where 1 is a cat. */
  plop(x: number, z: number, size: number) {
    const name = size > SIZES.splash ? 'splash' : size > SIZES.plop ? 'plop' : 'bobber';
    this.at({ x, y: 0, z }, name, REACH.splash, { volume: 0.4 + 0.6 * size });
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
      const { cat, angler, lamp, skewer, pose } = avatar;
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
        charred: skewer.isBurning,
        floatie: cat.hasFloatie,
        afloat: isAfloat(avatar),
        lit: lamp.glow > 0,
        bell: cat.bellSpeed,
        rises: false,
        silent: 0,
        pats: cat.pats?.count ?? 0,
        next: 0,
      };
      const last = this.before.get(id);
      this.before.set(id, now);
      if (!last) continue;
      now.next = last.next - seconds;
      if (now.afloat && pose.speed > DRIFTING)
        this.again(now, EVERY.stroke, () => this.at(pose, 'swim', REACH.usual, { volume: effort(pose) }));
      this.ring(avatar, last, now, seconds);
      this.fish(avatar, last, now, avatar === me);
      this.cook(avatar, last, now, avatar === me);
      if (now.shaking && !last.shaking) this.at(pose, 'shake', REACH.usual, SHAKES[cat.soaked ?? 'all']);
      if (now.burning && !last.burning) this.at(pose, 'flare');
      if (now.floatie !== last.floatie) this.at(pose, 'floatie');
      if (now.lit !== last.lit) this.at(pose, now.lit ? lamp.kind : 'out');
      if (now.emote && now.emote !== last.emote && now.emote !== 'pat')
        this.at(pose, 'clothes', REACH.steps, { volume: now.emote === 'hug' ? 1 : 0.5 });
      if (cat.pats && now.pats !== last.pats) this.at(cat.headTop(), cat.pats.how, REACH.steps);
      this.sink(pose, cat.sinking, now);
    }
    this.torch.set(torch.volume * 0.4, torch.side);
  }

  /** Does something every few seconds, with the first time right away. */
  private again(now: Before, every: number, run: () => void) {
    if (now.next > 0) return;
    now.next = every * (0.85 + Math.random() * 0.3);
    run();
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

  private sink({ x, y, z }: Pose, sinking: number | null, now: Before) {
    if (sinking === null) return;
    if (sinking > SINKING.down) this.again(now, EVERY.gurgle, () => this.at({ x, y, z }, 'gurgle'));
    else if (splashing(sinking) > 0.2) this.again(now, EVERY.struggle, () => this.at({ x, y, z }, 'struggle'));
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
    if (now.bites > last.bites) {
      this.at(pose, skewer.isCrisp ? 'crunch' : 'munch', REACH.steps);
      if (skewer.isEaten) for (const after of CHEWS) this.at(pose, 'chew', REACH.steps, { after });
    }
    if (now.charred && !last.charred) this.at(pose, 'flare', REACH.usual, { volume: 0.45, pitch: 1.3 });
    if (now.meal === last.meal) return;
    if (now.meal === 'roast') this.at(pose, 'clothes', REACH.steps, { volume: 0.7 });
    if (last.meal !== 'roast' || now.meal !== 'hold') return;
    if (skewer.stage === 'burning') this.at(pose, 'out');
    else this.at(pose, 'whip', REACH.usual, { volume: 0.4 });
    if (skewer.stage === 'golden') this.at(pose, 'caught', REACH.steps, { volume: isMe ? 0.8 : 0.4 });
  }

  dispose() {
    this.torch.stop();
  }
}
