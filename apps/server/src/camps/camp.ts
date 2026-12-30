import {
  beside,
  between,
  BITE_TIME,
  CAMPFIRE,
  canThrow,
  CAST_REACH,
  changedAtHub,
  changedByHelper,
  changeSky,
  COOK_REACH,
  correctSky,
  DistanceBudget,
  editsBetween,
  EVERYONES_CAMP,
  hasFish,
  hasSnow,
  isEdible,
  isInFlight,
  isLasting,
  isReachable,
  isSizeFor,
  KINDLE_REACH,
  Land,
  landOf,
  LONGEST_THROW,
  mayHit,
  OFFER_TIME,
  openSky,
  otherSeat,
  partsOf,
  pickCatch,
  ROLLS,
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
  type Food,
  type Look,
  type Player,
  type Point,
  type Pose,
  type Role,
  type Roll,
  type Seat,
  type ServerEvent,
  type Sky,
  type SkyChange,
  type Snack,
  type Throw,
  type Weather,
} from '@campfire/shared';

import type { Ping } from '../ping';
import { RateLimit } from '../rate-limit';
import { Tables } from './tables';

interface Member {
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
  /** Their snowballs that may still be in the air, and since when. */
  thrown: { ball: Throw; at: number }[];
  snow: RateLimit;
  /** When their game last said anything, if it's one that keeps doing so. */
  heardAt: number | null;
  /** Whether they doze because of that, and not because their game said so. */
  isAway: boolean;
}

/** Whoever hasn't been heard of for so long isn't looking at the game, in ms. */
const AWAY = 90_000;
/** What wakes everyone without a roof, and nobody here knows who has one. */
const TOO_WET: readonly Weather[] = ['rain', 'storm', 'blizzard'];
/** In what they can fall asleep, besides standing there. */
const RESTS: readonly Emote[] = ['sit', 'lie', 'lieLeft', 'lieBack', 'lieRight'];

/** How long fish take to bite, in ms. */
const PATIENCE = [3500, 11_000] as const;
/** How often someone can change how they look, with the window in ms. Clients send it once they've settled on one. */
const LOOKS = { most: 10, window: 5000 };
/** How often someone can begin to write, with the window in ms. */
const TYPING = { most: 6, window: 6000 };
/** How many snowballs someone can make, with the window in ms. It takes them a moment each time. */
const SNOW = { most: 8, window: 5000 };
/** A reel that comes this late may only have been slow to get here, in ms. */
const SLACK = 300;

/** Who changes something: a player who is there, or its owner from somewhere else. */
export interface Editor {
  player: string | null;
  account: string | null;
}

/** Whose camp it is: an account's, nobody's, or anyone's on a server without accounts. */
export type Owner = { account: string } | 'nobody' | 'anyone';

/**
 * How close someone has to be for a smaller fire to go on burning, in metres, and how long it does after everyone has
 * left, in ms. The one in the middle never goes out.
 */
const KEPT = { near: 14, after: 15_000 };

/** Where players start around the fire: how far from it, and from the edge of its clearing, in metres. */
const AROUND = { least: 4, edge: 1 };
/** How far apart players start, and what everyone needs around them, in metres. */
const APART = 1.6;
const ROOM = 1;
/** How many spots to look at for one that's free. */
const SPOTS = 200;
/** How far to turn from one to the next, for them to fill a circle evenly, in radians. */
const GOLDEN = Math.PI * (3 - Math.sqrt(5));

/** How far someone can be to hand them something, in metres. */
const GIVE_REACH = 3.2;

/** Where to put someone next to someone else: how far away in metres, and how many spots around them to look at. */
const BESIDE = { away: 1.4, spots: 8 };

/** From where on the numbers are of those nobody sees, or a missing one would tell. They fit into one byte, and there's never room for as many as this. */
const UNSEEN = 200;

/** They may have drifted a little further since they were last heard of, in metres. */
const DRIFTED = 3;

/** Whether someone who went under comes back on a beach close by, which is the only way to get far at once. */
function isWashedAshore(land: Land, from: Pose, to: Pose) {
  if (!land.isDeep(from.x, from.z, from.y) || from.y > 0) return false;
  if (land.terrainHeight(to.x, to.z) < 0.3 || !land.isHome(to)) return false;
  const shore = land.shoreNear(from.x, from.z);
  return Math.hypot(to.x - from.x, to.z - from.z) < Math.hypot(shore.x - from.x, shore.z - from.z) + DRIFTED;
}

