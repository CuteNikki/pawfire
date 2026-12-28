import * as THREE from 'three';

import {
  FLOAT_DEPTH,
  hasRoofAbove,
  isInFire,
  nameOf,
  planksOver,
  PLAYER_HEIGHT,
  seenFrom,
  stageOf,
  STEP_HEIGHT,
  surfaceAt,
  WADE_DEPTH,
  type Dance,
  type Emote,
  type Look,
  type Player,
  type Pose,
  type ServerEvent,
  type Stage,
} from '@campfire/shared';
import { splitMentions } from '@/mentions';
import type { Heard } from '@/voice/sound';

import { Bubbles, readingTime } from './bubbles';
import { Cat } from './cat';
import { CHOSEN } from './chosen';
import { FAR_AWAY } from './detail';
import { dangles } from './edge';
import { Angler } from './fishing';
import { carries } from './floatie';
import { fireNear, land } from './here';
import { Label } from './labels';
import { Lamp } from './lamp';
import { MicrophoneMeter } from './microphone';
import { isInPuddle } from './puddles';
import { RemoteMotion, type ServerClock } from './remote-motion';
import { SETTLED } from './settled';
import { Skewer } from './skewer';
import { Thrower } from './snow';
import { POURS } from './weather';

const LABEL_HEIGHT = 1.42;
/** How long the mouth still moves after a voice was heard, in seconds. */
const MOUTH_SECONDS = 0.15;
/** How long it shows what someone caught, in seconds. */
const CATCH_SECONDS = 3.4;
/** What they think of what comes off the fire. */
const VERDICTS: Record<Stage, string> = {
  raw: 'Still raw...',
  warm: 'Nice and warm',
  golden: 'Just right!',
  dark: 'A bit too dark',
  burning: 'Burnt to a crisp',
};
/** How much higher someone sits in a floatie than they swim, in metres. */
const SEAT_LIFT = 0.09;

/** Half the length of a cat that lies down. */
const REACH = 0.4;

/** From where on names get paler, and where they're gone, in metres from the player. */
const NAMES = { usual: { gone: 17, pales: 4 }, crowded: { gone: 11, pales: 3 } } as const;
/** From where on nobody reads what someone says. */
const BUBBLES_END = 26;
/** In how many steps names get paler, as the browser draws them again for each. */
const PALER = 12;
/** Whoever has their feet this high isn't going under anymore, in metres. */
const OUT_OF_WATER = 0.15;
/**
 * Someone in a floatie ducks for planks this close, in metres, for their ears and hat to fit too, but only so `deep`
 * that they still see where they're going.
 */
const DUCK = { margin: 0.5, ears: 0.2, deep: 0.36 };
/** What's higher than that is a step rather than a slope, in metres, and how quickly it's taken. */
const STEPS = { least: 0.05, slope: 1.3, most: STEP_HEIGHT + 0.1, speed: 14 };
/** How far shadows can fall into the picture from outside of it: those of fires and lamps are long at night. */
const AWAY = 14;
/** How many seconds may pass until someone moves again: out of the picture, and further away than `far` metres. */
const UPDATES = { unseen: 1 / 8, far: 22, slow: 1 / 24 };

/** Which way is up from the ground a cat is on, seen from the cat, or nothing if it's on top of something. */
function slopeAt({ x, y, z, yaw }: Pose) {
  // What there is to stand on is level, unlike the island itself
  const deck = land.deckAt(x, z);
  const isOnDeck = deck !== null && y > land.terrainHeight(x, z) + 0.05;
  if (y > land.floorHeight(x, z, y + STEP_HEIGHT) + 0.05) return undefined;
  if (deck && isOnDeck) {
    const { along, across } = seenFrom(deck, deck.rotation, { x, z });
    const toEdge = Math.min(deck.half - Math.abs(across), deck.length - along);
    if (toEdge < REACH) return undefined;
  }
  const [ahead, side] = [
    new THREE.Vector2(Math.sin(yaw), Math.cos(yaw)),
    new THREE.Vector2(Math.cos(yaw), -Math.sin(yaw)),
  ];
  const heightAt = (atX: number, atZ: number) => land.floorHeight(atX, atZ, y + STEP_HEIGHT);
  const climb = (way: THREE.Vector2) =>
    (heightAt(x + way.x * REACH, z + way.y * REACH) - heightAt(x - way.x * REACH, z - way.y * REACH)) / (2 * REACH);
  return new THREE.Vector3(-climb(side), 1, -climb(ahead)).normalize();
}

