import * as THREE from 'three';

import { CATCH_INFO, isLying, type Dance, type Emote, type Lightning } from '@campfire/shared';

import type { Avatar } from './avatar';
import type { Cat } from './cat';
import { PROUD } from './fishing';
import { chanceOf, seedOf } from './rounds';
import { DONE } from './skewer';

/** What someone feels because of what happens around them. */
export type Feeling =
  'curious' | 'glad' | 'delighted' | 'thrilled' | 'amused' | 'hopeful' | 'hungry' | 'worried' | 'sorry' | 'startled';

/** What has someone's attention. */
export interface Notice {
  feeling: Feeling;
  /** Where that is, in the world. */
  at: THREE.Vector3;
  /** From 0 to 1, how hard it is to sit still. */
  joy: number;
  /** For how long it has, in seconds. */
  time: number;
  /** A number for what it is, to react to it in the same way on every screen. */
  about: number;
}

/** Something that others look up for. */
interface Sight {
  feeling: Feeling;
  joy?: number;
  /** What matters more goes first. */
  weight: number;
  /** From how far away it's noticed, in metres. */
  far: number;
  /** For how long it's interesting, in seconds. */
  lasts: number;
}

const SIGHTS = {
  /** They caught something. */
  rare: { feeling: 'thrilled', joy: 1, weight: 9, far: 14, lasts: 4.2 },
  fish: { feeling: 'delighted', joy: 0.75, weight: 8, far: 10, lasts: 3.4 },
  boot: { feeling: 'amused', joy: 0.3, weight: 8, far: 10, lasts: 3.4 },
  /** Something is on their line. */
  tugs: { feeling: 'hopeful', weight: 5, far: 8, lasts: 6 },
  missed: { feeling: 'sorry', weight: 5, far: 7, lasts: 2.4 },
  /** Their tail burns, they go under, or their food burns. */
  hurt: { feeling: 'worried', weight: 9, far: 9, lasts: 3.4 },
  sinks: { feeling: 'worried', weight: 9, far: 16, lasts: 6 },
  chars: { feeling: 'worried', weight: 4, far: 5, lasts: 2.6 },
  /** A snowball got them. */
  pelted: { feeling: 'amused', joy: 0.25, weight: 6, far: 10, lasts: 2.2 },
  cries: { feeling: 'sorry', weight: 6, far: 7, lasts: 4 },
  waves: { feeling: 'glad', weight: 5, far: 10, lasts: 2.6 },
  cheers: { feeling: 'glad', joy: 0.5, weight: 4, far: 8, lasts: 2.6 },
  laughs: { feeling: 'amused', weight: 4, far: 7, lasts: 2.6 },
  loves: { feeling: 'glad', weight: 3, far: 6, lasts: 2.4 },
  dances: { feeling: 'glad', weight: 2, far: 8, lasts: 3.6 },
  talks: { feeling: 'curious', weight: 3, far: 7, lasts: 5 },
  /** They come close. */
  comes: { feeling: 'glad', weight: 1, far: 3, lasts: 1.8 },
} as const satisfies Record<string, Sight>;
type SightName = keyof typeof SIGHTS;

const EMOTES: Partial<Record<Emote, SightName>> = {
  wave: 'waves',
  cheer: 'cheers',
  laugh: 'laughs',
  cry: 'cries',
  kiss: 'loves',
  love: 'loves',
  hug: 'loves',
  dance: 'dances',
};

/** What goes on for longer is worth another look after a while, in seconds. */
const AGAIN = [9, 20] as const;
/** Nobody notices right away, or at the same time as the others, in seconds. */
const DELAY = [0.08, 0.45] as const;
/** How much sooner or later than usual someone has seen enough. */
const LASTS = [0.85, 1.15] as const;
/** Whoever was this far away is greeted again, in metres. */
const GONE = 9;
/** What's this much higher or lower is out of sight, in metres. */
const LEVEL = 3.5;
/** How long two of them look at each other after one gave something to the other, in seconds. */
const THANKS = 1.5;
/** Lightning this close makes them jump, from 0 to 1, for so long, in seconds. */
const STARTLING = { far: 0.3, lasts: 1.8, late: 600, away: 60, high: 12 };

