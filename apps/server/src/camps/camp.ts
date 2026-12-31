import {
  changedAtHub,
  changedByHelper,
  changeSky,
  CHATS,
  correctSky,
  DistanceBudget,
  editsBetween,
  EVERYONES_CAMP,
  isInFlight,
  isLasting,
  isReachable,
  isSizeFor,
  Land,
  landOf,
  openSky,
  otherSeat,
  partsOf,
  shiftSky,
  tablesOn,
  TOUCH_REACH,
  turnsAt,
  turnSeason,
  weatherAt,
  type CampAbout,
  type CampDetails,
  type CampEdit,
  type CampRank,
  type ClientEvent,
  type Dance,
  type Emote,
  type Look,
  type Player,
  type Pose,
  type Role,
  type Seat,
  type ServerEvent,
  type Sky,
  type SkyChange,
  type Weather,
} from '@pawfire/shared';

import type { Ping } from '../ping';
import { RateLimit } from '../rate-limit';
import { Crowd, type Member } from './crowd';
import { Fires } from './fires';
import { Fishing } from './fishing';
import { Meals } from './meals';
import { isWashedAshore, onFoot, poseBeside, spawnPose } from './places';
import { Snowballs } from './snowballs';
import { Tables } from './tables';
import { Talk } from './talk';

/** Whoever hasn't been heard of for so long isn't looking at the game, in ms. */
const AWAY = 90_000;
/** What wakes everyone without a roof, and nobody here knows who has one. */
const TOO_WET: readonly Weather[] = ['rain', 'storm', 'blizzard'];
/** In what they can fall asleep, besides standing there. */
const RESTS: readonly Emote[] = ['sit', 'lie', 'lieLeft', 'lieBack', 'lieRight'];

/** How often someone can change how they look, with the window in ms. Clients send it once they've settled on one. */
const LOOKS = { most: 10, window: 5000 };
/** How often someone can begin to write, with the window in ms. */
const TYPING = { most: 6, window: 6000 };
/** How many snowballs someone can make, with the window in ms. It takes them a moment each time. */
const SNOW = { most: 8, window: 5000 };

/**
 * How long someone who went up to someone else for a hug waits for them to do the same, in ms. Two who ask each other at
 * once both close their arms on the way.
 */
const HUG_WAITS = 2000;
/** How long someone who lost the connection is still the same one to the others, in ms. */
const COMES_BACK = 10_000;

/** Who changes something: a player who is there, or its owner from somewhere else. */
export interface Editor {
  player: string | null;
  account: string | null;
}

/** Whose camp it is: an account's, nobody's, or anyone's on a server without accounts. */
export type Owner = { account: string } | 'nobody' | 'anyone';

/** One island and the players on it. */
export class Camp {
  /** In the database, which stays the same whatever it's called or joined with. Null for everyone's. */
  id: string | null = null;
  private crowd = new Crowd();
  private island: Land | null = null;
  /** One that's made already, for where it goes next. */
  private prepared: Land | null = null;
  private games: Tables | null = null;
  private fires: Fires;
  private snowballs: Snowballs;
  private fishing: Fishing;
  private meals: Meals;
  private talk: Talk;
  /** Those who lost the connection just now, by their browsers. Nobody who was sent out is among them. */
  private lost = new Map<string, { id: string; name: string; look: Look; at: number }>();
  /** Counts how often positions were sent. */
  private turn = 1;
  /** What time, weather and season it is. */
  sky: Sky;
  /** Hears when its owner has turned the voice chat on. */
  onVoice: () => void = () => {};
  /** Hears what someone has changed. */
  onEdit: (by: Editor, edits: CampEdit[]) => void = () => {};

  /** `now` is a clock in ms and `today` a calendar, which tests replace. */
  constructor(
    private now: () => number = () => performance.now(),
    private random: () => number = Math.random,
    private today: () => Date = () => new Date(),
    public about: CampAbout = EVERYONES_CAMP,
    private owner: Owner = 'anyone',
    /** The accounts of those its owner has picked to help. */
    private campModerators = new Set<string>(),
  ) {
    this.sky = openSky(this.time, this.today(), this.random);
    const land = () => this.land;
    this.fires = new Fires(this.crowd, land, now);
    this.snowballs = new Snowballs(this.crowd, land, now, () => this.sky.season.season);
    this.fishing = new Fishing(this.crowd, land, now, random, this.snowballs);
    this.meals = new Meals(this.crowd, land, now, this.fires, this.snowballs);
    this.talk = new Talk(this.crowd, random);
  }

