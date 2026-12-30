import {
  BANS,
  CLOSE_AGAIN,
  CLOSE_BANNED,
  CLOSE_KICKED,
  isBan,
  isNameOf,
  outranks,
  type Ban,
  type Bar,
  type Bars,
  type Because,
  type CampEdit,
  type ClientEvent,
  type Look,
  type MeasureAsked,
  type MeasureResult,
  type ModerationAnswer,
  type PickGameModeratorResult,
  type Playing,
  type ReportResult,
  type Role,
  type ServerEvent,
} from '@campfire/shared';

import type { Ids, Visitor } from '../accounts/accounts';
import { publicOnly } from '../address';
import type { Camp } from '../camps/camp';
import { PassingBlocks, type Traces } from '../friends/passing-blocks';
import { Kept, KEPT, MOST_OF_ACCOUNT, MOST_OF_ADDRESS, placeOf, sizeOf, type Line, type Lines } from './kept';
import { isGuest, type Deed, type ModerationStore, type Taken, type Whom } from './moderation-store';

/** Someone who plays, or wants to. */
export interface Person extends Omit<Traces, 'account'> {
  visitor: Visitor | null;
  name: string;
  look: Look;
}
/** Someone in the menu that the game opens with, who can write to friends and their party there. */
export interface Waiting extends Person {
  send: (event: ServerEvent) => void;
  close: (code: number, reason: string) => void;
}
export interface Presence extends Waiting {
  camp: Camp;
}

interface Visit extends Presence {
  /** For a report to show it. */
  lines: Lines;
  /** The number of the last line before they came, which they couldn't read. */
  from: number;
  /** Their account was deleted, so nothing is kept of them. */
  isDeleted: boolean;
  /** When they last heard why nobody got something of theirs, or -Infinity. */
  toldWhyAt: number;
}

/** What someone hears in the chat when there is no room for what they write. Every game shows it like that, also older ones. */
const TOO_MUCH = {
  guest: 'Too many messages come from your network right now. Try again in a few minutes, or sign in.',
  account: 'You wrote too many messages. Try again in a few minutes.',
};
/** What someone gets by itself who writes a hateful word, and by whom that is for the others. Every game knows the reason. */
const AUTOMATIC = {
  measure: 'chat',
  reason: 'other',
  note: "a word that isn't allowed here",
  by: 'Automatic',
} as const;
/**
 * How many of these bans are on at once for the guests at one address. When there would be more, the oldest one ends: that's somebody who
 * keeps coming back with another browser, and hardly ever with one from before.
 */
const MOST_AUTOMATIC = 20;
/** How often they hear it at most, in ms. */
const TELLS = 5000;

const HOUR = 60 * 60_000;
/** How often what's long over is deleted, in ms. */
const CLEAN = HOUR;
/** How much of what someone wrote a report has, of what everyone could read and of whispers. */
const LINES = 12;
/** With how many whispers of someone are remembered, which is more than anyone talks to. */
const WHISPERED = 100;
/** How long until someone can report the same person again, in ms. No longer than anything else is remembered of whoever left. */
const REPORTED = KEPT;
/**
 * How many people the guests at one address can report in that time. With another browser each time they could bury every other report. A
 * whole class that reports the same one doesn't need more.
 */
const MOST_REPORTS = 5;
/** How long to wait before asking the database again, after it wasn't there, in ms. */
const AGAIN = 10_000;
/** Coming back to where someone was unseen within this long, in ms, is still the same visit. */
const SAME_VISIT = 10 * 60_000;

const tracesOf = ({ player, visitor, browser, address }: Person): Traces => ({
  player,
  account: visitor?.id ?? null,
  browser,
  address,
});
/** What someone is known by once they've left. */
const whomOf = ({ visitor, browser, name, look }: Person): Whom => ({
  discordId: visitor?.discordId ?? null,
  steamId: visitor?.steamId ?? null,
  browser: visitor ? null : browser,
  name,
  look,
});
const whoIs = ({ visitor, browser }: Person) => visitor?.id ?? browser;
/** Whether both are the same at Discord or at Steam. */
const isSame = (one: Ids, other: Ids | null) =>
  other !== null &&
  ((one.discordId !== null && one.discordId === other.discordId) ||
    (one.steamId !== null && one.steamId === other.steamId));
/** What bans are found by. */
const marksOf = ({ discordId, steamId }: Ids, browser: string | null) => [
  ...(discordId === null ? [] : [`discord ${discordId}`]),
  ...(steamId === null ? [] : [`steam ${steamId}`]),
  ...(browser === null ? [] : [`browser ${browser}`]),
];
const NOBODY: Ids = { discordId: null, steamId: null };
/** Until when, which can be forever. */
const lasts = ({ until }: Taken) => until?.getTime() ?? Infinity;
const barOf = ({ reason, note, until }: Taken): Bar => ({ reason, note, until: until?.getTime() ?? null });