/** How it goes for this one depends on who and what it is about, so it's the same on every screen. */
const pick = ([min, max]: readonly [number, number], ...about: string[]) => min + chanceOf(...about) * (max - min);

/** For how long someone looks at a dance, in seconds, with what it takes to notice. */
const longOf = (id: string, who: string) =>
  pick(DELAY, id, who, 'dances') + SIGHTS.dances.lasts * pick(LASTS, id, who, 'dances', 'lasts');

/** As much of an avatar as others take notice of. */
export type Person = Pick<Avatar, 'cat' | 'angler' | 'skewer' | 'pose'> & { isAway?: boolean };

/** What there is to see about someone, if there's something. */
export function sightOf({ cat, angler, skewer }: Person): SightName | null {
  if (cat.isBurning) return 'hurt';
  if (cat.sinking !== null) return 'sinks';
  if (cat.isPelted) return 'pelted';
  const { phase, caught, time } = angler;
  if (phase === 'carry' && caught && time < PROUD) {
    if (caught.kind === 'boot') return 'boot';
    return CATCH_INFO[caught.kind].rare ? 'rare' : 'fish';
  }
  if (phase === 'bite' || phase === 'pull' || (phase === 'reel' && caught)) return 'tugs';
  if (phase === 'reel') return 'missed';
  if (skewer.phase === 'roast' && skewer.stage === 'burning') return 'chars';
  const seen = cat.currentEmote && EMOTES[cat.currentEmote];
  if (seen) return seen;
  return cat.isTalking ? 'talks' : null;
}

/** Whether someone has an eye for others right now. */
function isOpen({ cat, angler, skewer }: Person) {
  const { currentEmote: emote } = cat;
  if (emote && (emote === 'sleep' || (emote !== 'sit' && !isLying(emote)))) return false;
  if (cat.sinking !== null || cat.isBurning) return false;
  if (skewer.phase === 'eat' && skewer.time < DONE) return false;
  return angler.phase === null || angler.phase === 'wait' || angler.phase === 'carry';
}

const headOf = (cat: Cat, to = new THREE.Vector3()) => to.setFromMatrixPosition(cat.joint('head'));

/** What one of them has on their mind. */
interface Mind {
  /** What they look at, and for how much longer. It only starts once they noticed. */
  watches: { key: string; name: SightName; who: string; delay: number; left: number; time: number } | null;
  /** What they have seen enough of, and until when. */
  bored: Map<string, number>;
  /** Who is close already. */
  met: Set<string>;
  /** For how long there has been something between them and one other. */
  between: { feeling: Feeling; time: number } | null;
}

/** Lets everyone take notice of what others around them do: they look, and are happy or sorry along with them. */
export class Awareness {
  private time = 0;
  /** The server's clock, in seconds: dances are looked at now and then by that, at the same times on every screen. */
  private now = 0;
  private minds = new Map<string, Mind>();
  /** What there is to see about everyone, and how many things that were by now. */
  private sights = new Map<string, { name: SightName | null; count: number }>();
  private offers: { from: string; to: string; until: number; since: number }[] = [];
  private startled: { turn: number; since: number } | null = null;

  /** Someone offers another what's on their stick, for so many seconds. */
  offer(from: string, to: string, seconds: number) {
    this.offers = this.offers.filter((one) => one.from !== from);
    this.offers.push({ from, to, since: this.time, until: this.time + seconds });
  }

  /** Lightning struck. */
  flash({ far, turn, ago }: Pick<Lightning, 'far' | 'turn' | 'ago'>) {
    if (far < STARTLING.far && ago < STARTLING.late) this.startled = { turn, since: this.time };
  }

  /** For how long someone has been looking at a dance this time, in seconds, which may be longer than they do. */
  private intoDance(id: string, who: string, { since }: Dance) {
    return THREE.MathUtils.euclideanModulo(this.now - since / 1000, longOf(id, who) + pick(AGAIN, id, who, 'dances'));
  }

