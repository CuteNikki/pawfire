import type { DistanceBudget, Player, ServerEvent, Throw } from '@campfire/shared';

import type { Ping } from '../ping';
import type { RateLimit } from '../rate-limit';

export interface Member {
  player: Player;
  /** Their account, as far as it was known when they came. */
  account: string | null;
  /** The id that their browser made up for itself. */
  browser: string | null;
  /** Whether they can change what the camp is like. */
  mayChange: boolean;
  /** Whether nobody sees them, and whether they fly, for those who look after the game. */
  hidden: boolean;
  flies: boolean;
  /** Whom they whispered to while nobody saw them, by their ids. */
  whispersTo: Set<string>;
  /** Who sees that they are writing: everyone, or the one with that id. */
  typesTo: 'everyone' | { id: string } | null;
  send: (event: ServerEvent) => void;
  ping: Ping | null;
  distance: DistanceBudget;
  chats: RateLimit;
  typing: RateLimit;
  emotes: RateLimit;
  looks: RateLimit;
  /** In which turn they joined, and in which one they last moved. */
  since: number;
  movedAt: number;
  /** In which turn they last heard where someone else is. */
  heard: Map<string, number>;
  /** When the next fish bites, and until when one hangs on the line. */
  line: { bites: number; until: number | null } | null;
  /** To whom they offer what's on their stick, and until when. */
  offer: { to: string; until: number } | null;
  /** Whom they open their arms for. */
  opensFor: string | null;
  /** Whom they went up to for a hug, who may be on their way to them for the same, and until when that counts. */
  hugs: { to: string; until: number } | null;
  /** Their snowballs that may still be in the air, and since when. */
  thrown: { ball: Throw; at: number }[];
  snow: RateLimit;
  /** When their game last said anything, if it's one that keeps doing so. */
  heardAt: number | null;
  /** Whether they doze because of that, and not because their game said so. */
  isAway: boolean;
}

/** From where on the numbers are of those nobody sees, or a missing one would tell. They fit into one byte, and there's never room for as many as this. */
const UNSEEN = 200;

/** Everyone at a camp, by their ids. */
export class Crowd extends Map<string, Member> {
  isHidden(id: string) {
    return this.get(id)?.hidden === true;
  }

  /** Tells everyone, or only those concerned about someone whom nobody sees. */
  broadcast(event: ServerEvent, except?: string) {
    const about = 'id' in event ? event.id : null;
    const isSecret = about !== null && this.isHidden(about);
    for (const [id, member] of this) {
      if (id !== except && (!isSecret || id === about)) member.send(event);
    }
  }

  /** The lowest one that nobody has. */
  freeNumber(hidden: boolean) {
    const taken = new Set([...this.values()].map(({ player }) => player.number));
    let number = hidden ? UNSEEN : 0;
    while (taken.has(number)) number++;
    return number;
  }
}
