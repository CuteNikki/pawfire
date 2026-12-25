import {
  between,
  BITE_TIME,
  CAST_REACH,
  changeTime,
  correctTime,
  DAY_LENGTH,
  daysAt,
  DistanceBudget,
  floorHeight,
  hasFish,
  isDeep,
  isLasting,
  isReachable,
  MAX_PLAYERS,
  MINUTE,
  MORNING,
  pickCatch,
  seasonAfter,
  seasonOn,
  setSpells,
  shoreNear,
  SPAWN,
  SPELL,
  TOUCH_REACH,
  weatherAt,
  type CampSeason,
  type CampTime,
  type CampWeather,
  type ClientEvent,
  type Dance,
  type Pace,
  type Player,
  type Point,
  type Pose,
  type RuleChange,
  type Season,
  type ServerEvent,
  type Touch,
  type WeatherChange,
} from '@campfire/shared';

import { RateLimit } from './rate-limit';

interface Member {
  player: Player;
  send: (event: ServerEvent) => void;
  distance: DistanceBudget;
  chats: RateLimit;
  emotes: RateLimit;
  looks: RateLimit;
  moved: boolean;
  /** When the next fish bites, and until when one hangs on the line. */
  line: { bites: number; until: number | null } | null;
}

/** What a camp has to remember. The times in it are on the server's clock, and on the calendar's once it's saved. */
export interface CampState {
  time: CampTime;
  weather: CampWeather;
  season: CampSeason;
  seasonStart: number;
}

