import { between, BITE_TIME, CAST_REACH, hasFish, pickCatch, type Land, type Point } from '@campfire/shared';

import type { Crowd, Member } from './crowd';
import { SLACK } from './slack';
import type { Snowballs } from './snowballs';

/** How long fish take to bite, in ms. */
const PATIENCE = [3500, 11_000] as const;

/** Who fishes at a camp: when something bites, and what it is. */
export class Fishing {
  constructor(
    private crowd: Crowd,
    private land: () => Land,
    private now: () => number,
    private random: () => number,
    private snowballs: Snowballs,
  ) {}

  /** Lets fish bite, and get away again. */
  letBite() {
    const now = this.now();
    for (const [id, { line }] of this.crowd) {
      if (!line) continue;
      if (line.until !== null && now > line.until + SLACK) {
        line.until = null;
        line.bites = now + between(this.random, ...PATIENCE);
      } else if (line.until === null && now >= line.bites) {
        line.until = now + BITE_TIME;
        this.crowd.broadcast({ type: 'bite', id });
      }
    }
  }

  cast(member: Member, at: Point) {
    const { player } = member;
    const { x, z } = player.pose;
    const isAllowed =
      player.pose.grounded &&
      !player.carries &&
      !player.snack &&
      hasFish(this.land(), at) &&
      Math.hypot(at.x - x, at.z - z) < CAST_REACH + 1;
    if (!isAllowed || !member.emotes.take(this.now())) {
      member.send({ type: 'fishing', id: player.id, at: null });
      return;
    }
    if (player.emote !== 'sit') player.emote = player.dance = null;
    this.snowballs.drop(player);
    player.fishing = at;
    member.line = { bites: this.now() + between(this.random, ...PATIENCE), until: null };
    this.crowd.broadcast({ type: 'fishing', id: player.id, at }, player.id);
  }

  reel(member: Member) {
    const { line, player } = member;
    if (!line) {
      // They still see one, and would never get rid of it
      member.send({ type: 'fishing', id: player.id, at: null });
      return;
    }
    member.line = player.fishing = null;
    const caught = line.until !== null && this.now() <= line.until + SLACK ? pickCatch(this.random) : null;
    player.carries = caught;
    this.crowd.broadcast({ type: 'catch', id: player.id, catch: caught });
  }

  release({ player }: Member, at: Point) {
    const { x, z } = player.pose;
    if (!player.carries || Math.hypot(at.x - x, at.z - z) > CAST_REACH + 1) return;
    player.carries = null;
    this.crowd.broadcast({ type: 'release', id: player.id, at }, player.id);
  }

  /** Their line is gone, as they do something else now. */
  drop(member: Member) {
    const { player } = member;
    if (!member.line) return;
    member.line = player.fishing = null;
    this.crowd.broadcast({ type: 'fishing', id: player.id, at: null }, player.id);
  }
}