  /** For another day, when the server's clock has started over: with times on the calendar's instead. */
  savedSky() {
    return shiftSky(this.sky, this.today().getTime() - this.time);
  }

  /** Makes it what it was, with everything having gone on since then. An older one may not have all of it yet. */
  restoreSky({ time, weather, season, seasonStart }: Partial<Sky>) {
    const { sky } = this;
    const saved: Sky = {
      time: { ...sky.time, ...time },
      weather: { ...sky.weather, ...weather },
      season: { ...sky.season, ...season },
      seasonStart: seasonStart ?? sky.seasonStart,
    };
    const { time: campTime, weather: campWeather } = shiftSky(saved, this.time - this.today().getTime());
    this.sky = { ...saved, time: time ? campTime : sky.time, weather: weather ? campWeather : sky.weather };
    this.crowd.broadcast({ type: 'camp', ...this.skyParts });
  }

  /** Makes everyone's camp what a developer wanted before the server started again. */
  restoreAbout(details: Parameters<typeof changedAtHub>[1]) {
    this.decide(changedAtHub(this.about, details));
  }

  /** For its owner, who may be somewhere else. */
  change(details: CampDetails | null, changes: readonly SkyChange[]) {
    this.note({ player: null, account: this.ownedBy }, (now) => {
      if (details) this.decide({ ...this.about, ...details });
      if (!changes.length) return;
      this.sky = changes.reduce((sky, change) => changeSky(sky, change, now, this.today()), this.sky);
      this.crowd.broadcast({ type: 'camp', ...this.skyParts });
    });
  }

  /** It's joined with another code from now on. Nothing else changes for those who are there. */
  recode(code: string) {
    this.about = { ...this.about, code };
    this.crowd.broadcast({ type: 'about', about: this.about });
  }

  /** Whether someone is there with this browser. */
  has(browser: string) {
    return this.crowd.values().some((member) => member.browser === browser);
  }

  /** Changes something, and tells what is different then. */
  private note(by: Editor, change: (now: number) => void) {
    const now = this.time;
    const before = partsOf(this.about, this.sky, now);
    change(now);
    const edits = editsBetween(before, partsOf(this.about, this.sky, now));
    if (edits.length) this.onEdit(by, edits);
  }

  /** Its island, which takes a moment to make, and nobody needs before someone is there. */
  get land() {
    if (this.island) return this.island;
    const wanted = landOf(this.about);
    const isIt = this.prepared?.size === wanted.size && this.prepared.seed === wanted.seed;
    this.island = isIt && this.prepared ? this.prepared : new Land(wanted);
    this.prepared = null;
    return this.island;
  }

  /** The island that still has to be made, if there's none. */
  get unmade() {
    return this.island ? null : landOf(this.about);
  }

  /** An island that was made elsewhere, so that nobody has to wait while it is. */
  prepare(land: Land | null) {
    this.prepared = land;
  }

  /** What is played there. */
  private get tables() {
    this.games ??= new Tables(tablesOn(this.land.props), this.now, (event) => {
      for (const member of this.crowd.values()) this.tellTable(member, event);
    });
    return this.games;
  }

  /** Those who are hidden don't sit anywhere anymore, though the others may still wait for them. */
  private tellTable({ player: { id }, hidden, send }: Member, event: ServerEvent) {
    if (event.type !== 'table' || !hidden) {
      send(event);
      return;
    }
    const [one, other] = event.state.seats.map((seat) => (seat === id ? null : seat));
    send({ ...event, state: { ...event.state, seats: [one ?? null, other ?? null] } });
  }

  /** What its owner wants it to be like. On another island, everyone starts at the fire. */
  private decide(about: CampAbout) {
    const isMoved = about.seed !== this.about.seed || about.island !== this.about.island;
    const { voice } = this.about;
    this.about = about;
    if (isMoved) {
      this.island = this.games = null;
      this.fires.clear();
    }
    this.crowd.broadcast({ type: 'about', about: this.about });
    if (this.about.voice && !voice) this.onVoice();
    if (!isMoved || !this.crowd.size) return;
    // Other tables stand there, and nobody sits at them yet
    for (const [table, state] of this.tables.states.entries()) this.crowd.broadcast({ type: 'table', table, state });
    const taken: Pose[] = [];
    for (const member of this.crowd.values()) {
      this.putAt(member, spawnPose(this.land, taken, this.random));
      taken.push(member.player.pose);
    }
  }

