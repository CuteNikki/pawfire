import {
  DistanceBudget,
  floorHeight,
  isDeep,
  isLasting,
  isReachable,
  MAX_PLAYERS,
  shoreNear,
  SPAWN,
  TOUCH_REACH,
  type ClientEvent,
  type Dance,
  type Player,
  type Pose,
  type ServerEvent,
  type Touch,
} from '@campfire/shared';

import { RateLimit } from './rate-limit';

interface Member {
  player: Player;
  send: (event: ServerEvent) => void;
  distance: DistanceBudget;
  chats: RateLimit;
  emotes: RateLimit;
  moved: boolean;
}

/** Whether someone who went under comes back on the beach, which is the only way to get far at once. */
function isWashedAshore(from: Pose, to: Pose) {
  if (!isDeep(from.x, from.z) || from.y > 0) return false;
  const shore = shoreNear(from.x, from.z);
  // They may have drifted a little since they were last heard of
  return Math.hypot(to.x - shore.x, to.z - shore.z) < 3;
}

/** One island and the players on it. */
export class Camp {
  private members = new Map<string, Member>();

  /** `now` is a clock in ms, which tests replace. */
  constructor(private now: () => number = () => performance.now()) {}

  get size() {
    return this.members.size;
  }

  get isFull() {
    return this.members.size >= MAX_PLAYERS;
  }

  join(id: string, event: Extract<ClientEvent, { type: 'join' }>, send: Member['send']) {
    const pose = event.at && isReachable(event.at.x, event.at.y, event.at.z) ? event.at : this.spawnPose();
    const player: Player = { id, name: event.name, look: event.look, pose, emote: null, dance: null, floatie: false };
    const now = this.now();

    this.broadcast({ type: 'joined', player });
    this.members.set(id, {
      player,
      send,
      distance: new DistanceBudget(now),
      chats: new RateLimit(5, 5000, now),
      emotes: new RateLimit(8, 3000, now),
      moved: false,
    });
    send({
      type: 'welcome',
      time: this.time,
      you: id,
      players: [...this.members.values()].map((member) => member.player),
    });
  }

  leave(id: string) {
    if (this.members.delete(id)) this.broadcast({ type: 'left', id });
  }

  handle(id: string, event: Exclude<ClientEvent, { type: 'join' }>) {
    const member = this.members.get(id);
    if (!member) return;
    const { player } = member;

    switch (event.type) {
      case 'move': {
        const { pose } = event;
        const distance = Math.hypot(pose.x - player.pose.x, pose.z - player.pose.z);
        const isAllowed = isReachable(pose.x, pose.y, pose.z);
        if (!isAllowed || !(isWashedAshore(player.pose, pose) || member.distance.spend(distance, this.now()))) {
          member.send({ type: 'correct', pose: player.pose });
          return;
        }
        player.pose = pose;
        if (distance > 0 || !pose.grounded) player.emote = player.dance = null;
        member.moved = true;
        return;
      }
      case 'emote':
        if (!member.emotes.take(this.now())) return;
        player.emote = isLasting(event.emote) ? event.emote : null;
        player.dance = event.emote === 'dance' ? this.dance(event.seed ?? 0) : null;
        this.broadcast({ type: 'emote', id, emote: event.emote, dance: player.dance }, player.dance ? undefined : id);
        return;
      case 'floatie':
        if (!member.emotes.take(this.now())) return;
        player.floatie = event.on;
        this.broadcast({ type: 'floatie', id, on: event.on }, id);
        return;
      case 'touch':
        if (member.emotes.take(this.now())) this.touch(player, event.touch, event.to);
        return;
      case 'chat':
        if (!member.chats.take(this.now())) return;
        this.say(member, event.text, event.to);
    }
  }

  /** Tells everyone who moved since the last time. */
  sendMoves() {
    const moves: [string, Pose][] = [];
    for (const [id, member] of this.members) {
      if (!member.moved) continue;
      member.moved = false;
      moves.push([id, member.player.pose]);
    }
    if (moves.length) this.broadcast({ type: 'moves', time: this.time, moves });
  }

  private say({ player: { id, name }, send }: Member, text: string, to: string | undefined) {
    if (to === undefined) {
      this.broadcast({ type: 'chat', id, name, text });
      return;
    }
    const other = this.members.get(to);
    if (!other || to === id) return;
    for (const tell of [send, other.send]) tell({ type: 'chat', id, name, text, to });
  }

  private touch(player: Player, touch: Touch, to: string) {
    const other = this.members.get(to)?.player;
    if (!other || other === player) return;
    const [a, b] = [player.pose, other.pose];
    if (Math.hypot(a.x - b.x, a.y - b.y, a.z - b.z) > TOUCH_REACH) return;
    if (touch === 'pat') {
      player.emote = player.dance = null;
      this.broadcast({ type: 'emote', id: player.id, emote: 'pat', dance: null, to }, player.id);
      return;
    }
    // Nobody gets hugged who doesn't want to be
    if (other.emote !== 'openArms') return;
    const dance = { seed: this.time, since: this.time };
    for (const [one, two] of [
      [player, other],
      [other, player],
    ] as const) {
      one.emote = one.dance = null;
      this.broadcast({ type: 'emote', id: one.id, emote: 'hug', dance, to: two.id });
    }
  }

  private get time() {
    return Math.round(this.now());
  }

  /** The dance with this number: the one someone is already dancing, or a new one. */
  private dance(seed: number): Dance {
    for (const { player } of this.members.values()) if (player.dance?.seed === seed) return player.dance;
    return { seed, since: this.time };
  }

  private broadcast(event: ServerEvent, except?: string) {
    for (const [id, member] of this.members) {
      if (id !== except) member.send(event);
    }
  }

  /** Spots around the spawn point, so players who join together don't stand inside each other. */
  private spawnPose(): Pose {
    const angle = this.members.size * 2.4;
    const distance = this.members.size === 0 ? 0 : 1.6;
    const x = SPAWN.x + Math.cos(angle) * distance;
    const z = SPAWN.z + Math.sin(angle) * distance;
    // Facing the fire
    return { x, y: floorHeight(x, z), z, yaw: Math.PI, speed: 0, grounded: true };
  }
}