/** Looks after the whole game: who can't play, talk or write, who does something about it, and what gets reported. */
export class Moderation {
  /** By their ids at the camps. */
  private visits = new Map<string, Visit>();
  /** The same for those in the menu. */
  private waiting = new Map<string, Waiting>();
  /** The bans that are on, by their ids. The game can't wait for the database, so all of them are here. */
  private bans = new Map<string, Taken>();
  /** The ids of those with that in them, see `marksOf`, as everyone's have to be looked at whenever someone writes. */
  private marked = new Map<string, Set<string>>();
  /** What else tells banned players apart, by the ids of their bans. Addresses are never written down. */
  private passing: PassingBlocks;
  /** From where the automatic bans came that are on, by their ids. */
  private automatic = new Map<string, string>();
  /** The same the other way around, the last one at the end. Only one from each place is in the list that moderators see. */
  private places = new Map<string, { all: Set<string>; inList: string }>();
  /** When someone was last reported, by who did and who it was. */
  private reported = new Map<string, number>();
  /** When guests reported someone, by their addresses. */
  private reports = new Map<string, number[]>();
  /** Those who left a while ago or can't be seen anymore. */
  private left = new Kept();
  /** How many lines there were. */
  private said = 0;
  /** When to load the bans, or null once that's done. */
  private loadAt: number | null = 0;
  private cleanAt = 0;
  /** Hears when an account has to be given other passes for the voice chat. */
  onVoice: (account: string) => void = () => {};
  /** Hears when a player may be unseen or listen that way from now on, or not anymore. */
  onUnseen: (player: string) => void = () => {};
  /** Hears of reports about what someone says in the voice chat, for that to be kept: whom it's about, and who it's from. */
  onVoiceReport: (report: string, about: Presence, from: Presence) => void = () => {};
  /** The reports about voices that someone looks into, by their accounts. Only then can they listen without being seen. */
  private listening = new Map<string, string>();

  constructor(
    private store: ModerationStore,
    private developers: ReadonlySet<string>,
    private now: () => number = Date.now,
  ) {
    this.passing = new PassingBlocks(now);
  }

  private async load() {
    this.loadAt = Infinity;
    try {
      const bans = await this.store.bans();
      for (const ban of bans) this.keepBan(ban);
      this.loadAt = null;
      // Those who were faster than the database
      for (const one of this.everyone) this.check(one);
    } catch (error) {
      console.error('Loading the bans:', error);
      this.loadAt = this.now() + AGAIN;
    }
  }

  /** For calling about once a second: ends what's over. */
  goOn() {
    const now = this.now();
    if (this.loadAt !== null && now >= this.loadAt) void this.load();
    if (now >= this.cleanAt) {
      this.cleanAt = now + CLEAN;
      this.store.clean().catch((error: unknown) => console.error('Deleting what is long over:', error));
    }
    for (const ban of this.bans.values()) if (ban.until && ban.until.getTime() <= now) this.runOut(ban);
    for (const [who, at] of this.reported) if (now - at > REPORTED) this.reported.delete(who);
    for (const address of this.reports.keys()) this.recentReports(address);
    for (const [who, at] of this.unseen) if (now - at > SAME_VISIT) this.unseen.delete(who);
    this.left.goOn(now);
  }

  private keepBan(ban: Taken) {
    this.bans.set(ban.id, ban);
    for (const mark of marksOf(ban, ban.browser))
      this.marked.set(mark, (this.marked.get(mark) ?? new Set()).add(ban.id));
  }

  private dropBan(ban: Taken) {
    this.bans.delete(ban.id);
    for (const mark of marksOf(ban, ban.browser)) {
      const those = this.marked.get(mark);
      those?.delete(ban.id);
      if (!those?.size) this.marked.delete(mark);
    }
    this.passing.clear(ban.id);
    const place = this.automatic.get(ban.id);
    this.automatic.delete(ban.id);
    const from = place === undefined ? undefined : this.places.get(place);
    from?.all.delete(ban.id);
    if (place !== undefined && !from?.all.size) this.places.delete(place);
  }

  private isAbout(ban: Taken, who: Person) {
    if (isSame(ban, who.visitor)) return true;
    // They may well have been at the same place as whom they banned
    if (who.visitor?.role) return false;
    if (ban.browser !== null && ban.browser === who.browser) return true;
    return this.passing.has(ban.id, tracesOf(who));
  }