  /** Takes someone somewhere else at once. `by` is who did that, if it wasn't themselves. */
  private putAt(member: Member, pose: Pose, by?: { name: string; look: Look }) {
    const { player } = member;
    this.freePaws(member);
    this.tables.getUp(player.id);
    player.pose = pose;
    player.emote = player.dance = null;
    member.movedAt = this.turn;
    // Where they looked before doesn't matter there
    member.send({ type: 'correct', pose, ...(by && { by: by.name, look: by.look }) });
  }

  /** What events tell about it. */
  private get skyParts() {
    const { time: campTime, weather: campWeather, season: campSeason } = this.sky;
    return { campTime, campWeather, campSeason };
  }

  get size() {
    return this.crowd.size;
  }

  /** How many there are for everyone to see. */
  get shown() {
    return this.crowd.values().reduce((sum, { hidden }) => sum + Number(!hidden), 0);
  }

  get isFull() {
    return this.shown >= this.about.size;
  }

  /** The account it belongs to, if it's someone's. */
  get ownedBy() {
    return typeof this.owner === 'object' ? this.owner.account : null;
  }

  /** Whether there's a place for an account. For its owner there always is. */
  hasRoomFor(account: string | null) {
    return !this.isFull || this.isOwnedBy(account);
  }

  isOwnedBy(account: string | null) {
    return account !== null && this.ownedBy === account;
  }

  /** What an account is there, if it's more than a visitor. */
  rankOf(account: string | null): CampRank | null {
    if (account === null) return null;
    return this.isOwnedBy(account) ? 'owner' : this.campModerators.has(account) ? 'camp-moderator' : null;
  }

  /** Someone helps the owner from now on, or doesn't anymore. Whoever it is hears that in another way. */
  setCampModerator(account: string, on: boolean) {
    if (on) this.campModerators.add(account);
    else this.campModerators.delete(account);
    for (const { player, account: theirs } of this.crowd.values()) {
      if (theirs !== account) continue;
      player.isCampModerator = on;
      this.crowd.broadcast({ type: 'camp-moderator', id: player.id, on }, player.id);
    }
  }

  /** The account of its owner is gone, so it's nobody's. Tells who has helped them. */
  giveUp() {
    this.owner = 'nobody';
    return [...this.campModerators];
  }

  /** Whether they decide on more than the sky. On a server without accounts, nobody does, as it's not even kept there. */
  private isDecidedBy({ player, mayChange }: Member) {
    return player.isOwner || (this.owner === 'nobody' && mayChange);
  }

  /** Its owner can change it, and developers can change the one that belongs to nobody. */
  private mayChange(isOwner: boolean, role: Role | null) {
    return isOwner || this.owner === 'anyone' || (this.owner === 'nobody' && role === 'developer');
  }

  join(
    id: string,
    event: Extract<ClientEvent, { type: 'join' }>,
    send: Member['send'],
    account: string | null = null,
    role: Role | null = null,
    ping: Ping | null = null,
  ) {
    const isOwner = this.isOwnedBy(account);
    const mayChange = this.mayChange(isOwner, role);
    const hidden = role !== null && event.hidden === true;
    const pose =
      event.at && isReachable(this.land, event.at.x, event.at.y, event.at.z) ? onFoot(event.at) : this.freeSpot();
    const player: Player = {
      id,
      number: this.crowd.freeNumber(hidden),
      name: event.name,
      isOwner,
      isCampModerator: this.rankOf(account) === 'camp-moderator',
      role,
      look: event.look,
      pose,
      emote: null,
      dance: null,
      floatie: false,
      light: false,
      fishing: null,
      carries: null,
      snack: null,
      snowball: false,
      afk: false,
    };
    const now = this.now();

    if (!hidden) this.crowd.broadcast({ type: 'joined', player, ...(this.isBack(event) && { isBack: true }) });
    this.crowd.set(id, {
      player,
      account,
      browser: event.browser,
      mayChange,
      hidden,
      whispersTo: new Set(),
      typesTo: null,
      flies: false,
      send,
      ping,
      distance: new DistanceBudget(now),
      chats: new RateLimit(CHATS.most, CHATS.window, now),
      typing: new RateLimit(TYPING.most, TYPING.window, now),
      emotes: new RateLimit(8, 3000, now),
      looks: new RateLimit(LOOKS.most, LOOKS.window, now),
      since: this.turn - 1,
      movedAt: 0,
      heard: new Map(),
      line: null,
      offer: null,
      opensFor: null,
      hugs: null,
      thrown: [],
      snow: new RateLimit(SNOW.most, SNOW.window, now),
      heardAt: null,
      isAway: false,
    });
    send({
      type: 'welcome',
      time: this.time,
      you: id,
      players: [...this.crowd.values()].filter((one) => !one.hidden || one.player === player).map((one) => one.player),
      about: this.about,
      mayChange,
      ...this.skyParts,
      lit: this.fires.burning,
      tables: this.tables.states,
    });
    // Nobody sees who sits there otherwise
    if (event.was !== undefined && !hidden) this.tables.comeBack(event.was, id, event.browser);
    if (hidden) send({ type: 'ghost', hidden, flying: false });
  }

