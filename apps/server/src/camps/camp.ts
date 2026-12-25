import {
  between,
  BITE_TIME,
  CAST_REACH,
  changeSky,
  correctSky,
  DistanceBudget,
  EVERYONES_CAMP,
  floorHeight,
  hasFish,
  isDeep,
  isLasting,
  isReachable,
  openSky,
  pickCatch,
  shiftSky,
  shoreNear,
  SPAWN,
  TOUCH_REACH,
  turnSeason,
  type CampAbout,
  type CampDetails,
  type ClientEvent,
  type Dance,
  type Player,
  type Point,
  type Pose,
  type ServerEvent,
  type Sky,
  type SkyChange,
  type Touch,
} from '@campfire/shared';

import { RateLimit } from '../rate-limit';

interface Member {
  player: Player;
  /** Whether they can change what the camp is like. */
  mayChange: boolean;
  send: (event: ServerEvent) => void;
  distance: DistanceBudget;
  chats: RateLimit;
  emotes: RateLimit;
  looks: RateLimit;
  moved: boolean;
  /** When the next fish bites, and until when one hangs on the line. */
  line: { bites: number; until: number | null } | null;
}

/** How long fish take to bite, in ms. */
const PATIENCE = [3500, 11_000] as const;
/** How often someone can change how they look, with the window in ms. Clients send it once they've settled on one. */
const LOOKS = { most: 10, window: 5000 };
/** A reel that comes this late may only have been slow to get here, in ms. */
const SLACK = 300;

/** Whose camp it is: an account's, nobody's, or anyone's on a server without accounts. */
export type Owner = { account: string } | 'nobody' | 'anyone';

/** Whether someone who went under comes back on the beach, which is the only way to get far at once. */
function isWashedAshore(from: Pose, to: Pose) {
  if (!isDeep(from.x, from.z) || from.y > 0) return false;
  const shore = shoreNear(from.x, from.z);
  // They may have drifted a little since they were last heard of
  return Math.hypot(to.x - shore.x, to.z - shore.z) < 3;
}

/** One island and the players on it. */
export class Camp {
  private members = new Map<string, Member>();
  /** What time, weather and season it is. */
  sky: Sky;