  /** What keeps someone from something, if anything does: what lasts the longest. */
  private banOf(who: Person, kind: Ban) {
    const marked = marksOf(who.visitor ?? NOBODY, who.browser).flatMap((mark) => [...(this.marked.get(mark) ?? [])]);
    return [...new Set([...marked, ...this.passing.blockersOf(tracesOf(who))])]
      .flatMap((id) => this.bans.get(id) ?? [])
      .filter((ban) => ban.measure === kind && lasts(ban) > this.now() && this.isAbout(ban, who))
      .reduce<Taken | null>((longest, ban) => (longest && lasts(longest) >= lasts(ban) ? longest : ban), null);
  }

  private barsOf(who: Person) {
    const bars: Bars = {};
    for (const kind of BANS) {
      const ban = this.banOf(who, kind);
      if (ban) bars[kind] = barOf(ban);
    }
    return bars;
  }

  /**
   * What else to tell someone by who is banned. Where they are only counts if a person banned them: others may well be there too, such as
   * at a school, and nobody has looked at an automatic one.
   */
  private remember(ban: Taken, who: Person) {
    const address = typeof ban.tried === 'string' ? null : who.address;
    this.passing.add(ban.id, { ...tracesOf(who), address, name: who.name, look: who.look }, this.here);
  }

  /** Whether someone can play. If not, they hear why. */
  letsIn(who: Person, send: (event: ServerEvent) => void) {
    const ban = this.banOf(who, 'game');
    if (!ban) return true;
    // They may try again as a guest, or from somewhere else
    this.remember(ban, who);
    send({ type: 'measure', measure: 'game', lifted: false, ...barOf(ban) });
    return false;
  }

  /** Whether it takes knowing someone's account to tell if they can play. */
  isInDoubt(who: Person) {
    return who.visitor === null && this.banOf(who, 'game') !== null;
  }

  mayTalk(who: Person) {
    return this.banOf(who, 'voice') === null;
  }

  /** The same for an account, wherever it plays. */
  mayAccountTalk(account: string) {
    const visit = this.visits.values().find(({ visitor }) => visitor?.id === account);
    return !visit || this.mayTalk(visit);
  }

  /** Whether someone is at a camp, and it's clear who they are. */
  isHere(player: string) {
    return this.visits.has(player);
  }

  /** Whether someone left a camp a moment ago, for those who lost the connection. */
  hasLeft(player: string, camp: Camp) {
    return this.left.find(player)?.camp === camp;
  }

  /** Whether someone at a camp or in the menu can write. */
  mayWrite(player: string) {
    const one = this.visits.get(player) ?? this.waiting.get(player);
    return !one || this.banOf(one, 'chat') === null;
  }

  /** Tells someone that they can't write. For what games don't say themselves. */
  tellSilenced(player: string) {
    const me = this.visits.get(player);
    const ban = me && this.banOf(me, 'chat');
    if (!ban || this.now() - me.toldWhyAt < TELLS) return;
    me.toldWhyAt = this.now();
    me.send({ type: 'measure', measure: 'chat', lifted: false, ...barOf(ban) });
  }

  /** At the camps and in the menu. */
  private get everyone(): Waiting[] {
    return [...this.visits.values(), ...this.waiting.values()];
  }

  private get here() {
    return [...this.visits.values()].map(tracesOf);
  }

  /**
   * Someone connected Discord or Steam to their account. As in the database, what's on for one of them is for both from now on, and that
   * may be news to where they are right now.
   */
  connect({ id, discordId, steamId }: Ids & { id: string }) {
    const ids = { discordId, steamId };
    this.fillIn(ids);
    for (const one of this.playing(id)) {
      if (one.visitor) one.visitor = { ...one.visitor, ...ids };
      this.check(one);
    }
  }

  /** Bans of whom one of these IDs is known are for both of them. */
  private fillIn(ids: Ids) {
    for (const ban of this.bans.values()) {
      if (!isSame(ban, ids)) continue;
      const { discordId, steamId } = ban;
      this.keepBan({ ...ban, discordId: discordId ?? ids.discordId, steamId: steamId ?? ids.steamId });
    }
  }

  /** Everyone with that account, at a camp or in the menu. */
  playing(account: string): (Waiting & { camp?: Camp })[] {
    return this.everyone.filter(({ visitor }) => visitor?.id === account);
  }

  /** When someone was last unseen at a camp, by their account and the camp. */
  private unseen = new Map<string, number>();

  /** One after the other, as the next change may belong to the last one. */
  private line: Promise<unknown> = Promise.resolve();

  /** Writes down what someone who looks after the game did. It counts either way. */
  private note(by: Visitor, deed: Omit<Deed, 'by'>) {
    this.line = this.line
      .then(() => this.nameOf(by))
      .then((name) => this.store.addDeed({ ...deed, by: { account: by.id, name } }))
      .catch((error: unknown) => console.error('Writing down what was done:', error));
  }

