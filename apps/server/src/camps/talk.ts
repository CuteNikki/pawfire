import { ROLLS, type ClientEvent, type Player, type Roll, type ServerEvent } from '@campfire/shared';

import type { Crowd, Member } from './crowd';

/** What is said at a camp, and to whom: messages, whispers, dice, and who writes. */
export class Talk {
  constructor(
    private crowd: Crowd,
    private random: () => number,
  ) {}

  /** Whether a whisper gets to someone. One to someone unseen only does as an answer, or it would tell that they are here. */
  reaches(from: string, to: string) {
    const other = this.crowd.get(to);
    return other !== undefined && (!other.hidden || other.whispersTo.has(from));
  }

  say(
    { player: { id, name }, send, hidden, whispersTo }: Member,
    { text, to, action }: Extract<ClientEvent, { type: 'chat' }>,
  ) {
    if (to === undefined) {
      // They would give away that they are here
      if (hidden) return;
      this.crowd.broadcast({ type: 'chat', id, name, text, ...(action && { action }) });
      return;
    }
    const other = this.crowd.get(to);
    if (!other || to === id || !this.reaches(id, to)) return;
    if (hidden) whispersTo.add(to);
    for (const tell of [send, other.send]) tell({ type: 'chat', id, name, text, to });
  }

  roll({ id, name }: Player, of: Roll) {
    this.crowd.broadcast({ type: 'roll', id, name, of, side: 1 + Math.floor(this.random() * ROLLS[of]) });
  }

  startTyping(member: Member, to: string | undefined) {
    const { id } = member.player;
    if (member.hidden || to === id || (to !== undefined && !this.reaches(id, to))) return;
    member.typesTo = to === undefined ? 'everyone' : { id: to };
    this.tellTyping(member, true);
  }

  stopTyping(member: Member) {
    if (!member.typesTo) return;
    this.tellTyping(member, false);
    member.typesTo = null;
  }

  private tellTyping({ player: { id }, typesTo }: Member, on: boolean) {
    const event: ServerEvent = { type: 'typing', id, on };
    if (typesTo === 'everyone') this.crowd.broadcast(event, id);
    else if (typesTo) this.crowd.get(typesTo.id)?.send(event);
  }
}