  /** `now` is the server's clock in ms, and `boards` is where those who play look, while nothing else happens. */
  update(
    seconds: number,
    now: number,
    people: ReadonlyMap<string, Person>,
    boards: (id: string) => THREE.Vector3 | null = () => null,
  ) {
    this.time += seconds;
    this.now = now / 1000;
    for (const id of this.minds.keys()) {
      if (people.has(id)) continue;
      this.minds.delete(id);
      this.sights.delete(id);
    }
    this.offers = this.offers.filter(
      ({ from, until }) => this.time < until && people.get(from)?.skewer.phase === 'hold',
    );
    if (this.startled && this.time - this.startled.since > STARTLING.lasts) this.startled = null;
    for (const [id, person] of people) {
      const name = sightOf(person);
      const known = this.sights.get(id);
      if (!known) this.sights.set(id, { name, count: 0 });
      else if (known.name !== name) Object.assign(known, { name, count: known.count + 1 });
    }
    for (const [id, person] of people) {
      person.cat.notice = person.isAway
        ? null
        : (this.think(id, person, people, seconds) ?? this.ponder(boards(id), person));
    }
  }

  /** Whoever plays looks at the board. */
  private ponder(at: THREE.Vector3 | null, person: Person): Notice | null {
    return at && isOpen(person) ? { feeling: 'curious', at, joy: 0, time: this.now, about: 0 } : null;
  }

  private think(id: string, person: Person, people: ReadonlyMap<string, Person>, seconds: number): Notice | null {
    let mind = this.minds.get(id);
    if (!mind) this.minds.set(id, (mind = { watches: null, bored: new Map(), met: new Set(), between: null }));
    const between = this.between(id, person, people);
    if (between) {
      if (mind.between?.feeling !== between.feeling) mind.between = { feeling: between.feeling, time: 0 };
      mind.between.time += seconds;
      return { ...between, time: mind.between.time, about: 0 };
    }
    mind.between = null;
    if (!isOpen(person)) {
      mind.watches = null;
      return null;
    }
    const { startled } = this;
    if (startled) {
      const at = headOf(person.cat);
      at.x += Math.sin(startled.turn) * STARTLING.away;
      at.z += Math.cos(startled.turn) * STARTLING.away;
      at.y += STARTLING.high;
      return { feeling: 'startled', at, joy: 0, time: this.time - startled.since, about: startled.turn };
    }
    this.lookAround(id, person, people, mind);
    return this.watch(id, mind, people, seconds);
  }

  /** What there is between someone and who they share their food with. */
  private between(id: string, { cat, skewer }: Person, people: ReadonlyMap<string, Person>) {
    const { bond, phase, time } = skewer;
    const other = bond && [...people.values()].find((one) => one.cat === bond.cat);
    if (other && bond.gave) {
      const theirs = other.skewer;
      const isTheirs = theirs.bond?.cat === cat;
      const at = headOf(other.cat);
      if (phase === 'give') return { feeling: 'glad', at, joy: 0 } as const;
      // Do they like it?
      if (!phase && isTheirs && theirs.phase === 'hold' && theirs.time < THANKS)
        return { feeling: 'glad', at, joy: 0 } as const;
      if (!phase && isTheirs && theirs.phase === 'eat') {
        if (theirs.time < DONE) return { feeling: 'hopeful', at, joy: 0 } as const;
        if (theirs.stage === 'golden') return { feeling: 'delighted', at, joy: 0.5 } as const;
        return { feeling: theirs.stage === 'warm' ? 'glad' : 'sorry', at, joy: 0 } as const;
      }
    } else if (other) {
      if (phase === 'get') return { feeling: 'hungry', at: other.skewer.at.clone(), joy: 0 } as const;
      if (phase === 'hold' && time < THANKS) return { feeling: 'delighted', at: headOf(other.cat), joy: 0.6 } as const;
      if (phase === 'eat' && time > DONE) return { feeling: 'glad', at: headOf(other.cat), joy: 0 } as const;
    }
    for (const { from, to, since } of this.offers) {
      const [giver, taker] = [people.get(from), people.get(to)];
      if (!giver || !taker) continue;
      if (to === id && !phase) return { feeling: 'hungry', at: giver.skewer.at.clone(), joy: 0.4 } as const;
      if (from === id && this.time - since < THANKS * 2)
        return { feeling: 'glad', at: headOf(taker.cat), joy: 0 } as const;
    }
    return null;
  }