  /** Someone is unseen at a camp, `why` if that's to look into a report. */
  private noteUnseen(by: Visitor, { about }: Camp, why: { whom: Whom; note: string } | null = null) {
    const visit = `${by.id} ${about.code}`;
    const isNew = !this.unseen.has(visit);
    this.unseen.set(visit, this.now());
    if (why) this.note(by, { action: 'look-into', camp: about.name, ...why });
    else if (isNew) this.note(by, { action: 'unseen', camp: about.name });
  }

  /** A developer changed everyone's camp, which belongs to nobody. */
  noteEdits(player: string | null, edits: CampEdit[]) {
    const by = player === null ? null : this.visits.get(player)?.visitor;
    if (by?.role) this.note(by, { action: 'edit', edits });
  }

  async history(...asked: Parameters<ModerationStore['history']>) {
    // With what has just been done
    await this.line;
    return this.store.history(...asked);
  }

  /** Someone came to a camp. */
  enter(presence: Presence) {
    const visit: Visit = { ...presence, lines: new Map(), from: this.said, isDeleted: false, toldWhyAt: -Infinity };
    this.visits.set(visit.player, visit);
    if (!this.check(visit) || !visit.visitor?.role) return;
    visit.camp.setRole(visit.player, visit.visitor.role);
    if (visit.camp.isHidden(visit.player)) this.noteUnseen(visit.visitor, visit.camp);
    void this.store
      .countReports()
      .then((open) => visit.send({ type: 'reports', open, news: null }))
      .catch(cantTell);
  }

  /** Someone opened the menu, or changed there who they are. */
  wait(one: Waiting) {
    this.waiting.set(one.player, one);
    // Also without any, as they may know of one from before
    if (this.check(one)) one.send({ type: 'bars', bars: this.barsOf(one) });
  }

  /** Whether someone looks into what is said, so that they hear it without being seen. */
  listens(player: string) {
    const account = this.visits.get(player)?.visitor?.id;
    return account !== undefined && this.listening.has(account);
  }

  private listenFor(account: string, report: string | null) {
    const listened = this.listening.has(account);
    if (report !== null) this.listening.set(account, report);
    else this.listening.delete(account);
    if (listened === (report !== null)) return;
    for (const { visitor, player } of this.visits.values()) if (visitor?.id === account) this.onUnseen(player);
  }

  /** Someone who looks after the game goes to whom a report is about, without being seen. False if they aren't there. */
  async lookInto(player: string, id: string) {
    if (!this.roleOf(player)) return false;
    const report = await this.store.reported(id);
    const me = this.visits.get(player);
    const other = report && this.visitsOf(report.whom)[0];
    // Neither may be there anymore, and nobody looks into what is said about themselves
    if (!me?.visitor?.role || !other || other.visitor?.id === me.visitor.id) return false;
    this.noteUnseen(me.visitor, other.camp, { whom: report.whom, note: '' });
    this.keep(me);
    me.camp.haunt(player, { hidden: true });
    this.listenFor(me.visitor.id, report.reason === 'voice' ? id : null);
    this.goTo(me, other);
    return true;
  }

  private goTo(me: Visit, other: Visit) {
    if (other.camp === me.camp) {
      me.camp.putBeside(me.player, other.player);
      return;
    }
    if (me.visitor) this.heading.set(me.visitor.id, other.player);
    const { code, name } = other.camp.about;
    me.send({ type: 'follow', name: other.name, look: other.look, camp: { code, name } });
  }

  /** Someone leaves, whom the camp still has to know: they may be unseen there. */
  leave(player: string) {
    const visit = this.visits.get(player);
    if (visit) this.keep(visit);
    this.visits.delete(player);
    this.waiting.delete(player);
  }

  /**
   * Whoever is gone can still be reported for a while, so that nobody gets out of it by coming back, and can report what they read
   * themselves once they are back. It's the same for those who can't be seen from now on, as nobody may notice a difference. Those who
   * already couldn't be are long gone for everyone.
   */
  private keep(visit: Visit) {
    const { player, camp, lines, from } = visit;
    if (visit.isDeleted || camp.isHidden(player)) return;
    const [who, whom] = [whoIs(visit), whomOf(visit)];
    const place = placeOf(tracesOf(visit));
    this.left.add({ player, camp, lines, place, who, whom, from, until: this.said, at: this.now() });
    visit.lines = new Map();
  }

  /** An account is deleted, and with it what was written with it. */
  forget(account: string) {
    this.left.forget(account);
    for (const visit of this.visits.values()) if (visit.visitor?.id === account) visit.isDeleted = true;
  }