/** Slower than this is standing, or staying where one is in the air, in metres a second. */
const STILL = 0.1;
/** Whether someone moves, which ends whatever they do that goes on until then. `rise` is how fast they go up. */
export const movesOn = ({ speed, grounded }: Pick<Pose, 'speed' | 'grounded'>, rise: number) =>
  speed > STILL || (!grounded && Math.abs(rise) > STILL);

/** A cat with what floats above it: a name and what it just said. */
export class Avatar {
  readonly cat: Cat;
  readonly angler: Angler;
  readonly lamp: Lamp;
  readonly skewer: Skewer;
  readonly thrower: Thrower;
  readonly label = new Label(document.createElement('div'));
  /** The name, or what's in its place, with the microphone beside it. */
  private named = document.createElement('div');
  private tag = document.createElement('div');
  /** Room on the label for something to click on, which then shows instead of the name. */
  private slot = document.createElement('div');
  private microphone = new MicrophoneMeter();
  /** What's special about what they just caught, for the player's own. */
  news: string | null = null;
  private bubbles: Bubbles;
  /** How much of the name there is to see, from 0 to 1. */
  private nameShown = 1;
  private lift = 0;
  /** How far it's still below where its feet are, after a step up, in metres, and above it after one down. */
  private behind = 0;
  /** From 0 to 1, how much it ducks to get under planks. */
  private ducked = 0;
  /** Whether they are to be heard right now. */
  private talks = false;
  /** Where it is now. */
  pose: Pose = { x: 0, y: 0, z: 0, yaw: 0, speed: 0, grounded: true };

  constructor(
    look: Look,
    readonly name = '',
    fineness = 1,
  ) {
    this.cat = new Cat(look, fineness);
    this.angler = new Angler(this.cat, (caught) => {
      const words = [
        `${nameOf(caught)}! ${caught.size} cm`,
        ...(this.news ? [document.createElement('br'), this.news] : []),
      ];
      this.tell(words, CATCH_SECONDS);
    });
    this.lamp = new Lamp(this.cat, look);
    this.skewer = new Skewer(this.cat);
    this.thrower = new Thrower(this.cat);
    const { element } = this.label;
    element.className = 'player-label';
    if (name) {
      this.tag.className = 'player-name';
      this.tag.textContent = name;
      this.slot.hidden = true;
      this.slot.className = 'max-w-full';
      this.named.className = 'player-named';
      this.named.append(this.tag, this.slot, this.microphone.element);
      element.append(this.named);
    } else element.append(this.microphone.element);
    this.bubbles = new Bubbles(name ? this.named : this.microphone.element);
    this.cat.root.add(this.label);
  }

  setLook(look: Look) {
    this.cat.setLook(look);
    this.lamp.setLook(look);
  }

  /** Shows the name again, or makes room for something in its place. */
  makeRoom(needed: boolean) {
    this.tag.hidden = needed;
    this.slot.hidden = !needed;
    return needed ? this.slot : null;
  }

  /** Shows a remark in a bubble for a few seconds, for everyone. */
  tell(words: (string | Node)[], seconds: number) {
    this.bubbles.tell(words, seconds);
  }

  /** Tells the player, and nobody else, that something doesn't work. */
  warn(text: string, seconds: number) {
    this.bubbles.tell([text], seconds, 'warning');
  }

  /** What is on their stick now, how that came about, and with whom. `now` is the server's clock. */
  serve({ snack, how }: Extract<ServerEvent, { type: 'snack' }>, other: Avatar | null, now: number) {
    if (how === 'cook') this.angler.stop();
    if (snack && how === 'get' && other) this.skewer.get(snack, other.skewer);
    else if (snack) this.skewer.take(snack);
    else if (how === 'give' && other) this.skewer.give(other.skewer);
    else if (how === 'eat') this.skewer.eat();
    else this.skewer.stop();
    // Nobody has to be asked anymore
    if (how === 'give') this.bubbles.hush();
    if (snack && how === 'take') this.tell([VERDICTS[stageOf(snack, now)]], CATCH_SECONDS);
  }