  /** Finds what matters most, and starts to look there if that's something else than now. */
  private lookAround(id: string, { cat }: Person, people: ReadonlyMap<string, Person>, mind: Mind) {
    const { x, y, z } = cat.root.position;
    let best: { key: string; name: SightName; who: string } | null = null;
    let most = mind.watches ? SIGHTS[mind.watches.name].weight : 0;
    for (const [who, other] of people) {
      if (who === id) continue;
      const { position } = other.cat.root;
      const away = Math.hypot(position.x - x, position.z - z);
      if (away > GONE) mind.met.delete(who);
      if (Math.abs(position.y - y) > LEVEL) continue;
      const sight = this.sights.get(who);
      const isClose = away < SIGHTS.comes.far;
      // Whoever sits there already doesn't have to be greeted
      if (isClose && !other.pose.speed) mind.met.add(who);
      const isNew = isClose && !mind.met.has(who);
      const name = sight?.name ?? (isNew ? 'comes' : null);
      if (!name || !sight) continue;
      const { weight, far } = SIGHTS[name];
      const key = name === 'comes' ? `${who} comes` : `${who} ${sight.count}`;
      if (away > far || key === mind.watches?.key || (mind.bored.get(key) ?? 0) > this.time) continue;
      const { dance } = other.cat;
      if (name === 'dances' && dance && this.intoDance(id, who, dance) >= longOf(id, who)) continue;
      // Of two that matter as much, the one that's closer
      const matters = weight + 0.9 * (1 - away / far);
      if (matters <= most || (mind.watches && weight <= SIGHTS[mind.watches.name].weight)) continue;
      most = matters;
      best = { key, name, who };
    }
    if (!best) return;
    // Whoever looks there already sees at once what comes next
    const delay = mind.watches?.who === best.who ? 0 : pick(DELAY, id, best.who, best.name);
    const left = SIGHTS[best.name].lasts * pick(LASTS, id, best.who, best.name, 'lasts');
    const dance = best.name === 'dances' && people.get(best.who)?.cat.dance;
    if (!dance) {
      mind.watches = { ...best, delay, left, time: 0 };
      return;
    }
    // Whoever came later sees the rest of it
    const seen = this.intoDance(id, best.who, dance) - pick(DELAY, id, best.who, best.name);
    const time = Math.max(0, seen);
    mind.watches = { ...best, delay: Math.max(0, -seen), left: left - time, time };
  }

  private watch(id: string, mind: Mind, people: ReadonlyMap<string, Person>, seconds: number): Notice | null {
    const { watches } = mind;
    const other = watches && people.get(watches.who);
    if (!watches || !other) {
      mind.watches = null;
      return null;
    }
    if ((watches.delay -= seconds) > 0) return null;
    watches.time += seconds;
    if ((watches.left -= seconds) <= 0) {
      for (const [key, until] of mind.bored) if (until < this.time) mind.bored.delete(key);
      if (watches.name !== 'dances')
        mind.bored.set(watches.key, this.time + pick(AGAIN, id, watches.who, watches.name));
      mind.met.add(watches.who);
      mind.watches = null;
      return null;
    }
    const sight: Sight = SIGHTS[watches.name];
    const { angler } = other;
    // The fish on the line, where it's pulling, or whoever it is
    const at = angler.carried?.clone() ?? (angler.phase === 'bite' ? angler.spot.clone() : null) ?? headOf(other.cat);
    return {
      feeling: sight.feeling,
      joy: sight.joy ?? 0,
      at,
      time: watches.time,
      // Dances have a number that everyone knows, also those who came later
      about: seedOf(watches.who, other.cat.dance?.seed ?? other.cat.count),
    };
  }
}
