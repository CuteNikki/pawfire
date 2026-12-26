import * as THREE from 'three';

import { beside, EVERYONES_CAMP, SEASONS, type Point, type Pose } from '@campfire/shared';
import type { Game } from '@/game/game';
import { land } from '@/game/here';
import { SeasonNow } from '@/game/seasons';
import { WeatherNow } from '@/game/weather';
import type { Session } from '@/session';
import { QUALITIES, VOICE_DISTANCE, type Settings } from '@/settings';
import { useStore } from '@/store';

import { standing, type Stage } from './stage';
import { Voices } from './voices';

const CLEAR = { time: 'noon', weather: 'clear', season: 'summer', aurora: 'off' } as const;
/** What the sky is like for the player, whatever it is at the camp. */
type Sky = Pick<Settings, 'time' | 'weather' | 'season' | 'aurora'>;

/** The one who plays: goes to places, looks around, and changes settings. */
export class Actor {
  /** The page of the menu to show, or none. */
  onMenu: (shown: boolean) => void = () => {};

  constructor(
    readonly session: Session,
    readonly stage: Stage,
    /** What the player has chosen. */
    private chosen: Settings,
  ) {
    const controls = this.game['controls'];
    controls.direction = () => this.direction();
    controls.lean = () => (this.goal ? 1 : null);
    Object.defineProperty(controls, 'run', { get: () => this.goal !== null });
    Object.defineProperty(controls, 'hurries', { get: () => this.goal !== null });
  }

  get game(): Game {
    return this.session['game'];
  }

  /** Where they are on their way to. */
  goal: Point | null = null;
  /** There as seen from the camera, as if they pushed a stick. */
  private direction() {
    if (!this.goal) return new THREE.Vector2();
    const { x, z } = this.game.pose();
    const way = new THREE.Vector2(this.goal.x - x, this.goal.z - z).normalize();
    const { yaw } = this.game['orbit'];
    const [sin, cos] = [Math.sin(yaw), Math.cos(yaw)];
    return new THREE.Vector2(way.x * cos - way.y * sin, way.x * sin + way.y * cos);
  }

  /** Changes settings for now, without keeping them. */
  set(change: Partial<Settings>) {
    useStore.setState(({ settings }) => ({ settings: { ...settings, ...change } }));
  }
  /** Back to those the player has chosen, apart from the sky. */
  resetQuality() {
    const { resolution, shadows, shadowDistance, lamps, plants, particles, clouds, outlines, animals } = this.chosen;
    this.set({ resolution, shadows, shadowDistance, lamps, plants, particles, clouds, outlines, animals });
  }

  /** At once, with the snow and the puddles that come with it. */
  setSky(sky: Partial<Sky>) {
    this.set({ ...CLEAR, ...sky });
    this.game['weatherNow'] = new WeatherNow();
    this.game['seasonNow'] = new SeasonNow();
  }

  put(pose: Pose) {
    this.goal = null;
    this.stage.put(pose);
    this.look(pose.yaw);
  }
  /** At the fire in the middle, or another one. */
  putAt(fire: Point, away = 4) {
    const spot = beside(fire, land.heading, away);
    this.put(standing(spot, Math.atan2(fire.x - spot.x, fire.z - spot.z)));
  }

  /** Has the camera look where `yaw` points, from behind the player. */
  look(yaw: number, pitch = 0.3, distance = 5.2) {
    Object.assign(this.game['orbit'], { yaw: yaw + Math.PI, pitch, distance });
  }
  turn(by: number) {
    this.game['orbit'].yaw += by;
  }

  private voices: Voices | null = null;
  /** Everyone gets a voice for a while. The player doesn't hear them, but all the work for that is done. */
  async makeVoices() {
    this.voices ??= await Voices.make();
  }
  startTalking() {
    this.set({ voice: true, voiceVolume: 0, hearsUntil: VOICE_DISTANCE.usual });
    this.voices?.fill(this.session.voice['channels'].near, this.stage.ids);
  }
  /** They are silent again. */
  stopTalking() {
    this.session.voice['channels'].near.leave();
    this.voices?.end();
    this.voices = null;
    const { voice, voiceVolume, hearsUntil } = this.chosen;
    this.set({ voice, voiceVolume, hearsUntil });
  }

  /** Goes to a camp as after the game was closed, with this many others there. */
  async arrive(count: number, island: Partial<typeof EVERYONES_CAMP> = {}) {
    const { stage, session } = this;
    stage.count = count;
    stage.about = { ...EVERYONES_CAMP, ...island };
    session.move(null);
    while (useStore.getState().moving) await new Promise((done) => setTimeout(done));
  }
}