  /** `isLost` is for whoever only lost the connection, and wasn't sent away. */
  leave(id: string, isLost = false) {
    const member = this.crowd.get(id);
    if (!member) return;
    const { browser, player, hidden } = member;
    if (browser !== null) this.lost.delete(browser);
    if (browser !== null && isLost && !hidden)
      this.lost.set(browser, { id, name: player.name, look: player.look, at: this.now() });
    this.crowd.delete(id);
    for (const { heard } of this.crowd.values()) heard.delete(id);
    if (!member.hidden) this.part(member);
  }

  /**
   * Whether someone just lost the connection. Whoever has another name or look by now is new to the others, as they'd learn who that was
   * otherwise.
   */
  private isBack({ browser, was, name, look }: Extract<ClientEvent, { type: 'join' }>) {
    const before = browser === null ? undefined : this.lost.get(browser);
    if (browser === null || !before || before.id !== was) return false;
    this.lost.delete(browser);
    return this.now() - before.at <= COMES_BACK && before.name === name && Bun.deepEquals(before.look, look);
  }

  /** The others don't see someone anymore, who left or vanished. It's the same for both, so that nobody can tell which it was. */
  private part({ player: { id }, browser }: Member) {
    this.crowd.broadcast({ type: 'left', id }, id);
    this.tables.leave(id, browser);
  }

  /** For calling every few seconds: tells everyone how good the connections are, and looks at them again. */
  tellPings() {
    const pings: Record<string, number> = {};
    for (const [id, { ping, hidden }] of this.crowd) {
      const delay = ping?.delay ?? null;
      if (delay !== null && !hidden) pings[id] = delay;
      ping?.measure();
    }
    const event: ServerEvent = { type: 'pings', pings };
    for (const { send } of this.crowd.values()) send(event);
  }

  /** Someone looks after the game, or doesn't anymore. */
  setRole(id: string, role: Role | null, isNew = false) {
    const member = this.crowd.get(id);
    if (!member || member.player.role === role) return;
    if (role === null) this.haunt(id, { hidden: false, flying: false });
    member.player.role = role;
    member.mayChange = this.mayChange(member.player.isOwner, role);
    this.crowd.broadcast({ type: 'role', id, role }, id);
    member.send({ type: 'role', id, role, mayChange: member.mayChange, isNew });
  }

  /** Lets someone who looks after the game vanish and fly, or come back. To everyone else it looks like they left. */
  haunt(id: string, { hidden, flying }: { hidden?: boolean | undefined; flying?: boolean | undefined }) {
    const member = this.crowd.get(id);
    if (!member || member.player.role === null) return;
    if (hidden !== undefined && hidden !== member.hidden) {
      if (hidden) this.part(member);
      // As with those who left, nobody else hears of what comes with that
      member.hidden = true;
      this.fishing.drop(member);
      member.typesTo = null;
      member.hidden = hidden;
      member.player.number = this.crowd.freeNumber(hidden);
      member.whispersTo.clear();
      if (!hidden) this.crowd.broadcast({ type: 'joined', player: member.player }, id);
      // Their seat was only kept in case they had left. For themselves, they get up right away.
      if (!hidden) this.tables.giveAway(id);
      else
        for (const [table, state] of this.tables.states.entries())
          if (state.seats.includes(id)) this.tellTable(member, { type: 'table', table, state });
    }
    if (flying !== undefined) member.flies = flying;
    member.send({ type: 'ghost', hidden: member.hidden, flying: member.flies });
  }