  /** `now` is a clock in ms and `today` a calendar, which tests replace. */
  constructor(
    private now: () => number = () => performance.now(),
    private random: () => number = Math.random,
    private today: () => Date = () => new Date(),
    public about: CampAbout = EVERYONES_CAMP,
    private owner: Owner = 'anyone',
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

  /** For its owner, who may be somewhere else. */
  change(details: CampDetails | null, changes: readonly SkyChange[]) {
    if (details) {
      this.about = { ...this.about, ...details };
      this.broadcast({ type: 'about', about: this.about });
    }
    if (!changes.length) return;
    this.sky = changes.reduce((sky, change) => changeSky(sky, change, this.time, this.today()), this.sky);
    this.broadcast({ type: 'camp', ...this.skyParts });
  }

  /** What events tell about it. */
  private get skyParts() {
    const { time: campTime, weather: campWeather, season: campSeason } = this.sky;
    return { campTime, campWeather, campSeason };
  }

  get size() {
    return this.members.size;
  }

  get isFull() {
    return this.members.size >= this.about.size;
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

  join(id: string, event: Extract<ClientEvent, { type: 'join' }>, send: Member['send'], account: string | null = null) {
    const isOwner = this.isOwnedBy(account);
    const mayChange = isOwner || this.owner === 'anyone';
    const pose = event.at && isReachable(event.at.x, event.at.y, event.at.z) ? event.at : this.spawnPose();
    const player: Player = {
      id,
      name: event.name,
      isOwner,
      look: event.look,
      pose,
      emote: null,
      dance: null,
      floatie: false,
      light: false,
      fishing: null,
      carries: null,
    };
    const now = this.now();

    this.broadcast({ type: 'joined', player });
    this.members.set(id, {
      player,
      mayChange,
      send,
      distance: new DistanceBudget(now),
      chats: new RateLimit(5, 5000, now),
      emotes: new RateLimit(8, 3000, now),
      looks: new RateLimit(LOOKS.most, LOOKS.window, now),
      moved: false,
      line: null,
    });
    send({
      type: 'welcome',
      time: this.time,
      you: id,
      players: [...this.members.values()].map((member) => member.player),
      about: this.about,
      mayChange,
      ...this.skyParts,
    });
  }

  leave(id: string) {
    if (this.members.delete(id)) this.broadcast({ type: 'left', id });
  }

  handle(id: string, event: Exclude<ClientEvent, { type: 'join' }>) {
    const member = this.members.get(id);
    if (!member) return;
    const { player } = member;

    switch (event.type) {
      case 'move': {
        const { pose } = event;
        const distance = Math.hypot(pose.x - player.pose.x, pose.z - player.pose.z);
        const isAllowed = isReachable(pose.x, pose.y, pose.z);
        if (!isAllowed || !(isWashedAshore(player.pose, pose) || member.distance.spend(distance, this.now()))) {
          member.send({ type: 'correct', pose: player.pose });
          return;
        }
        player.pose = pose;
        if (distance > 0 || !pose.grounded) {
          player.emote = player.dance = null;
          this.dropLine(member);
        }
        member.moved = true;
        return;
      }
      case 'emote':
        if (!member.emotes.take(this.now())) return;
        // Fishing goes on while sitting down and getting up
        if (event.emote !== null && event.emote !== 'sit') this.dropLine(member);
        player.emote = isLasting(event.emote) ? event.emote : null;
        player.dance = event.emote === 'dance' ? this.dance(event.seed ?? 0) : null;
        this.broadcast({ type: 'emote', id, emote: event.emote, dance: player.dance }, player.dance ? undefined : id);
        return;
      case 'look':
        if (!member.looks.take(this.now())) return;
        player.look = event.look;
        this.broadcast({ type: 'look', id, look: event.look }, id);
        return;
      case 'floatie':
      case 'light':
        if (!member.emotes.take(this.now())) return;
        player[event.type] = event.on;
        this.broadcast({ type: event.type, id, on: event.on }, id);
        return;
      case 'time':
      case 'weather':
      case 'season':
      case 'rule':
        if (!member.mayChange || !member.emotes.take(this.now())) return;
        this.sky = changeSky(this.sky, event, this.time, this.today());
        this.broadcast(this.changed(id, event));
        return;
      case 'details':
        // The one that's always there stays what it is
        if (!player.isOwner || !member.emotes.take(this.now())) return;
        this.about = { ...this.about, ...event.details };
        this.broadcast({ type: 'about', about: this.about });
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
      case 'touch':
        if (member.emotes.take(this.now())) this.touch(player, event.touch, event.to);
        return;
      case 'chat':
        if (!member.chats.take(this.now())) return;
        this.say(member, event.text, event.to);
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

  /** Keeps the clock right, and goes on to the next season once its day has come. */
  goOn() {
    const { time, season } = this.sky;
    this.sky = turnSeason(correctSky(this.sky, this.time, this.today()), this.time, this.today());
    const { campTime, campSeason } = this.skyParts;
    if (campTime !== time) this.broadcast({ type: 'time', id: null, campTime, set: false });
    if (campSeason !== season) this.broadcast({ type: 'season', id: null, campSeason, change: campSeason.season });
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

  private cast(member: Member, at: Point) {
    const { player } = member;
    const { x, z } = player.pose;
    const isAllowed =
      player.pose.grounded && !player.carries && hasFish(at) && Math.hypot(at.x - x, at.z - z) < CAST_REACH + 1;
    if (!isAllowed || !member.emotes.take(this.now())) {
      member.send({ type: 'fishing', id: player.id, at: null });
      return;
    }
    if (player.emote !== 'sit') player.emote = player.dance = null;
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

  private dropLine(member: Member) {
    const { player } = member;
    if (!member.line) return;
    member.line = player.fishing = null;
    this.broadcast({ type: 'fishing', id: player.id, at: null }, player.id);
  }

  /** Tells everyone who moved since the last time. */
  sendMoves() {
    const moves: [string, Pose][] = [];
    for (const [id, member] of this.members) {
      if (!member.moved) continue;
      member.moved = false;
      moves.push([id, member.player.pose]);
    }
    if (moves.length) this.broadcast({ type: 'moves', time: this.time, moves });
  }

  private say({ player: { id, name }, send }: Member, text: string, to: string | undefined) {
    if (to === undefined) {
      this.broadcast({ type: 'chat', id, name, text });
      return;
    }
    const other = this.members.get(to);
    if (!other || to === id) return;
    for (const tell of [send, other.send]) tell({ type: 'chat', id, name, text, to });
  }

  private touch(player: Player, touch: Touch, to: string) {
    const other = this.members.get(to)?.player;
    if (!other || other === player) return;
    const [a, b] = [player.pose, other.pose];
    if (Math.hypot(a.x - b.x, a.y - b.y, a.z - b.z) > TOUCH_REACH) return;
    if (touch === 'pat') {
      player.emote = player.dance = null;
      this.broadcast({ type: 'emote', id: player.id, emote: 'pat', dance: null, to }, player.id);
      return;
    }
    // Nobody gets hugged who doesn't want to be
    if (other.emote !== 'openArms') return;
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
    for (const [id, member] of this.members) {
      if (id !== except) member.send(event);
    }
  }

  /** Spots around the spawn point, so players who join together don't stand inside each other. */
  private spawnPose(): Pose {
    const angle = this.members.size * 2.4;
    const distance = this.members.size === 0 ? 0 : 1.6;
    const x = SPAWN.x + Math.cos(angle) * distance;
    const z = SPAWN.z + Math.sin(angle) * distance;
    // Facing the fire
    return { x, y: floorHeight(x, z), z, yaw: Math.PI, speed: 0, grounded: true };
  }
}
