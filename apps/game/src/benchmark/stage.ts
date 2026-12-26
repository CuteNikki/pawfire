import {
  aimAt,
  createRandom,
  emptyTable,
  EVERYONES_CAMP,
  firstGame,
  FOODS,
  openSky,
  packMoves,
  randomLook,
  readMoves,
  SEND_RATE,
  SNOWBALL,
  tablesOn,
  type CampAbout,
  type Emote,
  type Look,
  type Player,
  type Point,
  type Pose,
  type ServerEvent,
} from '@campfire/shared';
import { land } from '@/game/here';
import type { Handlers, Line } from '@/net/connection';

/** Makes the same players do the same things every time. */
const SEED = 7;
/** What the camp's clock begins with, in ms, and what the calendar says. */
const CLOCK = 1_000_000;
const TODAY = new Date(2026, 7, 15);

/** How far from the fire the first ones are, in metres, how much further the others, and how far they are turned from each other. */
const RING = { from: 3, each: 1, turn: 2.4 };
/** How long someone takes to walk around the fire, in seconds. */
const LAP = 60;
/** How many different things they do: every third of them walks. */
const DOES = ['walk', 'sit', 'dance', 'walk', 'stand', 'cook'] as const;

/** How often everyone hears how good the others' connections are, in seconds, and how long those take at most, in ms. */
const PINGS = { every: 3, most: 300 };

/** How often something happens in a busy camp, for every player and second. */
const OFTEN = { chat: 0.04, emote: 0.08, snowball: 0.06, light: 0.03, floatie: 0.01 };
/** How long everyone takes to write a message if that's all they do, in seconds. */
const WRITES = 3;
const SHORT_EMOTES = ['wave', 'cheer', 'laugh', 'love', 'kiss', 'gasp'] as const satisfies Emote[];
const NAMES = ['Maple', 'Biscuit', 'Pebble', 'Clover', 'Mochi', 'Ember', 'Willow', 'Pumpkin', 'Hazel', 'Noodle'];
const WORDS = [
  'Hi everyone!',
  'Who wants a marshmallow?',
  'Look at the lights over there',
  'I caught a really big fish today, you should have seen it',
  'brb',
  'Anyone up for a game at the table by the fire?',
  'haha',
];

/** Where someone stands around the fire, or is by now if they walk. */
function placeOf(i: number, laps: number): Pose {
  const away = RING.from + Math.sqrt(i) * RING.each;
  const turn = i * RING.turn + laps * Math.PI * 2;
  const [x, z] = [Math.cos(turn) * away, Math.sin(turn) * away];
  const speed = laps ? (Math.PI * 2 * away) / LAP : 0;
  // Along the circle, or towards the fire
  const yaw = laps ? Math.atan2(-Math.sin(turn), Math.cos(turn)) : Math.atan2(-x, -z);
  return { x, y: land.floorHeight(x, z), z, yaw, speed, grounded: true };
}

/** Acts like the server and everyone at a camp, without either, for the game to have the same to do each time. */
export class Stage implements Line {
  readonly delay = null;
  /** The camp that the next `arrive` goes to, how many others are there, and where the player will be. */
  about: CampAbout = EVERYONES_CAMP;
  count = 0;
  at: Pose | null = null;
  /** Whether everyone writes, throws snowballs and so on. */
  isBusy = false;
  /** Whether all of them write, one after the other. */
  isWriting = false;
  private handlers: Handlers | null = null;
  private others: Player[] = [];
  private random = createRandom(SEED);
  private ticks: ReturnType<typeof setInterval> | undefined;
  /** How many ticks there have been. */
  private turn = 1;
  private you = '';
  /** How many messages there have been, and how much of the next one is written. */
  private written = 0;

  constructor(private look: Look) {}

  /** What the session calls to go to a camp. */
  open = (handlers: Handlers): Line => {
    this.handlers = handlers;
    // Nothing answers at once
    setTimeout(() => this.tell(this.welcome()));
    clearInterval(this.ticks);
    this.ticks = setInterval(() => this.tick(), 1000 / SEND_RATE);
    return this;
  };

  /** Whatever the player does stays between them and the game. */
  send() {}
  ping() {}
  close() {}
  end() {
    clearInterval(this.ticks);
    this.handlers = null;
  }

  get time() {
    return CLOCK + performance.now();
  }

  tell(event: ServerEvent) {
    this.handlers?.event(event);
  }

  /** Puts the player somewhere. */
  put(pose: Pose) {
    this.tell({ type: 'correct', pose });
  }

  /** Has them fly, or not anymore. */
  fly(flying: boolean) {
    this.tell({ type: 'ghost', hidden: false, flying });
  }

  /** What the others go by. */
  get ids() {
    return this.others.map(({ id }) => id);
  }

  /** Someone writes something. */
  private chat(i: number) {
    const from = this.others[i % this.others.length];
    const text = WORDS[i % WORDS.length] ?? '';
    if (from) this.tell({ type: 'chat', id: from.id, name: from.name, text });
  }