  isHidden(id: string) {
    return this.crowd.isHidden(id);
  }

  /** Whether a whisper gets to someone. */
  reaches(from: string, to: string) {
    return this.talk.reaches(from, to);
  }

  /** For calling often: lets fish bite, and get away again. */
  letBite() {
    this.fishing.letBite();
  }

  /** Puts someone next to someone else. `by` is who did that, if it wasn't themselves. */
  putBeside(id: string, to: string, by?: { name: string; look: Look }) {
    const member = this.crowd.get(id);
    const other = this.crowd.get(to);
    if (!member || !other || member === other) return false;
    this.putAt(member, poseBeside(this.land, other.player.pose), by);
    return true;
  }

  handle(id: string, event: Exclude<ClientEvent, { type: 'join' }>) {
    const member = this.crowd.get(id);
    if (!member) return;
    const { player } = member;
    if (event.type === 'awake' || member.heardAt !== null) member.heardAt = this.now();
    if (member.isAway) this.setAway(member, false);

    switch (event.type) {
      case 'move':
        this.move(member, event.pose);
        return;
      case 'emote':
        if (member.emotes.take(this.now())) this.emote(member, event);
        return;
      case 'look':
        if (!member.looks.take(this.now())) return;
        player.look = event.look;
        this.crowd.broadcast({ type: 'look', id, look: event.look }, id);
        return;
      case 'floatie':
      case 'light':
      case 'afk':
        if (!member.emotes.take(this.now())) return;
        player[event.type] = event.on;
        this.crowd.broadcast({ type: event.type, id, on: event.on }, id);
        return;
      case 'time':
      case 'weather':
      case 'season':
      case 'rule':
        if (!(member.mayChange || player.isCampModerator) || !member.emotes.take(this.now())) return;
        this.changeSky(member, event);
        return;
      case 'details':
        if (!isSizeFor(this.about, event.details.size) || !(this.isDecidedBy(member) || player.isCampModerator)) return;
        if (!member.emotes.take(this.now())) return;
        this.changeDetails(member, event.details);
        return;
      case 'cast':
        this.fishing.cast(member, event.at);
        return;
      case 'reel':
        this.fishing.reel(member);
        return;
      case 'release':
        this.fishing.release(member, event.at);
        return;
      case 'cook':
        if (member.emotes.take(this.now())) this.meals.cook(player, event.food);
        return;
      case 'respawn':
        if (member.emotes.take(this.now())) this.putAt(member, this.freeSpot());
        return;
      case 'kindle':
        if (!member.hidden && member.emotes.take(this.now())) this.fires.kindle(player);
        return;
      case 'take':
        this.meals.takeOff(player);
        return;
      case 'eat':
        this.meals.eat(player);
        return;
      case 'offer':
        if (member.emotes.take(this.now())) this.meals.offer(member, event.to);
        return;
      case 'accept':
        this.meals.accept(player, event.from);
        return;
      case 'sit-down':
        if (member.emotes.take(this.now())) this.sitDown(member, event);
        return;
      case 'get-up':
        this.tables.getUp(id);
        return;
      case 'play':
        this.tables.play(id, event.move, event.at);
        return;
      case 'give-up':
        this.tables.giveUp(id);
        return;
      case 'next-game':
        if (member.emotes.take(this.now())) this.tables.next(id, event.game);
        return;
      case 'snowball':
        this.snowballs.scoop(member);
        return;
      case 'throw':
        this.snowballs.throw(member, event);
        return;
      case 'splat':
        this.snowballs.splat(member, event.to);
        return;
      case 'touch':
        if (member.emotes.take(this.now())) this.touch(member, event);
        return;
      case 'chat':
        this.talk.stopTyping(member);
        if (!member.chats.take(this.now())) return;
        this.talk.say(member, event);
        return;
      case 'roll':
        // As often as they can write, as it ends up between the messages
        if (!member.hidden && member.chats.take(this.now())) this.talk.roll(player, event.of);
        return;
      case 'typing':
        // Whoever writes to someone else now has stopped writing to the first one
        this.talk.stopTyping(member);
        if (event.on && member.typing.take(this.now())) this.talk.startTyping(member, event.to);
    }
  }