  /** `people` are those whose names stand out in it. */
  say(text: string, whispered: boolean, people: { name: string }[]) {
    const words = splitMentions(text, people).map((part) => {
      if (!part.mention) return part.text;
      const name = document.createElement('strong');
      name.textContent = part.text;
      return name;
    });
    this.bubbles.say(words, readingTime(text), whispered);
    this.cat.talk(Math.min(3, 0.6 + text.length * 0.05));
  }

  /** Shows three dots where their next message will be. */
  set isTyping(on: boolean) {
    this.bubbles.areTyping = on;
  }

  /** Without a name, there's still what they say and whether they talk. */
  set isNameless(nameless: boolean) {
    if (nameless === this.nameless) return;
    this.nameless = nameless;
    this.label.element.toggleAttribute('data-nameless', nameless);
  }
  private nameless = false;

  /** Shows that their microphone is on, or that it's off with null. */
  showVoice(heard: Heard | null) {
    this.talks = heard?.talks ?? false;
    this.microphone.show(heard);
  }

  /** Hides the names of those who are `away` metres from the player, and what they say from even further. */
  protected fadeLabel(away: number, crowded: boolean) {
    const { gone, pales } = NAMES[crowded && !this.talks ? 'crowded' : 'usual'];
    // Whoever can be heard has a name
    const until = this.talks ? Math.max(gone, CHOSEN.hearsUntil) : gone;
    const shown = Math.round(THREE.MathUtils.clamp((until - away) / pales, 0, 1) * PALER) / PALER;
    this.label.visible = shown > 0 || (this.bubbles.areShown && away < BUBBLES_END);
    if (shown === this.nameShown) return;
    this.nameShown = shown;
    this.named.style.opacity = String(shown);
  }

  place(pose: Pose) {
    this.pose = pose;
    this.cat.root.position.set(pose.x, pose.y + this.lift - this.behind, pose.z);
    this.cat.root.rotation.y = pose.yaw;
  }

  /** How far it goes down in its floatie to fit under a dock or a bridge, ears and all. */
  private duck(pose: Pose) {
    const planks = planksOver(land, pose, DUCK.margin);
    if (planks === null) return 0;
    const room = planks - pose.y - PLAYER_HEIGHT - DUCK.ears;
    return THREE.MathUtils.clamp(-room, 0, Math.min(DUCK.deep, pose.y - land.terrainHeight(pose.x, pose.z)));
  }

  /** Steps up and down take a moment, however quickly the feet are there. */
  private step(pose: Pose, seconds: number) {
    this.behind *= Math.exp(-STEPS.speed * seconds);
    const climbed = pose.y - this.pose.y;
    const slope = STEPS.least + pose.speed * STEPS.slope * seconds;
    if (!pose.grounded || (climbed < 0 && !this.pose.grounded)) return;
    if (Math.abs(climbed) > slope && Math.abs(climbed) < STEPS.most) this.behind += climbed;
  }