  /** Sends someone away who can't play, and tells the others what they can't do. */
  private check(visit: Waiting) {
    if (!this.letsIn(visit, visit.send)) {
      visit.close(CLOSE_BANNED, 'They are banned');
      return false;
    }
    const bars = this.barsOf(visit);
    if (Object.keys(bars).length) visit.send({ type: 'bars', bars });
    return true;
  }

  /**
   * Remembers what someone wrote, for a while. Only for what got to others, and apart for each of them: with lines that nobody has read, or
   * whispers to an account of their own, they could have something else forgotten that they are reported for.
   */
  hear(player: string, text: string, to: string | null) {
    const { lines, camp } = this.visits.get(player) ?? {};
    // They also hear themselves where nobody else is
    if (!lines || !camp || (to === null && camp.size < 2)) return;
    const before = lines.get(to) ?? [];
    // Whom they wrote to last is at the end
    lines.delete(to);
    lines.set(to, [...before, { text, number: ++this.said }].slice(-LINES));
    const oldest = lines.keys().find((one) => one !== null);
    if (lines.size > WHISPERED && oldest !== undefined) lines.delete(oldest);
  }

  /**
   * Whether there's room for what someone at a camp writes, which nobody gets otherwise. Without that, they could write or come back so
   * often that something bad they wrote is forgotten before anyone reports it.
   */
  hasRoomFor(player: string) {
    const me = this.visits.get(player);
    if (!me) return false;
    const place = placeOf(tracesOf(me));
    const { many } = this.left.of(place);
    // They are only there once, and what they write there pushes out nothing of before
    if (me.visitor) return many < MOST_OF_ACCOUNT;
    const here = this.visits
      .values()
      .reduce((sum, one) => sum + (placeOf(tracesOf(one)) === place ? sizeOf(one.lines) : 0), 0);
    return here + many < MOST_OF_ADDRESS;
  }

  /** Tells someone that there is no room for what they just wrote. */
  tellFull(player: string) {
    const me = this.visits.get(player);
    if (!me || this.now() - me.toldWhyAt < TELLS) return;
    me.toldWhyAt = this.now();
    me.send({ type: 'announcement', text: me.visitor ? TOO_MUCH.account : TOO_MUCH.guest, failed: true });
  }

  /** What someone at a camp is to the whole game right now. */
  roleOf(player: string) {
    return this.visits.get(player)?.visitor?.role ?? null;
  }

  /** What those who look after the game do at a camp. */
  handle(player: string, event: Extract<ClientEvent, { type: 'ghost' | 'go-to' | 'bring' | 'announce' }>) {
    const visit = this.visits.get(player);
    const role = this.roleOf(player);
    if (!visit?.visitor || !role) return;
    switch (event.type) {
      case 'ghost':
        if (event.hidden && !visit.camp.isHidden(player)) this.noteUnseen(visit.visitor, visit.camp);
        if (event.hidden) this.keep(visit);
        visit.camp.haunt(player, event);
        if (event.hidden === false) this.listenFor(visit.visitor.id, null);
        return;
      case 'go-to': {
        const other = this.visits.get(event.to);
        if (!other) return;
        this.listenFor(visit.visitor.id, null);
        this.goTo(visit, other);
        return;
      }
      case 'bring': {
        const other = this.visits.get(event.who);
        // They'd hear who brought them
        if (visit.camp.isHidden(player)) return;
        if (other?.camp !== visit.camp || !outranks(role, other.visitor?.role ?? null)) return;
        visit.camp.putBeside(event.who, player, visit);
        return;
      }
      case 'announce':
        if (role !== 'developer') return;
        for (const { send } of this.visits.values()) send({ type: 'announcement', text: event.text });
        this.note(visit.visitor, { action: 'announce', note: event.text });
    }
  }

  /** To whom at another camp someone is on their way, by their accounts. */
  private heading = new Map<string, string>();

  /** They got there. */
  arrive(player: string) {
    const visit = this.visits.get(player);
    if (!visit?.visitor) return;
    const to = this.heading.get(visit.visitor.id);
    if (!to) {
      // They went somewhere else
      this.listenFor(visit.visitor.id, null);
      return;
    }
    this.heading.delete(visit.visitor.id);
    visit.camp.putBeside(player, to);
  }

  private isWhom({ visitor, browser }: Person, whom: Whom) {
    return isGuest(whom) ? !visitor && browser !== null && browser === whom.browser : isSame(whom, visitor);
  }

  /** The visits of whoever something is about, who may be there more than once. */
  private visitsOf(whom: Whom) {
    return [...this.visits.values()].filter((visit) => this.isWhom(visit, whom));
  }