  private move(member: Member, to: Pose) {
    const { player } = member;
    const { id } = player;
    const pose = member.flies ? to : onFoot(to);
    const distance = Math.hypot(pose.x - player.pose.x, pose.z - player.pose.z);
    const isAllowed = (member.flies ? isInFlight : isReachable)(this.land, pose.x, pose.y, pose.z);
    const isFree = member.flies || isWashedAshore(this.land, player.pose, pose);
    if (!isAllowed || !(isFree || member.distance.spend(distance, this.now()))) {
      member.send({ type: 'correct', pose: player.pose });
      return;
    }
    player.pose = pose;
    if (distance > 0 || !pose.grounded) {
      player.emote = player.dance = member.hugs = null;
      this.fishing.drop(member);
      this.meals.takeOff(player);
    }
    const seated = this.tables.seatOf(id);
    if (seated && !this.tables.isAt(pose, seated.at, seated.seat)) this.tables.getUp(id);
    member.movedAt = this.turn;
  }

  private emote(member: Member, event: Extract<ClientEvent, { type: 'emote' }>) {
    const { player } = member;
    const { id } = player;
    // Fishing and cooking go on while sitting down and getting up
    if (event.emote !== null && event.emote !== 'sit') {
      this.freePaws(member);
    }
    if (event.emote !== null) member.hugs = null;
    player.emote = isLasting(event.emote) ? event.emote : null;
    player.dance = event.emote === 'dance' ? this.dance(event.seed ?? 0) : null;
    member.opensFor = event.emote === 'openArms' ? (event.to ?? null) : null;
    this.crowd.broadcast(
      {
        type: 'emote',
        id,
        emote: event.emote,
        dance: player.dance,
        seed: event.seed,
        ...(member.opensFor !== null && { to: member.opensFor }),
      },
      player.dance ? undefined : id,
    );
  }

  private changeSky({ player: { id }, account, hidden }: Member, event: SkyChange) {
    this.note({ player: id, account }, (now) => {
      this.sky = changeSky(this.sky, event, now, this.today());
      this.crowd.broadcast(this.changed(id, event));
      // The others only see what it's like now
      if (hidden) this.crowd.broadcast({ type: 'camp', ...this.skyParts }, id);
    });
  }

  /** What it's called, how many fit in, and the like. */
  private changeDetails({ player: { id, isOwner }, account }: Member, details: CampDetails) {
    this.note({ player: id, account }, () =>
      this.decide(
        isOwner
          ? { ...this.about, ...details }
          : (this.owner === 'nobody' ? changedAtHub : changedByHelper)(this.about, details),
      ),
    );
  }

  /** What everyone hears about it. */
  private changed(id: string, event: SkyChange): ServerEvent {
    const { campTime, campWeather, campSeason } = this.skyParts;
    switch (event.type) {
      case 'time':
        return { type: 'time', id, campTime, set: event.hour !== undefined || event.zone !== undefined };
      case 'weather':
        return { type: 'weather', id, campWeather, campTime, change: event.change };
      case 'season':
        return { type: 'season', id, campSeason, change: event.change };
      case 'rule':
        return { ...event, id, campTime, campWeather, campSeason };
    }
  }

  /** Keeps the clock right, goes on to the next season once its day has come, and lets fires go out. */
  goOn() {
    this.fires.burnDown();
    this.findAway();
    for (const [browser, { at }] of this.lost) if (this.now() - at > COMES_BACK) this.lost.delete(browser);
    this.games?.goOn();
    const { time, season } = this.sky;
    this.sky = turnSeason(correctSky(this.sky, this.time, this.today()), this.time, this.today());
    const { campTime, campSeason } = this.skyParts;
    if (campTime !== time) this.crowd.broadcast({ type: 'time', id: null, campTime, set: false });
    if (campSeason !== season)
      this.crowd.broadcast({ type: 'season', id: null, campSeason, change: campSeason.season });
  }

  /** Games that stand still can't say that their players doze, so whoever isn't heard of anymore does. */
  private findAway() {
    const now = this.now();
    const { weather, season } = this.sky;
    const isWet = TOO_WET.includes(weatherAt(weather, season.season, this.time));
    for (const member of this.crowd.values()) {
      const { player, heardAt } = member;
      if (heardAt === null) continue;
      const isBusy =
        player.fishing || player.carries || player.snack || player.snowball || this.tables.seatOf(player.id);
      const rests = player.emote === null || RESTS.includes(player.emote);
      const { grounded, low, dozes } = player.pose;
      const isAway = now - heardAt > AWAY && !isWet && !isBusy && rests && grounded && !low;
      if (isAway !== member.isAway && (member.isAway || !dozes)) this.setAway(member, isAway);
    }
  }