/** How long fish take to bite, in ms. */
const PATIENCE = [3500, 11_000] as const;
/** How often someone can change how they look, with the window in ms. Clients send it once they've settled on one. */
const LOOKS = { most: 10, window: 5000 };
/** A reel that comes this late may only have been slow to get here, in ms. */
const SLACK = 300;
/** When northern lights are at their best. */
const AURORA_HOUR = 23;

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
  private campTime: CampTime;
  private campWeather: CampWeather;
  private campSeason: CampSeason;
  /** Which of the camp's days the season began on. */
  private seasonStart = 0;

  /** `now` is a clock in ms and `today` a calendar, which tests replace. */
  constructor(
    private now: () => number = () => performance.now(),
    private random: () => number = Math.random,
    private today: () => Date = () => new Date(),
  ) {
    const seed = () => Math.floor(this.random() * 2 ** 31);
    this.campTime = { hour: MORNING, since: this.time, moves: true, length: DAY_LENGTH, zone: null, seed: seed() };
    this.campWeather = {
      picked: null,
      seed: seed(),
      length: SPELL,
      spell: 0,
      since: this.time,
      auroras: 'rare',
    };
    this.campSeason = { season: seasonOn(this.today()), moves: true, days: null };
  }

  get state(): CampState {
    const { campTime: time, campWeather: weather, campSeason: season, seasonStart } = this;
    return { time, weather, season, seasonStart };
  }

  /** The same for another day, when the server's clock has started over. */
  saved(): CampState {
    const { time, weather, ...rest } = this.state;
    const shift = this.today().getTime() - this.time;
    return {
      ...rest,
      time: { ...time, since: time.since + shift },
      weather: { ...weather, since: weather.since + shift },
    };
  }

  /** Makes it what it was, with everything having gone on since then. */
  restore({ time, weather, season, seasonStart }: Partial<CampState>) {
    const shift = this.time - this.today().getTime();
    if (time) this.campTime = { ...this.campTime, ...time, since: time.since + shift };
    if (weather) this.campWeather = { ...this.campWeather, ...weather, since: weather.since + shift };
    if (season) this.campSeason = { ...this.campSeason, ...season };
    this.seasonStart = seasonStart ?? this.seasonStart;
    const { campTime, campWeather, campSeason } = this;
    this.broadcast({ type: 'camp', campTime, campWeather, campSeason });
  }

  get size() {
    return this.members.size;
  }

  get isFull() {
    return this.members.size >= MAX_PLAYERS;
  }

  join(id: string, event: Extract<ClientEvent, { type: 'join' }>, send: Member['send']) {
    const pose = event.at && isReachable(event.at.x, event.at.y, event.at.z) ? event.at : this.spawnPose();
    const player: Player = {
      id,
      name: event.name,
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
      campTime: this.campTime,
      campWeather: this.campWeather,
      campSeason: this.campSeason,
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
      // Anyone can, until camps belong to someone
      case 'time':
        if (!member.emotes.take(this.now())) return;
        this.campTime = changeTime(this.campTime, event, this.time, this.today());
        this.broadcast({
          type: 'time',
          id,
          campTime: this.campTime,
          set: event.hour !== undefined || event.zone !== undefined,
        });
        return;
      case 'weather': {
        if (!member.emotes.take(this.now())) return;
        this.setWeather(event.change);
        const { campWeather, campTime } = this;
        this.broadcast({ type: 'weather', id, campWeather, campTime, change: event.change });
        return;
      }
      case 'season': {
        if (!member.emotes.take(this.now())) return;
        this.setSeason(event.change);
        this.broadcast({ type: 'season', id, campSeason: this.campSeason, change: event.change });
        return;
      }
      case 'rule': {
        if (!member.emotes.take(this.now())) return;
        this.setRule(event);
        const { campTime, campWeather, campSeason } = this;
        this.broadcast({ ...event, id, campTime, campWeather, campSeason });
        return;
      }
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

  private setWeather(change: WeatherChange) {
    if (change === 'aurora') {
      this.campTime = changeTime(this.campTime, { hour: AURORA_HOUR, aurora: true }, this.time, this.today());
      change = 'clear';
      if (this.campWeather.auroras === 'never') this.campWeather = { ...this.campWeather, auroras: 'rare' };
    }
    const now = weatherAt(this.campWeather, this.campSeason.season, this.time);
    this.campWeather = { ...this.campWeather, picked: change === 'go' ? null : change === 'stop' ? now : change };
  }

  private setSeason(change: Season | Pace) {
    const { season, days } = this.campSeason;
    this.seasonStart = daysAt(this.campTime, this.time);
    if (change !== 'go') this.campSeason = { season: change === 'stop' ? season : change, moves: false, days };
    // With days of its own, a camp goes on from the season it has
    else this.campSeason = { season: days === null ? seasonOn(this.today()) : season, moves: true, days };
  }

  private setRule({ rule, value }: RuleChange) {
    switch (rule) {
      case 'timeCycle':
        this.campTime = changeTime(this.campTime, { moves: value }, this.time);
        return;
      case 'dayMinutes':
        this.campTime = changeTime(this.campTime, { length: value * MINUTE }, this.time);
        return;
      case 'weatherCycle':
        this.setWeather(value ? 'go' : 'stop');
        return;
      case 'weatherMinutes':
        this.campWeather = setSpells(this.campWeather, value * MINUTE, this.time);
        return;
      case 'auroras':
        this.campWeather = { ...this.campWeather, auroras: value };
        return;
      case 'seasonDays':
        this.campSeason = { ...this.campSeason, days: value };
        if (this.campSeason.moves) this.setSeason('go');
        return;
      case 'seasonCycle':
        this.setSeason(value ? 'go' : 'stop');
    }
  }

  /** Keeps the clock right while it follows a real one. */
  correctTime() {
    const campTime = correctTime(this.campTime, this.time, this.today());
    if (campTime === this.campTime) return;
    this.campTime = campTime;
    this.broadcast({ type: 'time', id: null, campTime, set: false });
  }

  /** Goes on to the next season once its day has come. */
  turnSeason() {
    const { season: last, moves, days } = this.campSeason;
    if (!moves) return;
    const today = daysAt(this.campTime, this.time);
    const isOver = days !== null && today >= this.seasonStart + days;
    const season = days === null ? seasonOn(this.today()) : isOver ? seasonAfter(last) : last;
    if (season === last) return;
    this.seasonStart = today;
    this.campSeason = { season, moves, days };
    this.broadcast({ type: 'season', id: null, campSeason: this.campSeason, change: season });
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