  /** Does something about someone who plays, or whom a report is about, which is dealt with then. */
  async measure(
    by: Visitor,
    { measure, hours, reason, note }: MeasureAsked,
    target: { player: string } | { report: string },
  ): Promise<MeasureResult> {
    const there = 'player' in target ? this.visits.get(target.player) : undefined;
    const report = 'report' in target ? await this.store.reported(target.report) : null;
    const whom = there ? whomOf(there) : (report?.whom ?? null);
    if (!whom) return 'gone';
    if (!outranks(by.role, await this.roleFor(whom))) return 'staff';
    if (measure === 'voice' && isGuest(whom)) return 'guest';
    const visits = there && !this.visitsOf(whom).includes(there) ? [there] : this.visitsOf(whom);
    if (!isBan(measure) && !visits.length) return 'gone';

    const at = new Date(this.now());
    const until = isBan(measure) && hours !== null ? new Date(at.getTime() + hours * HOUR) : null;
    const taken: Taken = {
      ...whom,
      id: crypto.randomUUID(),
      measure,
      reason,
      note,
      by: await this.nameOf(by),
      at,
      until,
    };
    this.begin(taken, visits);
    this.fillIn(await this.store.add(taken));
    if ('report' in target) await this.handleReport(by, target.report);
    return 'done';
  }

  /** From now on it counts for them, wherever they are. They hear about it. */
  private begin(taken: Taken, visits: readonly Visit[]) {
    const { measure, reason, note, until } = taken;
    if (isBan(measure)) {
      this.keepBan(taken);
      for (const visit of visits) this.remember(taken, visit);
    }
    for (const visit of visits) {
      visit.send({ type: 'measure', measure, reason, note, until: until?.getTime() ?? null, lifted: false });
      if (measure === 'kick') visit.close(CLOSE_KICKED, 'They were sent out');
      if (measure === 'game') visit.close(CLOSE_BANNED, 'They are banned');
      if (measure === 'chat') visit.send({ type: 'bars', bars: this.barsOf(visit) });
    }
    // A warning or being sent out is about what they did at a camp
    for (const one of isBan(measure) ? this.waiting.values() : []) {
      if (!this.isWhom(one, taken)) continue;
      one.send({ type: 'measure', measure, reason, note, until: until?.getTime() ?? null, lifted: false });
      if (measure === 'game') one.close(CLOSE_BANNED, 'They are banned');
      else one.send({ type: 'bars', bars: this.barsOf(one) });
    }
    if (measure === 'voice') this.renewVoice(visits);
  }

  /**
   * Someone tried to write a hateful word, so they can't write for an hour, also if it's not the first time. More is for people to decide,
   * who see what it was and can end it. Those who look after the game may well quote someone.
   */
  silence(player: string, tried: string) {
    const me = this.visits.get(player) ?? this.waiting.get(player);
    if (!me || me.visitor?.role) return;
    const at = new Date(this.now());
    const until = new Date(at.getTime() + HOUR);
    const taken: Taken = { ...whomOf(me), ...AUTOMATIC, id: crypto.randomUUID(), at, until, tried };
    // Before anything else they write is looked at. Also from the menu, they may come back as another guest.
    this.remember(taken, me);
    const here = this.visits.get(player);
    const visits = this.visitsOf(taken);
    // Without anything to know them by, they are still there
    this.begin(taken, here && !visits.includes(here) ? [here] : visits);
    // They could come from the same place a hundred times, which would leave no room in the list for anything else
    const place = placeOf(tracesOf(me));
    this.automatic.set(taken.id, place);
    const from = this.places.get(place);
    if (!from) {
      this.places.set(place, { all: new Set([taken.id]), inList: taken.id });
      this.writeDown(taken);
      return;
    }
    from.all.add(taken.id);
    // The one in the list stands for the others, so it stays until it's over
    const [oldest] = this.automaticFrom(place).filter(({ id }) => id !== from.inList);
    if (from.all.size > MOST_AUTOMATIC && oldest) this.end(oldest);
  }

  /** The automatic bans that are on for whoever wrote something from there. */
  private automaticFrom(place: string | undefined) {
    const { all = [] } = (place !== undefined && this.places.get(place)) || {};
    return [...all].flatMap((id) => this.bans.get(id) ?? []);
  }

  private writeDown(ban: Taken) {
    this.store
      .add(ban)
      .then((ids) => this.fillIn(ids))
      .catch((error: unknown) => console.error('Writing down an automatic ban:', error));
  }

  private async roleFor(whom: Ids): Promise<Role | null> {
    if (isGuest(whom)) return null;
    if (whom.discordId !== null && this.developers.has(whom.discordId)) return 'developer';
    return (await this.store.isGameModerator(whom)) ? 'moderator' : null;
  }

  /** Whether an account looks after the whole game. */
  async isStaff(account: string) {
    return (await this.roleFor(await this.store.idsOf(account))) !== null;
  }