  private welcome(): ServerEvent {
    this.random = createRandom(SEED);
    // Someone new each time, as after the game was closed
    this.you = `you-${Math.round(performance.now())}`;
    this.others = Array.from({ length: this.count }, (_, i) => this.makeOther(i));
    const { heading, spawn } = land;
    const pose = this.at ?? {
      ...spawn,
      y: land.floorHeight(spawn.x, spawn.z),
      yaw: heading,
      speed: 0,
      grounded: true,
    };
    const you = { ...this.makePlayer(0), id: this.you, name: 'You', look: this.look, pose };
    const { time, weather, season } = openSky(this.time, TODAY, createRandom(SEED));
    return {
      type: 'welcome',
      time: this.time,
      you: this.you,
      players: [you, ...this.others],
      about: this.about,
      mayChange: false,
      campTime: { ...time, moves: false },
      campWeather: { ...weather, picked: 'clear', auroras: 'never' },
      campSeason: { ...season, moves: false },
      lit: land.fires.map((_, i) => i),
      tables: tablesOn(land.props).map((table) => emptyTable(firstGame(table))),
    };
  }

  private makePlayer(number: number): Player {
    return {
      id: `other-${number}`,
      number,
      name: `${NAMES[number % NAMES.length]} ${number}`,
      isOwner: false,
      role: null,
      look: this.look,
      pose: placeOf(number, 0),
      emote: null,
      dance: null,
      floatie: false,
      light: false,
      fishing: null,
      carries: null,
      snack: null,
      snowball: false,
    };
  }

  private makeOther(i: number): Player {
    const player = { ...this.makePlayer(i + 1), look: randomLook(this.random) };
    const does = DOES[i % DOES.length];
    if (does === 'sit') player.emote = 'sit';
    if (does === 'dance') Object.assign(player, { emote: 'dance', dance: { seed: i, since: this.time } });
    if (does === 'cook')
      player.snack = { food: FOODS[i % FOODS.length] ?? FOODS[0], since: this.time - i * 100, taken: null };
    player.light = i % 5 === 0;
    return player;
  }

  /** What the server sends all the time, packed and read again as if it came from there. */
  private tick() {
    if (this.turn++ % (PINGS.every * SEND_RATE) === 0) {
      const delays = [this.you, ...this.ids].map((id) => [id, this.random() * PINGS.most]);
      this.tell({ type: 'pings', pings: Object.fromEntries(delays) as Record<string, number> });
    }
    const laps = performance.now() / 1000 / LAP;
    const moves = this.others.flatMap(({ number, pose }, i): [number, Pose][] => {
      if (DOES[i % DOES.length] !== 'walk') return [];
      Object.assign(pose, placeOf(number, laps));
      return [[number, pose]];
    });
    if (moves.length) this.tell(readMoves(packMoves({ time: this.time, moves }).buffer));
    if (this.isWriting) {
      const before = Math.floor(this.written);
      this.written += this.count / WRITES / SEND_RATE;
      for (let i = before; i < Math.floor(this.written); i++) this.chat(i);
    }
    if (this.isBusy) this.others.forEach((player, i) => this.act(player, i));
  }

  private act(player: Player, i: number) {
    const { id } = player;
    const happens = (what: keyof typeof OFTEN) => this.random() < OFTEN[what] / SEND_RATE;
    if (happens('chat')) this.chat(i);
    if (happens('emote') && !player.emote) {
      const emote = SHORT_EMOTES[Math.floor(this.random() * SHORT_EMOTES.length)] ?? 'wave';
      this.tell({ type: 'emote', id, emote, dance: null });
    }
    if (happens('light')) {
      player.light = !player.light;
      this.tell({ type: 'light', id, on: player.light });
    }
    if (happens('floatie')) {
      player.floatie = !player.floatie;
      this.tell({ type: 'floatie', id, on: player.floatie });
    }
    if (happens('snowball') && !player.snack) this.throwAt(player, this.others[Math.floor(this.random() * this.count)]);
  }

  private throwAt(player: Player, other: Player | undefined) {
    if (!other || other === player || player.snowball) return;
    const { id } = player;
    player.snowball = true;
    this.tell({ type: 'snowball', id, on: true });
    setTimeout(() => {
      player.snowball = false;
      const above = ({ x, y, z }: Pose) => ({ x, y: y + SNOWBALL.high, z });
      const from = above(player.pose);
      const velocity = aimAt(from, above(other.pose));
      if (velocity) this.tell({ type: 'throw', id, from, velocity });
      else this.tell({ type: 'snowball', id, on: false });
    }, SNOWBALL.scoop * 1000);
  }
}

/** Someone who stands at a spot and looks a way, in radians. */
export const standing = ({ x, z }: Point, yaw: number): Pose => ({
  x,
  y: land.floorHeight(x, z),
  z,
  yaw,
  speed: 0,
  grounded: true,
});