export interface Scene {
  name: string;
  sky?: Partial<Sky>;
  /** How long it takes until things are as they stay, and how long it's looked at then, in seconds. */
  settles?: number;
  lasts?: number;
  /** Whether it begins with the loading screen, where it's fine to wait. */
  loads?: boolean;
  /** Gets what it needs before anything is measured. Without that, the scene is left out. */
  prepare?(actor: Actor): Promise<void>;
  /** Gets there. All of that counts as arriving. */
  begin(actor: Actor): void | Promise<void>;
  /** With every frame, `since` seconds after it began and `seconds` after the last one. */
  go?(actor: Actor, since: number, seconds: number): void;
  end?(actor: Actor): void | Promise<void>;
}

/** How fast the camera turns, for all there is around the player to be seen, in radians a second. */
const TURNS = 0.5;
const lookAround = (actor: Actor, _since: number, seconds: number) => actor.turn(seconds * TURNS);
/** Runs along a way, always to the first spot that's further ahead than this, in metres. */
const AHEAD = 3;
/** How high and in how wide a circle someone flies, in metres, and how long one takes, in seconds. */
const FLIGHT = { high: 22, wide: 45, lap: 24 };
/** How often something else is picked, in seconds. */
const EVERY = { season: 0.8, tab: 0.5 };
const CROWDS = [10, 30, 60, 99];
const CROWDED = 60;
/** Everyone there can be at a camp. */
const FULL = 99;

/** Calls something as often as that, and with a number that goes up. */
function every(seconds: number, run: (actor: Actor, time: number) => void): NonNullable<Scene['go']> {
  let last = -1;
  return (actor, since) => {
    const time = Math.floor(since / seconds);
    // A scene may come twice
    if (time !== last) run(actor, time);
    last = time;
  };
}

const christmas = { time: 'night', season: 'christmas', aurora: 'on' } as const;
const hangoutOf = (kind: string) => land.hangouts.find((one) => one.kind === kind) ?? land.fires[0] ?? land.spawn;

const FIRST: Scene = {
  name: 'Camp by day',
  begin: (actor) => actor.putAt(land.fires[0] ?? land.spawn),
  go: lookAround,
};