  private setAway(member: Member, isAway: boolean) {
    member.isAway = isAway;
    const { dozes: _, ...pose } = member.player.pose;
    member.player.pose = isAway ? { ...pose, dozes: true } : pose;
    member.movedAt = this.turn;
  }

  /** Lets go of whatever they were doing with them. */
  private freePaws(member: Member) {
    member.hugs = null;
    this.fishing.drop(member);
    this.meals.takeOff(member.player);
    this.snowballs.drop(member.player);
  }

  private sitDown(member: Member, { table, seat, game }: Extract<ClientEvent, { type: 'sit-down' }>) {
    const { player } = member;
    if (!member.hidden && this.tables.isAt(player.pose, table, seat) && this.tables.sit(player.id, table, seat, game)) {
      this.freePaws(member);
      return;
    }
    // Someone else was faster
    this.showTable(player.id, table);
  }

  /** Tells someone who sits at a table, which they may have thought is different. */
  showTable(id: string, table: number) {
    const state = this.tables.states[table];
    if (state) this.crowd.get(id)?.send({ type: 'table', table, state });
  }

  /** Who sits across from a seat. */
  across({ table, seat }: { table: number; seat: Seat }) {
    return this.tables.states[table]?.seats[otherSeat(seat)] ?? null;
  }

  /** Tells everyone who moved since they last heard of them, less often for those who are far away. */
  sendMoves() {
    const { time, turn } = this;
    for (const member of this.crowd.values()) {
      const { x, z } = member.player.pose;
      const moves: [number, Pose][] = [];
      for (const [id, { player, movedAt, since, hidden }] of this.crowd) {
        if (hidden) continue;
        const heardAt = member.heard.get(id) ?? Math.max(member.since, since);
        if (movedAt <= heardAt || player === member.player) continue;
        const { pose } = player;
        // Where someone ends up can't wait, as they may sit down there next
        if (pose.speed > 0 && turn - heardAt < turnsAt(Math.hypot(pose.x - x, pose.z - z))) continue;
        member.heard.set(id, turn);
        moves.push([player.number, pose]);
      }
      if (moves.length) member.send({ type: 'moves', time, moves });
    }
    this.turn++;
  }

  private touch(member: Member, { touch, to, seed }: Extract<ClientEvent, { type: 'touch' }>) {
    const { player } = member;
    const them = this.crowd.get(to);
    if (!them || them === member || member.hidden || them.hidden) return;
    const { player: other } = them;
    const [a, b] = [player.pose, other.pose];
    if (Math.hypot(a.x - b.x, a.y - b.y, a.z - b.z) > TOUCH_REACH) return;
    this.snowballs.drop(player);
    if (touch === 'pat') {
      player.emote = player.dance = null;
      this.crowd.broadcast({ type: 'emote', id: player.id, emote: 'pat', dance: null, to, seed }, player.id);
      return;
    }
    // Nobody gets hugged who doesn't want to be, or not by them
    const isAsked = other.emote === 'openArms' && them.opensFor === player.id;
    const isMutual = them.hugs?.to === player.id && this.now() <= them.hugs.until;
    if (!isAsked && !isMutual) {
      member.hugs = { to, until: this.now() + HUG_WAITS };
      return;
    }
    member.hugs = them.hugs = null;
    const dance = { seed: this.time, since: this.time };
    for (const [one, two] of [
      [player, other],
      [other, player],
    ] as const) {
      one.emote = one.dance = null;
      this.crowd.broadcast({ type: 'emote', id: one.id, emote: 'hug', dance, to: two.id });
    }
  }

  /** Somewhere around the fire, away from everyone. */
  private freeSpot() {
    return spawnPose(
      this.land,
      [...this.crowd.values()].map(({ player }) => player.pose),
      this.random,
    );
  }

  private get time() {
    return Math.round(this.now());
  }

  /** The dance with this number: the one someone is already dancing, or a new one. */
  private dance(seed: number): Dance {
    for (const { player } of this.crowd.values()) if (player.dance?.seed === seed) return player.dance;
    return { seed, since: this.time };
  }
}