  private async nameOf({ id }: Visitor) {
    return this.visits.values().find(({ visitor }) => visitor?.id === id)?.name ?? (await this.store.nameOf(id));
  }

  /**
   * The pass they have for the voice chat stays good for a while, whatever a changed browser does with it. As someone new
   * at the camp, nobody listens to who they were before.
   */
  private renewVoice(visits: readonly Visit[]) {
    for (const account of new Set(visits.map(({ visitor }) => visitor?.id))) if (account) this.onVoice(account);
    for (const visit of visits) visit.close(CLOSE_AGAIN, 'They need another pass');
  }

  /** A ban is over. */
  private end(ban: Taken) {
    const those = this.everyone.filter((one) => this.isAbout(ban, one));
    this.dropBan(ban);
    const { measure, reason, note } = ban;
    for (const one of those) {
      if (!isBan(measure)) continue;
      const other = this.banOf(one, measure);
      if (other) {
        // They only knew of what lasted the longest
        if (lasts(ban) >= lasts(other)) one.send({ type: 'bars', bars: this.barsOf(one) });
        continue;
      }
      one.send({ type: 'measure', measure, reason, note, until: null, lifted: true });
      one.send({ type: 'bars', bars: this.barsOf(one) });
      const visit = this.visits.get(one.player);
      if (visit && measure === 'voice') this.renewVoice([visit]);
    }
  }

  /** The time of a ban is over. If it was in the list for others from the same place, one of them is now, so that they can be ended. */
  private runOut(ban: Taken) {
    const place = this.automatic.get(ban.id);
    const from = place === undefined ? undefined : this.places.get(place);
    this.end(ban);
    if (from?.inList !== ban.id) return;
    const next = this.automaticFrom(place).find(({ until }) => until && until.getTime() > this.now());
    if (!next) return;
    from.inList = next.id;
    this.writeDown(next);
  }

  /** Ends a ban early, and the others that it's in the list for. */
  async lift(by: Visitor, id: string) {
    const ban = this.bans.get(id);
    if (!ban) return false;
    const others = this.automaticFrom(this.automatic.get(id));
    this.end(ban);
    for (const other of others) if (other.id !== id) this.end(other);
    await this.store.lift(id, await this.nameOf(by));
    return true;
  }

  /** When guests at an address reported someone, as far as that's not forgotten by now. */
  private recentReports(address: string) {
    const recent = (this.reports.get(address) ?? []).filter((at) => this.now() - at <= REPORTED);
    if (recent.length) this.reports.set(address, recent);
    else this.reports.delete(address);
    return recent;
  }

  /** Someone reports a player at the same camp, or one who was there a moment ago and may be back with another id. */
  async report(from: string, player: string, because: Because): Promise<ReportResult | 'too many'> {
    const seen = this.visits.get(player);
    const gone = this.left.find(player);
    const camp = seen?.camp ?? gone?.camp;
    const me = this.visits.values().find((visit) => whoIs(visit) === from && visit.camp === camp);
    if (!camp || !me) return 'gone';
    const who = seen ? whoIs(seen) : (gone?.who ?? null);
    const isThem = (one: { player: string; who: string | null }) =>
      one.player === player || (who !== null && one.who === who);
    const other =
      this.at(camp, player) ??
      this.visits.values().find((visit) => isThem({ ...visit, who: whoIs(visit) }) && this.at(camp, visit.player));
    const whom = other ? whomOf(other) : gone?.whom;
    if (!whom || other === me || (!other && who === from)) return 'gone';
    const pair = `${from} ${whom.discordId ?? whom.steamId ?? whom.browser ?? player}`;
    if (this.reported.has(pair)) return 'often';
    const address = me.visitor ? null : publicOnly(me.address);
    const others = address === null ? [] : this.recentReports(address);
    if (others.length >= MOST_REPORTS) return 'too many';
    const at = this.now();
    this.reported.set(pair, at);
    if (address !== null) this.reports.set(address, [...others, at]);
    // Only what they could read themselves
    const left = this.left.at(camp);
    const visits = [...left.filter(isThem), ...(other ? [other] : [])];
    // Also what they read before they lost the connection. Nobody else knows their account or what their browser goes by.
    const mine = [...left.filter((one) => one.who === from), { ...me, until: Infinity }];
    const inOrder = (lines: Line[]) => lines.toSorted((one, next) => one.number - next.number);
    const linesTo = (all: (string | null)[]) =>
      inOrder(visits.flatMap(({ lines }) => all.flatMap((to) => lines.get(to) ?? [])));
    const forAll = linesTo([null]).filter(({ number }) => mine.some((one) => one.from < number && number <= one.until));
    const forMe = linesTo(mine.map((one) => one.player));
    const lines = inOrder([...forAll.slice(-LINES), ...forMe.slice(-LINES)]).map(({ text }) => text);
    try {
      const id = await this.store.addReport(whom, because, me.name, camp.about.name, lines);
      if (because.reason === 'voice' && other) this.onVoiceReport(id, other, me);
    } catch (error) {
      this.reported.delete(pair);
      if (address !== null)
        this.reports.set(
          address,
          this.recentReports(address).filter((one) => one !== at),
        );
      throw error;
    }
    await this.tellStaff({ name: whom.name, by: me.name, look: me.look });
    return 'done';
  }

