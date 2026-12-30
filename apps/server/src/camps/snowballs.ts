import {
  canThrow,
  hasSnow,
  LONGEST_THROW,
  mayHit,
  type Land,
  type Player,
  type Season,
  type Throw,
} from '@campfire/shared';

import type { Crowd, Member } from './crowd';
import { SLACK } from './slack';

/** Who has a snowball at a camp, and whom those hit that are in the air. */
export class Snowballs {
  constructor(
    private crowd: Crowd,
    private land: () => Land,
    private now: () => number,
    private season: () => Season,
  ) {}

  scoop(member: Member) {
    const { player } = member;
    if (player.snowball) return;
    const isFree = !player.fishing && !player.carries && !player.snack && player.pose.grounded;
    if (!isFree || !hasSnow(this.land(), this.season(), player.pose) || !member.snow.take(this.now())) {
      member.send({ type: 'snowball', id: player.id, on: false });
      return;
    }
    if (player.emote !== 'sit') player.emote = player.dance = null;
    player.snowball = true;
    this.crowd.broadcast({ type: 'snowball', id: player.id, on: true }, player.id);
  }

  throw(member: Member, { from, velocity }: Throw) {
    const { player } = member;
    if (!player.snowball) return;
    player.snowball = false;
    const ball = { from, velocity };
    if (!canThrow(ball, player.pose)) {
      this.crowd.broadcast({ type: 'snowball', id: player.id, on: false }, player.id);
      return;
    }
    const now = this.now();
    member.thrown = [...member.thrown.filter(({ at }) => now - at < LONGEST_THROW * 1000), { ball, at: now }];
    this.crowd.broadcast({ type: 'throw', id: player.id, ...ball }, player.id);
  }

  /** Who throws one sees best whom it hits. Here it only has to be possible. */
  splat(member: Member, to: string) {
    const other = this.crowd.get(to);
    if (!other || other === member || other.hidden || member.hidden) return;
    const now = this.now();
    const hit = member.thrown.find(({ ball, at }) => mayHit(ball, (now - at + SLACK) / 1000, other.player.pose));
    if (!hit) return;
    member.thrown = member.thrown.filter((one) => one !== hit);
    this.crowd.broadcast({ type: 'splat', id: member.player.id, to }, member.player.id);
  }

  /** Theirs is gone, as they need their paws for something else. */
  drop(player: Player) {
    if (!player.snowball) return;
    player.snowball = false;
    this.crowd.broadcast({ type: 'snowball', id: player.id, on: false }, player.id);
  }
}
