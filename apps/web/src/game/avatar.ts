import * as THREE from 'three';
import { CSS2DObject } from 'three/addons/renderers/CSS2DRenderer.js';

import {
  DOCK,
  FLOAT_DEPTH,
  floorHeight,
  isDeep,
  isInFire,
  isOverDock,
  WADE_DEPTH,
  type Dance,
  type Emote,
  type Look,
  type Player,
  type Pose,
  type ServerEvent,
} from '@campfire/shared';
import { splitMentions } from '@/mentions';

import { Cat } from './cat';
import { dangles } from './edge';
import { carries } from './floatie';
import { PLAYBACK_DELAY, RemoteMotion, type ServerClock } from './remote-motion';

const LABEL_HEIGHT = 1.42;
const BUBBLE_SECONDS = 6;
/** How much higher someone sits in a floatie than they swim, in metres. */
const SEAT_LIFT = 0.09;

/** How deep someone has to stand in the water to get more than their feet wet, and where they're out, in metres. */
const SOAKING = { in: 0.36, out: 0.03 };

/** Half the length of a cat that lies down. */
const REACH = 0.4;

/** Which way is up from the ground a cat is on, seen from the cat, or nothing if it's on top of something. */
function slopeAt({ x, y, z, yaw }: Pose) {
  // What there is to stand on is level, unlike the island itself
  if (y > floorHeight(x, z) + 0.05) return undefined;
  if (isOverDock(x, z)) {
    const toEdge = Math.min(x - DOCK.minX, DOCK.maxX - x, DOCK.maxZ - z);
    return toEdge > REACH ? new THREE.Vector3(0, 1, 0) : undefined;
  }
  const [ahead, side] = [
    new THREE.Vector2(Math.sin(yaw), Math.cos(yaw)),
    new THREE.Vector2(Math.cos(yaw), -Math.sin(yaw)),
  ];
  const climb = (way: THREE.Vector2) =>
    (floorHeight(x + way.x * REACH, z + way.y * REACH) - floorHeight(x - way.x * REACH, z - way.y * REACH)) /
    (2 * REACH);
  return new THREE.Vector3(-climb(side), 1, -climb(ahead)).normalize();
}

/** A cat with what floats above it: a name and what it just said. */
export class Avatar {
  readonly cat: Cat;
  private label = document.createElement('div');
  private tag = document.createElement('div');
  /** Room on the label for something to click on, which then shows instead of the name. */
  private slot = document.createElement('div');
  private bubble = document.createElement('div');
  /** The words apart from the bubble, as a cut off line would show in the bubble's padding. */
  private words = document.createElement('div');
  private labelObject: CSS2DObject;
  private bubbleTime = 0;
  private lift = 0;
  /** Whether it's in the water with its belly, on its feet or in a floatie, and hasn't come out yet. */
  private wading = false;
  /** Where it is now. */
  pose: Pose = { x: 0, y: 0, z: 0, yaw: 0, speed: 0, grounded: true };

  constructor(
    look: Look,
    readonly name = '',
  ) {
    this.cat = new Cat(look);
    this.label.className = 'player-label';
    this.bubble.className = 'player-bubble';
    this.bubble.hidden = true;
    this.words.className = 'player-bubble-text';
    this.bubble.append(this.words);
    this.label.append(this.bubble);
    if (name) {
      this.tag.className = 'player-name';
      this.tag.textContent = name;
      this.slot.hidden = true;
      this.slot.className = 'max-w-full';
      this.label.append(this.tag, this.slot);
    }
    this.labelObject = new CSS2DObject(this.label);
    this.labelObject.center.set(0.5, 1);
    this.labelObject.position.y = LABEL_HEIGHT;
    this.cat.root.add(this.labelObject);
  }

  /** Shows the name again, or makes room for something in its place. */
  makeRoom(needed: boolean) {
    this.tag.hidden = needed;
    this.slot.hidden = !needed;
    return needed ? this.slot : null;
  }

  /** `people` are those whose names stand out in it. */
  say(text: string, whispered: boolean, people: { name: string }[]) {
    this.words.replaceChildren(
      ...splitMentions(text, people).map((part) => {
        if (!part.mention) return part.text;
        const name = document.createElement('strong');
        name.textContent = part.text;
        return name;
      }),
    );
    this.bubble.classList.toggle('player-bubble-whisper', whispered);
    this.bubble.hidden = false;
    this.bubbleTime = BUBBLE_SECONDS;
    this.cat.talk(Math.min(3, 0.6 + text.length * 0.05));
  }

  place(pose: Pose) {
    this.pose = pose;
    this.cat.root.position.set(pose.x, pose.y, pose.z);
    this.cat.root.rotation.y = pose.yaw;
  }

  /** `time` is the server's clock, and `view` the way the camera looks from. */
  update(pose: Pose, seconds: number, time: number, view: number) {
    if (this.bubbleTime > 0) {
      this.bubbleTime -= seconds;
      if (this.bubbleTime <= 0) this.bubble.hidden = true;
    }
    this.place(pose);
    if (isInFire(pose)) this.cat.burn();
    // Once it is, it comes up a little now and then
    const low = pose.y < -WADE_DEPTH / 2 || this.cat.sinking !== null;
    const sinking = !pose.grounded && low && isDeep(pose.x, pose.z);
    const floating = this.cat.hasFloatie && pose.y <= -FLOAT_DEPTH && carries(pose.x, pose.z, FLOAT_DEPTH);
    const depth = isOverDock(pose.x, pose.z) ? 0 : -pose.y;
    this.wading = !sinking && (floating || depth > (this.wading ? SOAKING.out : SOAKING.in));
    // Sitting in it, it's the seat that floats
    this.lift +=
      ((floating && this.cat.currentEmote === 'sit' ? SEAT_LIFT : 0) - this.lift) * (1 - Math.exp(-8 * seconds));
    this.cat.root.position.y += this.lift;
    const dangling = this.cat.currentEmote === 'sit' && dangles(pose, pose.yaw);
    this.cat.update(
      {
        ...pose,
        ground: dangling ? undefined : slopeAt(pose),
        dangling,
        sinking,
        wading: this.wading,
        floating,
        time,
        view,
      },
      seconds,
    );
  }

  dispose() {
    this.labelObject.removeFromParent();
    this.label.remove();
    this.cat.dispose();
  }
}

/** Another player. */
export class RemoteAvatar extends Avatar {
  readonly motion: RemoteMotion;
  private pending: { emote: Emote | null; dance: Dance | null; to: string | null; at: number } | null = null;

  constructor(player: Player) {
    super(player.look, player.name);
    this.motion = new RemoteMotion(player.pose);
    this.place(player.pose);
    this.cat.setFloatie(player.floatie);
    if (player.emote) this.cat.play(player.emote, player.dance);
  }

  /** Emotes wait as long as positions do, or a player would sit down before they arrive. */
  playLater({ emote, dance, to }: Extract<ServerEvent, { type: 'emote' }>, now: number) {
    this.pending = { emote, dance, to: to ?? null, at: now + PLAYBACK_DELAY + 50 };
  }

  show(clock: ServerClock, now: number, seconds: number, view: number) {
    const pose = this.motion.at(clock.playbackTime(now));
    if (pose.speed > 0.1 || !pose.grounded) this.cat.stopLooping();
    if (this.pending && now >= this.pending.at) {
      if (this.pending.emote) this.cat.play(this.pending.emote, this.pending.dance, this.pending.to);
      else this.cat.stopLooping();
      this.pending = null;
    }
    this.update(pose, seconds, clock.time(now), view);
  }
}