  /** What someone said around a report. */
  async keepSound(report: string, sound: Uint8Array) {
    await this.store.addSound(report, sound);
  }

  soundOf(report: string) {
    return this.store.soundOf(report);
  }

  private async tellStaff(news: { name: string; by: string; look: Look } | null) {
    const open = await this.store.countReports();
    for (const { visitor, send } of this.visits.values()) if (visitor?.role) send({ type: 'reports', open, news });
  }

  async handleReport(by: Visitor, id: string) {
    await this.store.handle(id, await this.nameOf(by));
    for (const [account, report] of this.listening) if (report === id) this.listenFor(account, null);
    await this.tellStaff(null);
  }

  /**
   * A developer has someone at a camp help to look after the whole game. They have to say who it is by name as well, so that it's never
   * someone else by accident.
   */
  async pickGameModerator(by: Visitor, player: string, name: string): Promise<PickGameModeratorResult> {
    if (by.role !== 'developer') return 'forbidden';
    const visit = this.visits.get(player);
    if (!visit) return 'gone';
    if (!visit.visitor) return 'guest';
    if (!isNameOf(visit.name, name)) return 'name';
    if (!visit.visitor.role) await this.changeGameModerator(by, visit.visitor.id, true);
    return 'done';
  }

  /** A developer does without someone, by their account. */
  async dropGameModerator(by: Visitor, account: string) {
    if (by.role !== 'developer') return false;
    await this.changeGameModerator(by, account, false);
    return true;
  }

  private async changeGameModerator(by: Visitor, account: string, on: boolean) {
    // They were one already, or none, or it was asked for twice at once
    if (!(await this.store.setGameModerator(account, on))) return;
    const [whom, developer] = await Promise.all([this.store.whoIs(account), this.nameOf(by)]);
    this.note(by, { action: on ? 'pick-game-moderator' : 'drop-game-moderator', whom });
    const role = on ? 'moderator' : null;
    for (const one of this.everyone)
      if (one.visitor?.id === account && one.visitor.role !== 'developer') one.visitor = { ...one.visitor, role };
    for (const visit of this.visits.values()) {
      if (visit.visitor?.id !== account || visit.visitor.role === 'developer') continue;
      visit.camp.setRole(visit.player, role, true);
      this.onUnseen(visit.player);
      if (on) visit.send({ type: 'reports', open: await this.store.countReports(), news: null });
    }
    if (!on) this.listenFor(account, null);
    // The others who look after the game notice at once if that was a mistake
    for (const { visitor, send } of this.everyone)
      if (visitor?.role && visitor.id !== account) send({ type: 'game-moderator', on, ...whom, by: developer });
  }

  async answer({ role }: Visitor): Promise<ModerationAnswer> {
    const isDeveloper = role === 'developer';
    const accounts = isDeveloper ? [...this.visits.values()].flatMap(({ visitor }) => visitor?.id ?? []) : [];
    const [reports, measures, moderators, sinceWhen] = await Promise.all([
      this.store.reports(),
      this.store.measures(),
      isDeveloper ? this.store.gameModerators() : [],
      accounts.length ? this.store.sinceWhen(accounts) : new Map<string, number>(),
    ]);
    const playing = [...this.visits.values()].map((visit): Playing => {
      const { code, name } = visit.camp.about;
      const since = visit.visitor && sinceWhen.get(visit.visitor.id);
      return {
        player: visit.player,
        name: visit.name,
        look: visit.look,
        role: visit.visitor?.role ?? null,
        isGuest: visit.visitor === null,
        camp: { code, name },
        bars: this.barsOf(visit),
        ...(since && { since }),
      };
    });
    return {
      playing: playing.toSorted((a, b) => a.name.localeCompare(b.name)),
      reports: reports.map(({ whom, ...report }) => ({ ...report, player: this.visitsOf(whom)[0]?.player ?? null })),
      measures,
      moderators,
    };
  }

  /** Someone at a camp whom the others there see. Nobody else is there, as far as anyone can tell. */
  at(camp: Camp, player: string) {
    const visit = this.visits.get(player);
    return visit?.camp === camp && !camp.isHidden(player) ? visit : null;
  }
}

const cantTell = (error: unknown) => console.error('Telling about reports:', error);
