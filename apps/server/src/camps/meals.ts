import {
  COOK_REACH,
  isEdible,
  OFFER_TIME,
  type Food,
  type Land,
  type Player,
  type ServerEvent,
  type Snack,
} from '@campfire/shared';

import type { Crowd, Member } from './crowd';
import type { Fires } from './fires';
import { SLACK } from './slack';
import type { Snowballs } from './snowballs';

/** How far someone can be to hand them something, in metres. */
const GIVE_REACH = 3.2;

/** What everyone at a camp has on their stick or in their paws, and gives to others. */
export class Meals {
  constructor(
    private crowd: Crowd,
    private land: () => Land,
    private now: () => number,
    private fires: Fires,
    private snowballs: Snowballs,
  ) {}

  cook(player: Player, food: Food | 'catch') {
    const { x, z } = player.pose;
    const fire = this.land().fireNear(x, z);
    const near = Math.hypot(x - fire.x, z - fire.z) < COOK_REACH && this.fires.burns(this.land().fires.indexOf(fire));
    const what = food === 'catch' ? player.carries : food;
    if (!near || !player.pose.grounded || player.fishing || player.snack || !what) return;
    // Something else on the rod would be in the way
    if (player.carries && (food !== 'catch' || !isEdible(player.carries))) return;
    if (player.emote !== 'sit') player.emote = player.dance = null;
    player.carries = null;
    this.snowballs.drop(player);
    this.serve(player, { food: what, since: Math.round(this.now()), taken: null }, 'cook');
  }

  /** What they cook comes off the fire. */
  takeOff(player: Player) {
    const { snack } = player;
    if (snack && snack.taken === null) this.serve(player, { ...snack, taken: Math.round(this.now()) }, 'take');
  }

  /** Nobody gets anything put into their paws: they have to take it. */
  offer(member: Member, to: string) {
    const other = this.crowd.get(to);
    if (!other || other.hidden || member.hidden || !this.canHand(member.player, other.player)) return;
    member.offer = { to, until: this.now() + OFFER_TIME };
    for (const { send } of [member, other]) send({ type: 'offer', id: member.player.id, to });
  }

  accept(player: Player, from: string) {
    const giver = this.crowd.get(from);
    if (giver?.offer?.to !== player.id || this.now() > giver.offer.until + SLACK) return;
    if (giver.hidden || this.crowd.isHidden(player.id)) return;
    const { snack } = giver.player;
    if (!snack || !this.canHand(giver.player, player)) return;
    this.snowballs.drop(player);
    this.serve(giver.player, null, 'give', player.id);
    this.serve(player, snack, 'get', from);
  }

  /** Whether one has something ready on a stick, and the other is close and has their paws free. */
  private canHand(giver: Player, other: Player) {
    if (other === giver || !giver.snack || giver.snack.taken === null) return false;
    if (other.snack || other.fishing || other.carries) return false;
    const [a, b] = [giver.pose, other.pose];
    return Math.hypot(a.x - b.x, a.y - b.y, a.z - b.z) <= GIVE_REACH;
  }

  eat(player: Player) {
    if (player.snack && player.snack.taken !== null) this.serve(player, null, 'eat');
  }

  private serve(
    player: Player,
    snack: Snack | null,
    how: Extract<ServerEvent, { type: 'snack' }>['how'],
    other?: string,
  ) {
    player.snack = snack;
    // What they offered isn't there anymore
    const member = this.crowd.get(player.id);
    if (member) member.offer = null;
    this.crowd.broadcast({ type: 'snack', id: player.id, snack, how, ...(other && { other }) });
  }
}
