import type { Camp } from '../camps/camp';
import type { Whom } from './moderation-store';

export interface Line {
  text: string;
  /** Which one of all it is, to put them in order. */
  number: number;
}
/** What someone wrote last to each of those they whispered to, and to everyone, which is null. */
export type Lines = Map<string | null, Line[]>;

/** Someone who was at a camp a moment ago. */
export interface Left {
  player: string;
  camp: Camp;
  lines: Lines;
  /** Their account or browser, if either is known. */
  who: string | null;
  whom: Whom;
  address: string | null;
  /** The numbers of the last lines before they came and before they left. They could read those in between. */
  from: number;
  until: number;
  /** When they left. */
  at: number;
}

/** How long someone can still be reported after they left, in ms. The privacy policy says it, so change it there as well. */
export const KEPT = 3 * 60_000;
/** How many lines of all who left are kept until then, where everyone counts like one more, and how many are left once there were more. */
export const MOST_KEPT = 10_000;
const ROOM = 9000;

/** Those who left the same camp and were at the same address. */
interface Group {
  camp: Camp;
  address: string;
  many: number;
  /** The last one is at the end. */
  all: Left[];
}

const sizeOf = ({ lines }: Left) => lines.values().reduce((sum, { length }) => sum + length, 1);
const fullest = <Of>(sizes: Map<Of, number>) => [...sizes].reduce((most, one) => (one[1] > most[1] ? one : most));

/** Those who left a while ago, for them to be reported. If it's too much, whoever filled it has the least of it left. */
export class Kept {
  private groups = new Map<Camp, Map<string, Group>>();
  /** How many lines there are of all of them, and everyone counts like one. */
  many = 0;

  add(one: Left) {
    const { camp } = one;
    // Without an address, nobody knows who belongs together
    const address = one.address ?? one.player;
    const there = this.groups.get(camp) ?? new Map<string, Group>();
    const group = there.get(address) ?? { camp, address, many: 0, all: [] };
    this.groups.set(camp, there.set(address, group));
    group.all.push(one);
    group.many += sizeOf(one);
    this.many += sizeOf(one);
    if (this.many > MOST_KEPT) this.makeRoom();
  }

  /** Neither a camp nor an address gets to push out what others wrote. */
  private makeRoom() {
    const groups = this.groups
      .values()
      .flatMap((there) => there.values())
      .toArray();
    const atCamps = new Map<Camp, number>();
    const atAddresses = new Map<string, number>();
    const count = ({ camp, address }: Group, many: number) => {
      atCamps.set(camp, (atCamps.get(camp) ?? 0) + many);
      atAddresses.set(address, (atAddresses.get(address) ?? 0) + many);
    };
    for (const group of groups) count(group, group.many);
    while (this.many > ROOM) {
      const [[camp, atCamp], [address, atAddress]] = [fullest(atCamps), fullest(atAddresses)];
      const isFull = (one: Group) => (atCamp > atAddress ? one.camp === camp : one.address === address);
      const group = groups.reduce<Group | null>(
        (most, one) => (isFull(one) && one.many > (most?.many ?? 0) ? one : most),
        null,
      );
      const one = group?.all.shift();
      if (!group || !one) return;
      const many = sizeOf(one);
      group.many -= many;
      this.many -= many;
      count(group, -many);
    }
  }

  /** Forgets all but those for whom it's right to keep them. */
  private keepOnly(isRight: (one: Left) => boolean) {
    this.many = 0;
    for (const [camp, there] of this.groups) {
      for (const [address, group] of there) {
        group.all = group.all.filter(isRight);
        group.many = group.all.reduce((sum, one) => sum + sizeOf(one), 0);
        this.many += group.many;
        if (!group.all.length) there.delete(address);
      }
      if (!there.size) this.groups.delete(camp);
    }
  }

  /** For calling about once a second. */
  goOn(now: number) {
    this.keepOnly(({ at }) => now - at < KEPT);
  }

  forget(account: string) {
    this.keepOnly(({ who }) => who !== account);
  }

  /** Everyone who left a camp. */
  at(camp: Camp) {
    return [...(this.groups.get(camp)?.values() ?? [])].flatMap(({ all }) => all);
  }

  /** Whoever had this id last, which nobody else gets. */
  find(player: string) {
    for (const camp of this.groups.keys()) {
      const found = this.at(camp).findLast((one) => one.player === player);
      if (found) return found;
    }
    return undefined;
  }
}