/** One island and the players on it. */
/** Nobody flies just because they say so. */
const onFoot = ({ x, y, z, yaw, speed, grounded, gait, low, dozes }: Pose): Pose => ({
  x,
  y,
  z,
  yaw,
  speed,
  grounded,
  ...(gait && { gait }),
  ...(low && { low }),
  ...(dozes && { dozes }),
});

export class Camp {
  private members = new Map<string, Member>();
  private island: Land | null = null;
  /** One that's made already, for where it goes next. */
  private prepared: Land | null = null;
  private games: Tables | null = null;
  /** The smaller fires that burn, and when someone was last there. */
  private fires = new Map<number, number>();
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
    this.broadcast({ type: 'camp', ...this.skyParts });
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
      this.broadcast({ type: 'camp', ...this.skyParts });
    });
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
      for (const member of this.members.values()) this.tellTable(member, event);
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
    this.broadcast({ type: 'about', about: this.about });
    if (this.about.voice && !voice) this.onVoice();
    if (!isMoved) return;
    const taken: Pose[] = [];
    for (const member of this.members.values()) {
      this.putAt(member, this.spawnPose(taken));
      taken.push(member.player.pose);
    }
  }

  /** Takes someone somewhere else at once. `by` is who did that, if it wasn't themselves. */
  private putAt(member: Member, pose: Pose, by?: { name: string; look: Look }) {
    const { player } = member;
    this.dropLine(member);
    this.takeOff(player);
    this.dropBall(player);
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
    return this.members.size;
  }

  /** How many there are for everyone to see. */
  get shown() {
    return this.members.values().reduce((sum, { hidden }) => sum + Number(!hidden), 0);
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
    for (const { player, account: theirs } of this.members.values()) {
      if (theirs !== account) continue;
      player.isCampModerator = on;
      this.broadcast({ type: 'camp-moderator', id: player.id, on }, player.id);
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
      event.at && isReachable(this.land, event.at.x, event.at.y, event.at.z) ? onFoot(event.at) : this.spawnPose();
    const player: Player = {
      id,
      number: this.freeNumber(hidden),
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

    if (!hidden) this.broadcast({ type: 'joined', player });
    this.members.set(id, {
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
      chats: new RateLimit(5, 5000, now),
      typing: new RateLimit(TYPING.most, TYPING.window, now),
      emotes: new RateLimit(8, 3000, now),
      looks: new RateLimit(LOOKS.most, LOOKS.window, now),
      since: this.turn - 1,
      movedAt: 0,
      heard: new Map(),
      line: null,
      offer: null,
      opensFor: null,
      thrown: [],
      snow: new RateLimit(SNOW.most, SNOW.window, now),
      heardAt: null,
      isAway: false,
    });
    send({
      type: 'welcome',
      time: this.time,
      you: id,
      players: [...this.members.values()]
        .filter((one) => !one.hidden || one.player === player)
        .map((one) => one.player),
      about: this.about,
      mayChange,
      ...this.skyParts,
      lit: [...this.fires.keys()],
      tables: this.tables.states,
    });
    // Nobody sees who sits there otherwise
    if (event.was !== undefined && !hidden) this.tables.comeBack(event.was, id, event.browser);
    if (hidden) send({ type: 'ghost', hidden, flying: false });
  }

  leave(id: string) {
    const member = this.members.get(id);
    if (!member) return;
    this.members.delete(id);
    for (const { heard } of this.members.values()) heard.delete(id);
    if (!member.hidden) this.part(member);
  }

  /** The others don't see someone anymore, who left or vanished. It's the same for both, so that nobody can tell which it was. */
  private part({ player: { id }, browser }: Member) {
    this.broadcast({ type: 'left', id }, id);
    this.tables.leave(id, browser);
  }

  /** For calling every few seconds: tells everyone how good the connections are, and looks at them again. */
  tellPings() {
    const pings: Record<string, number> = {};
    for (const [id, { ping, hidden }] of this.members) {
      const delay = ping?.delay ?? null;
      if (delay !== null && !hidden) pings[id] = delay;
      ping?.measure();
    }
    const event: ServerEvent = { type: 'pings', pings };
    for (const { send } of this.members.values()) send(event);
  }

  /** Someone looks after the game, or doesn't anymore. */
  setRole(id: string, role: Role | null, isNew = false) {
    const member = this.members.get(id);
    if (!member || member.player.role === role) return;
    if (role === null) this.haunt(id, { hidden: false, flying: false });
    member.player.role = role;
    member.mayChange = this.mayChange(member.player.isOwner, role);
    this.broadcast({ type: 'role', id, role }, id);
    member.send({ type: 'role', id, role, mayChange: member.mayChange, isNew });
  }

  /** Lets someone who looks after the game vanish and fly, or come back. To everyone else it looks like they left. */
  haunt(id: string, { hidden, flying }: { hidden?: boolean | undefined; flying?: boolean | undefined }) {
    const member = this.members.get(id);
    if (!member || member.player.role === null) return;
    if (hidden !== undefined && hidden !== member.hidden) {
      if (hidden) this.part(member);
      // As with those who left, nobody else hears of what comes with that
      member.hidden = true;
      this.dropLine(member);
      member.typesTo = null;
      member.hidden = hidden;
      member.player.number = this.freeNumber(hidden);
      member.whispersTo.clear();
      if (!hidden) this.broadcast({ type: 'joined', player: member.player }, id);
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
    return this.members.get(id)?.hidden === true;
  }

  /** Puts someone next to someone else. `by` is who did that, if it wasn't themselves. */
  putBeside(id: string, to: string, by?: { name: string; look: Look }) {
    const member = this.members.get(id);
    const other = this.members.get(to);
    if (!member || !other || member === other) return false;
    this.putAt(member, this.poseBeside(other.player.pose), by);
    return true;
  }

  /** The first free spot around someone, looking at them, or right where they are. */
  private poseBeside(other: Pose): Pose {
    const { land } = this;
    for (let i = 0; i < BESIDE.spots; i++) {
      // In front of them comes first
      const angle = other.yaw + (i * 2 * Math.PI) / BESIDE.spots;
      const [x, z] = [other.x + Math.sin(angle) * BESIDE.away, other.z + Math.cos(angle) * BESIDE.away];
      const y = land.floorHeight(x, z, other.y + ROOM);
      if (land.isBlocked(x, z) || land.isDeep(x, z) || Math.abs(y - other.y) > ROOM) continue;
      if (isReachable(land, x, y, z)) return { x, y, z, yaw: angle + Math.PI, speed: 0, grounded: true };
    }
    return { ...other, speed: 0 };
  }

  handle(id: string, event: Exclude<ClientEvent, { type: 'join' }>) {
    const member = this.members.get(id);
    if (!member) return;
    const { player } = member;
    if (event.type === 'awake' || member.heardAt !== null) member.heardAt = this.now();
    if (member.isAway) this.setAway(member, false);

    switch (event.type) {
      case 'move': {
        const pose = member.flies ? event.pose : onFoot(event.pose);
        const distance = Math.hypot(pose.x - player.pose.x, pose.z - player.pose.z);
        const isAllowed = (member.flies ? isInFlight : isReachable)(this.land, pose.x, pose.y, pose.z);
        const isFree = member.flies || isWashedAshore(this.land, player.pose, pose);
        if (!isAllowed || !(isFree || member.distance.spend(distance, this.now()))) {
          member.send({ type: 'correct', pose: player.pose });
          return;
        }
        player.pose = pose;
        if (distance > 0 || !pose.grounded) {
          player.emote = player.dance = null;
          this.dropLine(member);
          this.takeOff(player);
        }
        const seated = this.tables.seatOf(id);
        if (seated && !this.tables.isAt(pose, seated.at, seated.seat)) this.tables.getUp(id);
        member.movedAt = this.turn;
        return;
      }
      case 'emote':
        if (!member.emotes.take(this.now())) return;
        // Fishing and cooking go on while sitting down and getting up
        if (event.emote !== null && event.emote !== 'sit') {
          this.dropLine(member);
          this.takeOff(player);
          this.dropBall(player);
        }
        player.emote = isLasting(event.emote) ? event.emote : null;
        player.dance = event.emote === 'dance' ? this.dance(event.seed ?? 0) : null;
        member.opensFor = event.emote === 'openArms' ? (event.to ?? null) : null;
        this.broadcast(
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
        return;
      case 'look':
        if (!member.looks.take(this.now())) return;
        player.look = event.look;
        this.broadcast({ type: 'look', id, look: event.look }, id);
        return;
      case 'floatie':
      case 'light':
      case 'afk':
        if (!member.emotes.take(this.now())) return;
        player[event.type] = event.on;
        this.broadcast({ type: event.type, id, on: event.on }, id);
        return;
      case 'time':
      case 'weather':
      case 'season':
      case 'rule':
        if (!(member.mayChange || player.isCampModerator) || !member.emotes.take(this.now())) return;
        this.note({ player: id, account: member.account }, (now) => {
          this.sky = changeSky(this.sky, event, now, this.today());
          this.broadcast(this.changed(id, event));
          // The others only see what it's like now
          if (member.hidden) this.broadcast({ type: 'camp', ...this.skyParts }, id);
        });
        return;
      case 'details':
        if (!isSizeFor(this.about, event.details.size) || !(this.isDecidedBy(member) || player.isCampModerator)) return;
        if (!member.emotes.take(this.now())) return;
        this.note({ player: id, account: member.account }, () =>
          this.decide(
            player.isOwner
              ? { ...this.about, ...event.details }
              : (this.owner === 'nobody' ? changedAtHub : changedByHelper)(this.about, event.details),
          ),
        );
        return;
      case 'cast':
        this.cast(member, event.at);
        return;
      case 'reel':
        this.reel(member);
        return;
      case 'release':
        this.release(member, event.at);
        return;
      case 'cook':
        if (member.emotes.take(this.now())) this.cook(player, event.food);
        return;
      case 'respawn':
        if (member.emotes.take(this.now())) this.putAt(member, this.spawnPose());
        return;
      case 'kindle':
        if (!member.hidden && member.emotes.take(this.now())) this.kindle(player);
        return;
      case 'take':
        this.takeOff(player);
        return;
      case 'eat':
        if (player.snack && player.snack.taken !== null) this.serve(player, null, 'eat');
        return;
      case 'offer':
        if (member.emotes.take(this.now())) this.offer(member, event.to);
        return;
      case 'accept':
        this.accept(player, event.from);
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
        this.scoop(member);
        return;
      case 'throw':
        this.throwBall(member, event);
        return;
      case 'splat':
        this.splat(member, event.to);
        return;
      case 'touch':
        if (member.emotes.take(this.now())) this.touch(player, event);
        return;
      case 'chat':
        this.stopTyping(member);
        if (!member.chats.take(this.now())) return;
        this.say(member, event);
        return;
      case 'roll':
        // As often as they can write, as it ends up between the messages
        if (!member.hidden && member.chats.take(this.now())) this.roll(player, event.of);
        return;
      case 'typing':
        // Whoever writes to someone else now has stopped writing to the first one
        this.stopTyping(member);
        if (event.on && member.typing.take(this.now())) this.startTyping(member, event.to);
    }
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
    this.burnDown();
    this.findAway();
    this.games?.goOn();
    const { time, season } = this.sky;
    this.sky = turnSeason(correctSky(this.sky, this.time, this.today()), this.time, this.today());
    const { campTime, campSeason } = this.skyParts;
    if (campTime !== time) this.broadcast({ type: 'time', id: null, campTime, set: false });
    if (campSeason !== season) this.broadcast({ type: 'season', id: null, campSeason, change: campSeason.season });
  }

  /** Games that stand still can't say that their players doze, so whoever isn't heard of anymore does. */
  private findAway() {
    const now = this.now();
    const { weather, season } = this.sky;
    const isWet = TOO_WET.includes(weatherAt(weather, season.season, this.time));
    for (const member of this.members.values()) {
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

  /** Lets fish bite, and get away again. */
  letBite() {
    const now = this.now();
    for (const [id, { line }] of this.members) {
      if (!line) continue;
      if (line.until !== null && now > line.until + SLACK) {
        line.until = null;
        line.bites = now + between(this.random, ...PATIENCE);
      } else if (line.until === null && now >= line.bites) {
        line.until = now + BITE_TIME;
        this.broadcast({ type: 'bite', id });
      }
    }
  }

  private sitDown(member: Member, { table, seat, game }: Extract<ClientEvent, { type: 'sit-down' }>) {
    const { player } = member;
    if (!member.hidden && this.tables.isAt(player.pose, table, seat) && this.tables.sit(player.id, table, seat, game)) {
      this.dropLine(member);
      this.takeOff(player);
      this.dropBall(player);
      return;
    }
    // Someone else was faster
    this.showTable(player.id, table);
  }

  /** Tells someone who sits at a table, which they may have thought is different. */
  showTable(id: string, table: number) {
    const state = this.tables.states[table];
    if (state) this.members.get(id)?.send({ type: 'table', table, state });
  }

  /** Who sits across from a seat. */
  across({ table, seat }: { table: number; seat: Seat }) {
    return this.tables.states[table]?.seats[otherSeat(seat)] ?? null;
  }

  private cast(member: Member, at: Point) {
    const { player } = member;
    const { x, z } = player.pose;
    const isAllowed =
      player.pose.grounded &&
      !player.carries &&
      !player.snack &&
      hasFish(this.land, at) &&
      Math.hypot(at.x - x, at.z - z) < CAST_REACH + 1;
    if (!isAllowed || !member.emotes.take(this.now())) {
      member.send({ type: 'fishing', id: player.id, at: null });
      return;
    }
    if (player.emote !== 'sit') player.emote = player.dance = null;
    this.dropBall(player);
    player.fishing = at;
    member.line = { bites: this.now() + between(this.random, ...PATIENCE), until: null };
    this.broadcast({ type: 'fishing', id: player.id, at }, player.id);
  }

  private reel(member: Member) {
    const { line, player } = member;
    if (!line) {
      // They still see one, and would never get rid of it
      member.send({ type: 'fishing', id: player.id, at: null });
      return;
    }
    member.line = player.fishing = null;
    const caught = line.until !== null && this.now() <= line.until + SLACK ? pickCatch(this.random) : null;
    player.carries = caught;
    this.broadcast({ type: 'catch', id: player.id, catch: caught });
  }

  private release({ player }: Member, at: Point) {
    const { x, z } = player.pose;
    if (!player.carries || Math.hypot(at.x - x, at.z - z) > CAST_REACH + 1) return;
    player.carries = null;
    this.broadcast({ type: 'release', id: player.id, at }, player.id);
  }

  private burns(fire: number) {
    return fire === 0 || this.fires.has(fire);
  }

  private kindle({ pose }: Player) {
    const fire = this.land.fireNear(pose.x, pose.z);
    const index = this.land.fires.indexOf(fire);
    const near = Math.hypot(pose.x - fire.x, pose.z - fire.z) < KINDLE_REACH;
    if (!near || !pose.grounded || this.burns(index)) return;
    this.fires.set(index, this.now());
    this.broadcast({ type: 'fire', fire: index, lit: true });
  }

  /** Smaller fires go out a while after everyone has left. */
  private burnDown() {
    const now = this.now();
    for (const [index, seen] of this.fires) {
      const fire = this.land.fires[index];
      const isKept = this.members
        .values()
        .some(
          ({ player: { pose }, hidden }) => !hidden && fire && Math.hypot(pose.x - fire.x, pose.z - fire.z) < KEPT.near,
        );
      if (isKept) this.fires.set(index, now);
      else if (now - seen > KEPT.after) {
        this.fires.delete(index);
        this.broadcast({ type: 'fire', fire: index, lit: false });
      }
    }
  }

  private cook(player: Player, food: Food | 'catch') {
    const { x, z } = player.pose;
    const fire = this.land.fireNear(x, z);
    const near = Math.hypot(x - fire.x, z - fire.z) < COOK_REACH && this.burns(this.land.fires.indexOf(fire));
    const what = food === 'catch' ? player.carries : food;
    if (!near || !player.pose.grounded || player.fishing || player.snack || !what) return;
    // Something else on the rod would be in the way
    if (player.carries && (food !== 'catch' || !isEdible(player.carries))) return;
    if (player.emote !== 'sit') player.emote = player.dance = null;
    player.carries = null;
    this.dropBall(player);
    this.serve(player, { food: what, since: this.time, taken: null }, 'cook');
  }

  private takeOff(player: Player) {
    const { snack } = player;
    if (snack && snack.taken === null) this.serve(player, { ...snack, taken: this.time }, 'take');
  }

  /** Nobody gets anything put into their paws: they have to take it. */
  private offer(member: Member, to: string) {
    const other = this.members.get(to);
    if (!other || other.hidden || member.hidden || !this.canHand(member.player, other.player)) return;
    member.offer = { to, until: this.now() + OFFER_TIME };
    for (const { send } of [member, other]) send({ type: 'offer', id: member.player.id, to });
  }

  private accept(player: Player, from: string) {
    const giver = this.members.get(from);
    if (giver?.offer?.to !== player.id || this.now() > giver.offer.until + SLACK) return;
    if (giver.hidden || this.isHidden(player.id)) return;
    const { snack } = giver.player;
    if (!snack || !this.canHand(giver.player, player)) return;
    this.dropBall(player);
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

  private serve(
    player: Player,
    snack: Snack | null,
    how: Extract<ServerEvent, { type: 'snack' }>['how'],
    other?: string,
  ) {
    player.snack = snack;
    // What they offered isn't there anymore
    const member = this.members.get(player.id);
    if (member) member.offer = null;
    this.broadcast({ type: 'snack', id: player.id, snack, how, ...(other && { other }) });
  }

  private scoop(member: Member) {
    const { player } = member;
    if (player.snowball) return;
    const isFree = !player.fishing && !player.carries && !player.snack && player.pose.grounded;
    if (!isFree || !hasSnow(this.land, this.sky.season.season, player.pose) || !member.snow.take(this.now())) {
      member.send({ type: 'snowball', id: player.id, on: false });
      return;
    }
    if (player.emote !== 'sit') player.emote = player.dance = null;
    player.snowball = true;
    this.broadcast({ type: 'snowball', id: player.id, on: true }, player.id);
  }

  private throwBall(member: Member, { from, velocity }: Throw) {
    const { player } = member;
    if (!player.snowball) return;
    player.snowball = false;
    const ball = { from, velocity };
    if (!canThrow(ball, player.pose)) {
      this.broadcast({ type: 'snowball', id: player.id, on: false }, player.id);
      return;
    }
    const now = this.now();
    member.thrown = [...member.thrown.filter(({ at }) => now - at < LONGEST_THROW * 1000), { ball, at: now }];
    this.broadcast({ type: 'throw', id: player.id, ...ball }, player.id);
  }

  /** Who throws one sees best whom it hits. Here it only has to be possible. */
  private splat(member: Member, to: string) {
    const other = this.members.get(to);
    if (!other || other === member || other.hidden || member.hidden) return;
    const now = this.now();
    const hit = member.thrown.find(({ ball, at }) => mayHit(ball, (now - at + SLACK) / 1000, other.player.pose));
    if (!hit) return;
    member.thrown = member.thrown.filter((one) => one !== hit);
    this.broadcast({ type: 'splat', id: member.player.id, to }, member.player.id);
  }

  private dropBall(player: Player) {
    if (!player.snowball) return;
    player.snowball = false;
    this.broadcast({ type: 'snowball', id: player.id, on: false }, player.id);
  }

  private dropLine(member: Member) {
    const { player } = member;
    if (!member.line) return;
    member.line = player.fishing = null;
    this.broadcast({ type: 'fishing', id: player.id, at: null }, player.id);
  }

  /** Tells everyone who moved since they last heard of them, less often for those who are far away. */
  sendMoves() {
    const { time, turn } = this;
    for (const member of this.members.values()) {
      const { x, z } = member.player.pose;
      const moves: [number, Pose][] = [];
      for (const [id, { player, movedAt, since, hidden }] of this.members) {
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

  /** Whether a whisper gets to someone. One to someone unseen only does as an answer, or it would tell that they are here. */
  reaches(from: string, to: string) {
    const other = this.members.get(to);
    return other !== undefined && (!other.hidden || other.whispersTo.has(from));
  }

  private say(
    { player: { id, name }, send, hidden, whispersTo }: Member,
    { text, to, action }: Extract<ClientEvent, { type: 'chat' }>,
  ) {
    if (to === undefined) {
      // They would give away that they are here
      if (hidden) return;
      this.broadcast({ type: 'chat', id, name, text, ...(action && { action }) });
      return;
    }
    const other = this.members.get(to);
    if (!other || to === id || !this.reaches(id, to)) return;
    if (hidden) whispersTo.add(to);
    for (const tell of [send, other.send]) tell({ type: 'chat', id, name, text, to });
  }

  private roll({ id, name }: Player, of: Roll) {
    this.broadcast({ type: 'roll', id, name, of, side: 1 + Math.floor(this.random() * ROLLS[of]) });
  }

  private startTyping(member: Member, to: string | undefined) {
    const { id } = member.player;
    if (member.hidden || to === id || (to !== undefined && !this.reaches(id, to))) return;
    member.typesTo = to === undefined ? 'everyone' : { id: to };
    this.tellTyping(member, true);
  }

  private stopTyping(member: Member) {
    if (!member.typesTo) return;
    this.tellTyping(member, false);
    member.typesTo = null;
  }

  private tellTyping({ player: { id }, typesTo }: Member, on: boolean) {
    const event: ServerEvent = { type: 'typing', id, on };
    if (typesTo === 'everyone') this.broadcast(event, id);
    else if (typesTo) this.members.get(typesTo.id)?.send(event);
  }

  private touch(player: Player, { touch, to, seed }: Extract<ClientEvent, { type: 'touch' }>) {
    const { player: other, opensFor } = this.members.get(to) ?? {};
    if (!other || other === player || this.isHidden(player.id) || this.isHidden(to)) return;
    const [a, b] = [player.pose, other.pose];
    if (Math.hypot(a.x - b.x, a.y - b.y, a.z - b.z) > TOUCH_REACH) return;
    this.dropBall(player);
    if (touch === 'pat') {
      player.emote = player.dance = null;
      this.broadcast({ type: 'emote', id: player.id, emote: 'pat', dance: null, to, seed }, player.id);
      return;
    }
    // Nobody gets hugged who doesn't want to be, or not by them
    if (other.emote !== 'openArms' || opensFor !== player.id) return;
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
    const about = 'id' in event ? event.id : null;
    const isSecret = about !== null && this.isHidden(about);
    for (const [id, member] of this.members) {
      if (id !== except && (!isSecret || id === about)) member.send(event);
    }
  }

  /** The lowest one that nobody has. */
  private freeNumber(hidden: boolean) {
    const taken = new Set([...this.members.values()].map(({ player }) => player.number));
    let number = hidden ? UNSEEN : 0;
    while (taken.has(number)) number++;
    return number;
  }

  /** Somewhere around the fire in the middle, where nobody else is. */
  private spawnPose(others: readonly Point[] = [...this.members.values()].map(({ player }) => player.pose)): Pose {
    const { land } = this;
    const isFree = (x: number, z: number, room: number) =>
      !land.isBlocked(x, z) &&
      land.terrainHeight(x, z) >= 0.3 &&
      others.every((other) => Math.hypot(other.x - x, other.z - z) >= room);
    let spot: Point | null = null;
    for (let i = 0; i < SPOTS * 2 && !spot; i++) {
      const { x, z } = beside(
        CAMPFIRE,
        this.random() * Math.PI * 2,
        between(this.random, AROUND.least, land.clearing - AROUND.edge),
      );
      if (isFree(x, z, i < SPOTS ? APART : ROOM)) spot = { x, z };
    }
    // It's crowded there: as close as there's room
    for (let i = 0; i < SPOTS && !spot; i++) {
      const [turned, out] = [i * GOLDEN, APART * Math.sqrt(i)];
      const x = land.spawn.x + Math.cos(turned) * out;
      const z = land.spawn.z + Math.sin(turned) * out;
      if (isFree(x, z, ROOM)) spot = { x, z };
    }
    const { x, z } = spot ?? land.spawn;
    // Facing the fire
    return { x, y: land.floorHeight(x, z), z, yaw: Math.atan2(-x, -z), speed: 0, grounded: true };
  }
}