  /** `time` is the server's clock, `moment` when on it this was, and `view` the way the camera looks from. */
  update(pose: Pose, seconds: number, time: number, view: number, moment = time) {
    this.bubbles.update(seconds);
    if (this.talks) this.cat.talk(MOUTH_SECONDS);
    this.label.position.y = LABEL_HEIGHT + this.cat.taller;
    if (isInFire(land, pose) && fireNear(pose.x, pose.z).burns) this.cat.burn();
    // Once it is, it comes up a little now and then, but not out of the water
    const low = pose.y < (this.cat.sinking === null ? -WADE_DEPTH / 2 : OUT_OF_WATER);
    const sinking = !pose.grounded && low && land.isDeep(pose.x, pose.z, pose.y);
    const floating = this.cat.hasFloatie && pose.y <= -FLOAT_DEPTH && carries(pose.x, pose.z, FLOAT_DEPTH);
    // Swimming, all of it gets wet
    const depth = sinking || floating ? Infinity : Math.max(0, -pose.y, land.inSpring(pose));
    // Sitting in it, it's the seat that floats
    const seated = floating && this.cat.currentEmote === 'sit' ? SEAT_LIFT : 0;
    const deep = floating ? this.duck(pose) : 0;
    this.lift += (seated - deep - this.lift) * (1 - Math.exp(-8 * seconds));
    this.ducked += (deep / DUCK.deep - this.ducked) * (1 - Math.exp(-8 * seconds));
    this.step(pose, seconds);
    this.place(pose);
    const dangling = this.cat.currentEmote === 'sit' && dangles(pose, pose.yaw);
    this.cat.update(
      {
        ...pose,
        ground: dangling ? undefined : slopeAt(pose),
        above: depth > 0 ? null : pose.grounded ? 0 : pose.y - surfaceAt(land, pose.x, pose.z, pose.y, 0).height,
        dangling,
        sinking,
        depth,
        splashes: pose.grounded && isInPuddle(pose.x, pose.z),
        rain: SETTLED.rain.value < POURS ? 'none' : hasRoofAbove(land, pose) ? 'roof' : 'falls',
        floating,
        ducked: this.ducked,
        time,
        moment,
        view,
      },
      seconds,
    );
  }

  dispose() {
    this.angler.dispose();
    this.lamp.dispose();
    this.skewer.dispose();
    this.thrower.dispose();
    this.cat.dispose();
  }
}

/** Another player. */
export class RemoteAvatar extends Avatar {
  readonly motion: RemoteMotion;
  readonly number: number;
  /** Whether they're far away behind the camera, where not even their shadow matters. */
  isAway = false;
  /** Seconds that passed since they last moved a limb. */
  private owed = 0;
  private pending: {
    emote: Emote | null;
    dance: Dance | null;
    to: string | null;
    seed: number | undefined;
    at: number;
  } | null = null;

  constructor(player: Player) {
    // It's drawn again right away if they're close
    super(player.look, player.name, FAR_AWAY);
    this.cat.setWho(player.id);
    this.motion = new RemoteMotion(player.pose);
    this.number = player.number;
    this.place(player.pose);
    this.cat.setFloatie(player.floatie);
    if (player.light) this.lamp.hold();
    if (player.fishing) this.angler.cast(player.fishing, true);
    if (player.carries) this.angler.carry(player.carries);
    if (player.snack) this.skewer.take(player.snack, true);
    if (player.snowball) this.thrower.have();
    if (player.emote) this.cat.play(player.emote, player.dance);
  }

  /** Emotes wait as long as positions do, or a player would sit down before they arrive. */
  playLater({ emote, dance, to, seed }: Extract<ServerEvent, { type: 'emote' }>, now: number) {
    this.pending = { emote, dance, to: to ?? null, seed, at: now + this.motion.delay + 50 };
  }

  /** `distance` is how far away the camera is, `away` the player, and `isSeen` whether they're in the picture. */
  show(
    clock: ServerClock,
    now: number,
    seconds: number,
    view: number,
    { distance, away, isSeen, crowded }: { distance: number; away: number; isSeen: boolean; crowded: boolean },
  ) {
    const pose = this.motion.at(clock.playbackTime(now));
    this.cat.setDistance(distance, crowded);
    this.isAway = !isSeen && distance > AWAY;
    this.fadeLabel(away, crowded);
    this.owed += seconds;
    // From far away nobody sees every little move, but where they are matters
    const every = !isSeen ? UPDATES.unseen : distance > UPDATES.far ? UPDATES.slow : 0;
    const { root } = this.cat;
    if (this.owed < every && !this.pending) {
      const { x, y, z } = this.pose;
      root.rests = pose.x === x && pose.y === y && pose.z === z && pose.yaw === this.pose.yaw;
      this.place(pose);
      return;
    }
    root.rests = false;
    const passed = this.owed;
    this.owed = 0;
    if (movesOn(pose, passed ? (pose.y - this.pose.y) / passed : 0)) this.cat.stopLooping();
    if (this.pending && now >= this.pending.at) {
      const { emote, dance, to, seed } = this.pending;
      if (emote) this.cat.play(emote, dance, to, seed);
      else this.cat.stopLooping();
      this.pending = null;
    }
    this.update(pose, passed, clock.time(now), view, this.motion.moment);
  }
}