/** Everything a player goes through, or could, in the order of how much there is to it. */
export const SCENES: readonly Scene[] = [
  FIRST,
  {
    name: 'Camp at night with a lantern',
    sky: { time: 'night' },
    begin: (actor) => {
      actor.putAt(land.fires[0] ?? land.spawn);
      actor.session.setLight(true);
    },
    go: lookAround,
    end: ({ session }) => session.setLight(false),
  },
  {
    name: 'In the woods in fall',
    sky: { time: 'evening', season: 'fall' },
    begin: (actor) => actor.putAt(hangoutOf('grove')),
    go: lookAround,
  },
  {
    name: 'Sunset at the sea',
    sky: { time: 'sunset' },
    begin: (actor) => {
      const dock = land.decks.find(({ kind }) => kind === 'dock');
      if (dock) actor.put(standing(beside(dock, dock.rotation, dock.length * 0.8), dock.rotation));
      else actor.putAt(hangoutOf('cove'));
    },
  },
  {
    name: 'Thunderstorm',
    sky: { weather: 'storm', season: 'spring' },
    begin: (actor) => actor.putAt(land.fires[0] ?? land.spawn),
    go: lookAround,
  },
  {
    name: 'Blizzard',
    sky: { weather: 'blizzard', season: 'winter' },
    begin: (actor) => actor.putAt(land.fires[0] ?? land.spawn),
    go: lookAround,
  },
  {
    name: 'Christmas with northern lights',
    sky: christmas,
    begin: (actor) => actor.putAt(land.fires[0] ?? land.spawn),
    go: lookAround,
  },
  {
    name: 'Halloween at night',
    sky: { time: 'night', season: 'halloween', weather: 'fog' },
    begin: (actor) => actor.putAt(land.fires[0] ?? land.spawn),
    go: lookAround,
  },
  {
    name: 'One season after the other',
    settles: 0,
    lasts: SEASONS.length * EVERY.season,
    begin: (actor) => actor.putAt(land.fires[0] ?? land.spawn),
    go: every(EVERY.season, (actor, time) => actor.set({ season: SEASONS[time % SEASONS.length] ?? 'summer' })),
  },
  {
    name: 'Running across the island',
    lasts: 8,
    begin: (actor) => {
      const way = longestWay();
      const [first, second] = way;
      if (first && second) actor.put(standing(first, Math.atan2(second.x - first.x, second.z - first.z)));
      actor.goal = way[1] ?? null;
    },
    go: (actor) => {
      const { x, z } = actor.game.pose();
      const way = longestWay();
      const at = way.findIndex((spot) => spot === actor.goal);
      const next = way.slice(at).find((spot) => Math.hypot(spot.x - x, spot.z - z) > AHEAD);
      if (!next) return;
      actor.goal = next;
      actor.look(Math.atan2(next.x - x, next.z - z));
    },
    end: (actor) => {
      actor.goal = null;
    },
  },
  {
    name: 'Flying above the island',
    lasts: 6,
    begin: ({ stage }) => stage.fly(true),
    go: (actor, since) => {
      const turn = (since / FLIGHT.lap) * Math.PI * 2;
      const [sin, cos] = [Math.sin(turn), Math.cos(turn)];
      const pace = (FLIGHT.wide * Math.PI * 2) / FLIGHT.lap;
      const yaw = Math.atan2(-sin, cos);
      Object.assign(actor.game['body'], { x: cos * FLIGHT.wide, y: FLIGHT.high, z: sin * FLIGHT.wide });
      // As fast as it is, and looking there, or it would only hover
      actor.game['drift'].set(-sin * pace, 0, cos * pace);
      actor.game['yaw'] = yaw;
      actor.look(yaw + 0.6, 0.45);
    },
    end: ({ stage }) => stage.fly(false),
  },
  ...CROWDS.map((count): Scene => ({
    name: `With ${count} others`,
    begin: async (actor) => {
      await actor.arrive(count);
      actor.putAt(land.fires[0] ?? land.spawn, 8);
    },
    go: lookAround,
  })),
  // The same as before, but for what they do
  {
    name: `With ${FULL} others who all write`,
    begin: async (actor) => {
      await actor.arrive(FULL);
      actor.putAt(land.fires[0] ?? land.spawn, 8);
      actor.stage.isWriting = true;
    },
    go: lookAround,
    end: ({ stage }) => {
      stage.isWriting = false;
    },
  },
  {
    name: `With ${FULL} others who all talk`,
    prepare: (actor) => actor.makeVoices(),
    begin: async (actor) => {
      await actor.arrive(FULL);
      actor.putAt(land.fires[0] ?? land.spawn, 8);
      actor.startTalking();
    },
    go: lookAround,
    end: (actor) => actor.stopTalking(),
  },
  {
    name: 'Full and busy camp at Christmas',
    sky: christmas,
    lasts: 8,
    begin: async (actor) => {
      actor.stage.isBusy = true;
      await actor.arrive(FULL);
      actor.putAt(land.fires[0] ?? land.spawn, 8);
    },
    go: lookAround,
    end: ({ stage }) => {
      stage.isBusy = false;
    },
  },
  {
    name: 'Going through the settings',
    begin: async (actor) => {
      await actor.arrive(10);
      actor.onMenu(true);
    },
    go: every(EVERY.tab, (_, time) => {
      const tabs = [...document.querySelectorAll('[role=tab]')];
      tabs[time % tabs.length]?.dispatchEvent(new MouseEvent('mousedown', { bubbles: true, button: 0 }));
    }),
    end: (actor) => actor.onMenu(false),
  },
  {
    name: 'On another island',
    loads: true,
    begin: async (actor) => {
      await actor.arrive(10, { island: 'large', seed: 42 });
      actor.putAt(land.fires[0] ?? land.spawn);
    },
    go: lookAround,
  },
  {
    name: 'Back on the first island',
    loads: true,
    begin: async (actor) => {
      await actor.arrive(0);
      actor.putAt(land.fires[0] ?? land.spawn);
    },
    go: lookAround,
  },
];
/** To see whether anything has changed since the beginning. */
export const LAST = FIRST;

/** The same place with each quality. */
export const QUALITY_SCENE: Scene = {
  name: 'Christmas with 30 others',
  sky: christmas,
  begin: async (actor) => {
    await actor.arrive(30);
    actor.putAt(land.fires[0] ?? land.spawn, 8);
  },
  go: lookAround,
};
export const TRIED = Object.entries(QUALITIES).map(([name, quality]) => ({ name, quality }));

/** Where everything is left out, one after the other. */
export const COST_SCENE: Scene = {
  name: 'What costs how much',
  sky: christmas,
  begin: async (actor) => {
    await actor.arrive(CROWDED);
    actor.putAt(land.fires[0] ?? land.spawn, 8);
  },
};

const longestWay = () =>
  land.ways.reduce<readonly Point[]>((best, { spots }) => (spots.length > best.length ? spots : best), []);
