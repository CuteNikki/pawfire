import * as THREE from 'three';

import {
  canFlyTo,
  DANCE_MOVES,
  describeSnack,
  FLIGHT,
  FLOAT_DEPTH,
  hasAurora,
  hasFish,
  hasSnow,
  hourAt,
  isEdible,
  isInFire,
  isLasting,
  isLying,
  isTouch,
  landOf,
  lieDown,
  lightningAt,
  natureOf,
  OFFER_TIME,
  rulesOf,
  RUN_SPEED,
  seasonOn,
  seatAt,
  SEEDS,
  SEND_RATE,
  SINK_DEPTH,
  SNOWBALL,
  STANDING,
  step,
  surfaceAt,
  TOUCH_REACH,
  WADE_DEPTH,
  WALK_SPEED,
  weatherAt,
  type Body,
  type CampSeason,
  type CampTime,
  type CampWeather,
  type Catch,
  type ClientEvent,
  type Dance,
  type DanceMove,
  type Emote,
  type Food,
  type GameName,
  type LandSeed,
  type Look,
  type PickedEmote,
  type Point,
  type Pose,
  type Promotion,
  type ServerEvent,
  type Throw,
  type Touch,
} from '@campfire/shared';
import { mouse } from '@/mouse';
import { pad } from '@/pad';
import {
  BRIGHTNESS,
  COLORFULNESS,
  DEFAULT_SETTINGS,
  FIELD_OF_VIEW,
  HOURS,
  RESOLUTIONS,
  SHADOW_DISTANCES,
  SHARES,
  type Settings,
} from '@/settings';
import type { Heard } from '@/voice/sound';
import type { Places } from '@/voice/voice';

import { Ambience } from './ambience';
import { AtTable, PANEL, type AtBoard, type FreeSeat } from './at-table';
import { Avatar, RemoteAvatar } from './avatar';
import { Awareness } from './awareness';
import { CardClock } from './card-clock';
import { CardMemory } from './card-memory';
import type { Cat } from './cat';
import { sinkDepth, SINKING } from './cat-poses';
import { catShapes } from './cat-shapes';
import { CHOSEN } from './chosen';
import { UNDER_EVERYONE } from './contact-shadow';
import { Controls, DISTANCE, OrbitCamera, TouchStick } from './controls';
import type { Visitor } from './creatures';
import { startDetail } from './detail';
import { seatNearby } from './edge';
import { FarShadows } from './far-shadows';
import { FindPictures } from './find-pictures';
import { isCastByAll, SUN_ONLY } from './fire-light';
import { PROUD } from './fishing';
import { FrameLog } from './frame-log';
import { feltAt, wayToSnow } from './ground';
import { extras, fireNear, isHere, land, moveTo, setLit } from './here';
import { Label, Labels } from './labels';
import { LampLights } from './lamp';
import { Noises } from './noises';
import type { Feet } from './particles';
import { sendPictures } from './pictures';
import { Portraits } from './portraits';
import { Precipitation } from './precipitation';
import { isInPuddle } from './puddles';
import { ServerClock, turn } from './remote-motion';
import { SeasonNow, shareOf } from './seasons';
import { SETTLED } from './settled';
import { finishShaders, makeCasters, makeShaders } from './shader-maker';
import { findCastersOnce } from './shadow-pass';
import { makeShapes, stopMakingShapes } from './shape-maker';
import { sharedTime } from './shared-time';
import { Sky } from './sky';
import { aim, pawOf, Snowballs } from './snowballs';
import { Splashes } from './splash';
import { showLines } from './toon';
import { Waiting } from './waiting';
import { SETTLED_AFTER, WeatherNow } from './weather';
import { World } from './world';

/** How much snow there always is in winter, from 0 to 1. */
const WINTER_SNOW = 0.92;
/** The point on the player the camera looks at. */
const EYE_HEIGHT = 0.85;
/** The same for those who don't stand up. */
const LOW_EYES = { sit: 0.72, lie: 0.42 };
/** How far around the player there are shadows, in metres. The menu shows little of the island, but up close. */
const SHADOW_REACH = { menu: 9, play: 26 };
/** How close someone has to be to do something together, in metres, and how far they can go before that ends. */
const NEIGHBOR = { near: 2.5, far: 3 };
/** The most one of them can be above the other. */
const SAME_LEVEL = 0.6;
/** Whoever is put further away than this, in metres, is there at once instead of the camera gliding over. */
const LEAP = 5;
/** How quickly those who fly get to their speed, and stop. */
const FLIGHT_EASE = 7;
/** What whoever opens their arms whispers. */
const OFFERS = ['Hug?', 'Hug? :3', 'Wanna hug?'] as const;
/** How far apart those who hug or hand over food are, and those who pat from the middle of the other's head, in metres. */
const APART: Record<Touch | 'food', number> = { hug: 0.37, pat: 0.85, food: 0.95 };
/**
 * How far to turn past a head to pat it, as an arm only gets past its own head to the side. `bow` is how long the other
 * one bows down for it, in seconds.
 */
const PAT = { turn: 1.35, bow: 2.6 };
/** How close is close enough, in metres, from where on it slows down, and how long it tries to get there, in seconds. */
const ARRIVED = 0.04;
const SLOW_DOWN = 0.4;
const ERRAND_SECONDS = 1.8;
/** How deep the water can be for lying down in it, in metres. */
const LIES_IN = 0.05;
/** How far away someone can be to get food out of their paw, in metres, and how long both face each other then. */
const ARMS_LENGTH = 1.25;
const HANDING = 1.1;
/** Those who touch stand side by side as seen from the camera, or one would hide the other. At most this much of the way
 * between them, from 0 to 1, goes towards the camera or away from it. */
const IN_LINE = 0.05;
/** Two heights closer than this, in metres, are the same. */
const SAME_HEIGHT = 0.05;
/** After a pat or a hug, the moment before a cat goes back to what it did, in seconds. */
const AFTERGLOW = 0.6;
/** How long going back may take, in seconds. */
const BACK_SECONDS = 4;
/** Turning without a hurry: at most `speed` radians a second, less with `slowDown` times the rest of the way. */
const CALM = { speed: 3.2, slowDown: 4, ease: 12 };
/** How long a hug waits for the other one to join in, in seconds. */
const HUG_PATIENCE = 1;
/**
 * Tapping a direction turns on the spot, as a small push on a stick would, and holding it walks.
 * `seconds` is how long a tap may take, and `ahead` how close, in radians, is facing that way already.
 */
const TAP = { seconds: 0.14, ahead: 0.2 };
/** How fast it drifts off the ledge until there's room to sink, in m/s. */
const DRIFT = 1.4;
/** How far above the sand it comes back, in metres. */
const WASHED_UP = 0.5;

/** What there is to do where the player is, apart from other cats. Something `hooked` won't be for long. */
export interface Offer {
  kind:
    | 'takeFloatie'
    | 'returnFloatie'
    | 'cast'
    | 'reel'
    | 'hooked'
    | 'letGo'
    | 'throwBack'
    | 'kindle'
    | 'cook'
    | 'cookCatch'
    | 'takeOff'
    | 'takeOffDone'
    | 'takeOffBurning'
    | 'eat'
    | 'play';
  /** The table to play at. */
  seat?: FreeSeat;
}
/** From how far away someone goes to the fire to cook, where they stand for that, and how far from others, in metres. */
const COOK_OFFERED = 3;
const COOK_AT = 1.5;
const ELBOW_ROOM = 0.6;
/** How far around the fire from the closest spot, in radians, for the first one that's free. */
const BESIDE_FIRE = Array.from({ length: 13 }, (_, i) => Math.ceil(i / 2) * (i % 2 ? 0.45 : -0.45));
/** How high above the ground at the fire that's offered, and above the food what there is to do with it, in metres. */
const ABOVE_FIRE = 1.15;
const ABOVE_FOOD = 0.3;
/** The same above a table, which may have a board that stands upright. */
const ABOVE_TABLE = { flat: 0.95, stands: 1.45 };
/** How long it says why there's no sitting down, in seconds. */
const NO_SEAT_SECONDS = 2.5;
/** How far ahead there may be fish, in metres, the best distance first. */
const CASTS = [3.4, 2.8, 4, 2.3, 4.6, 5.2];
/** Where there may be water to throw something into: straight ahead first, and then further and further to the sides. */
const AROUND = [0, 0.5, -0.5, 1, -1, 1.6, -1.6, 2.3, -2.3, Math.PI];
/** The highest above the sea that someone can throw something back from, in metres. */
const THROWS_FROM = 4;
/** How high above the water that's offered, in metres. */
const ABOVE_WATER = 0.3;
/** How long to wonder about an empty hook, in seconds. */
const MISSED_SECONDS = 2;
/** How long it shows what someone offers, in seconds. */
const OFFER_SECONDS = 4;
/** How close to the rack someone can reach it, and how high above it that's offered, in metres. */
const RACK_REACH = 1.7;
const RACK_TOP = 1.55;
/** Someone further above or below it than this doesn't, such as when they fly. */
const RACK_HIGH = 1.6;

/** How big a snowball is for the water, where 1 is a cat. */
const SNOW_PLOP = 0.25;
/** How often it looks for snow within reach, in seconds. */
const SNOW_SEEN = 0.25;
/** How long it says why there's no snowball, in seconds. */
const NO_SNOW_SECONDS = 2;
/** How much snow falls out of a tree that one hits, next to the ball itself, and how far below it, in metres. */
const OFF_BRANCHES = { much: 2.2, low: 0.5 };

/**
 * What a player does without steering, each in the field of that name: walking up to someone or somewhere, going back
 * after a hug, turning around, and handing over food.
 */
const PLANS = ['errand', 'seat', 'before', 'heading', 'hands'] as const;
type Plan = (typeof PLANS)[number];
/** What a cat did before someone patted or hugged it, and how long until it goes back to that. */
interface Before {
  at: THREE.Vector3;
  yaw: number;
  emote: Exclude<Emote, Touch> | null;
  seed: number | undefined;
  left: number;
}

/** How far a stick has to be pushed for the cat to walk, rather than only turn around. */
const LEAN = 0.4;
/** How fast a controller turns, tilts and zooms the camera when pushed all the way. */
const LOOK = { turn: 2.9, tilt: 1.9, zoom: 1.3 };
/** A frame never counts for more than this, so a pause doesn't end in a leap. */
const LONGEST_FRAME = 0.05;
/** From this many others on it's a crowd, where names far away would only cover each other. */
const CROWD = 16;
/** How many times a second shadows are drawn at most: those of the sun, and those of fires and lamps. */
const SHADOW_RATES = { sun: 180, flames: 90 };
/** The same for simple ones, for slower devices, and for those of the sun that are further away. */
const SIMPLE_SHADOW_RATES = { sun: 180, coarse: 20, flames: 30 };
/** How many ms of a frame there are for making the cats of those who are here already. */
const ARRIVALS = 4;
/** What's in the way of the player has holes for them to be seen, and other shaders than without. */
const KINDS = ['whole', 'clear'] as const;
type Lit = Pick<Settings, 'shadows' | 'lamps'>;
/** Lights with the same can be drawn with the same shaders. */
const shadersFor = ({ shadows, lamps }: Lit) => `${isCastByAll(shadows)} ${lamps}`;
/** `yaw` is from where the cat looks. */
const MENU_CAMERA = { yaw: 0.12, pitch: 0.05, distance: 2.6 };
/** The room the cat gets in the menu, in metres, the height of its middle, and the least part of the screen for it. */
const MENU_FRAME = { width: 1.15, height: 1.6, middle: 0.64, least: 0.25 };
/** How much closer and further away than that scrolling goes there. */
const MENU_ZOOM = { min: 0.58, max: 1.7 };
/** Others this close to the line of sight are in the way, in metres, up to this part of the way to the cat. */
const IN_THE_WAY = { near: 0.9, until: 0.95 };
/** The light for looking at characters and their colors, whatever time it is at the camp. */
const MENU_HOUR = 10;
/** A frame may come this much before its time, in ms, as screens aren't that exact. */
const EARLY = 1;
const PLAY_CAMERA = { pitch: 0.3, distance: 5.2 };
const menuCamera = () => ({ ...MENU_CAMERA, yaw: land.heading + MENU_CAMERA.yaw });

/** The number of a dance with all moves in it. */
const mixedDance = () => DANCE_MOVES.length + Math.floor(Math.random() * (SEEDS - DANCE_MOVES.length));

/** Whether a cat has no paw left to hold something. */
const hasNoPaws = ({ currentEmote, sinking }: Cat) =>
  isLying(currentEmote) || isTouch(currentEmote) || sinking !== null;

/** Someone close by, whether they hold their arms open, and whether they dance something the player doesn't. */
export interface Neighbor {
  id: string;
  open: boolean;
  dances: boolean;
  /** Whether they could have what the player has on a stick. */
  hungry: boolean;
  /** What they offer the player, in words. */
  treat: string | null;
}

const NEIGHBOR_PARTS = ['id', 'open', 'dances', 'hungry', 'treat'] as const satisfies (keyof Neighbor)[];

/** Someone on the island, as the animals see them. */
class Someone implements Visitor {
  // Not there yet, so they've just moved
  x = Infinity;
  y = 0;
  z = 0;
  still = 0;

  constructor(
    readonly id: string,
    readonly cat: Cat,
  ) {}

  get head() {
    return this.cat.headTop();
  }

  awayFrom(...[spot, within, way]: Parameters<Visitor['awayFrom']>) {
    // Nobody sees what goes through someone who isn't there to be seen
    return this.cat.root.visible ? (this.cat.figure?.awayFrom(spot, within, way) ?? Infinity) : Infinity;
  }
}

/** The 3D world: the island, the player's own cat and everyone else's. */
export class Game {
  readonly portraits: Portraits;
  readonly findPictures = new FindPictures();
  private renderer = new THREE.WebGLRenderer({ antialias: true, powerPreference: 'high-performance' });
  private labels = new Labels();
  private scene = new THREE.Scene();
  private sky = new Sky();
  private lampLights = new LampLights();
  private farShadows = new FarShadows();
  private splashes = new Splashes();
  private noises = new Noises();
  private snowballs = new Snowballs();
  private ambience = new Ambience();
  private feet: Feet = {
    step: (pose, id) => {
      this.noises.step(pose, id, id === this.myId);
      if (feltAt(pose.x, pose.y, pose.z) === 'puddle') this.splashes.puddle(pose, Math.min(0.35, pose.speed / 18));
    },
    jump: (pose, id) => {
      this.noises.jump(pose, id === this.myId);
      if (isInPuddle(pose.x, pose.z)) this.splashes.puddle(pose, 0.3);
    },
    land: (pose, strength, id) => {
      this.noises.land(pose, strength, id, id === this.myId);
      if (feltAt(pose.x, pose.y, pose.z) === 'puddle') this.splashes.puddle(pose, 0.7 + 0.3 * strength);
    },
    brush: (pose, amount) => this.noises.brush(pose, amount),
  };
  private world = new World(this.feet);
  private visitors = new Map<string, Someone>();
  private listeners = new AbortController();
  private stick: TouchStick;
  private controls: Controls;
  private orbit: OrbitCamera;
  private resizes: ResizeObserver;

  private readonly me: Avatar;
  private table: AtTable;
  /** Hears about the game the player plays at a table. */
  onBoard: (board: AtBoard | null) => void = () => {};
  /** Whether nobody sees the player. */
  private hidden = false;
  private body: Body = { ...land.spawn, y: land.floorHeight(land.spawn.x, land.spawn.z), ...STANDING };
  private yaw = land.heading;
  private speed = 0;
  /** Where it turns to on the spot: quickly after a tap of a direction, calmly after a pat or a hug. */
  private heading: { yaw: number; calm: boolean } | null = null;
  /** How fast it turns when it's calm, in radians a second. */
  private spin = 0;
  /** The directions held a frame ago, and for how much longer they only turn, in seconds. */
  private tap = { keys: 0, left: 0 };
  private playing = false;
  private menu = { left: 0, bottom: 0, top: 0 };
  /** How far the picture is moved over, in pixels, for the cat to stand next to the menu. */
  private shift = new THREE.Vector2();
  /** How far away the whole cat just fits next to the menu, in metres. */
  private fit = MENU_CAMERA.distance;
  /** Where the camera was before the player's cat had to pose for it. */
  private posing: { yaw: number; pitch: number; distance: number } | null = null;
  private settings = DEFAULT_SETTINGS;
  /** How the last frames went, for those who want to know. */
  readonly frames = new FrameLog();
  readonly card = new CardClock(this.renderer.getContext() as WebGL2RenderingContext);
  private memory = new CardMemory(this.card.gl);

  private myId = '';
  private myName = '';
  private others = new Map<string, RemoteAvatar>();
  /** What the camera sees, and a ball around one of them, big enough for their shadow. */
  private view = new THREE.Frustum();
  private projection = new THREE.Matrix4();
  private around = new THREE.Sphere(undefined, 3);
  private waiting = new Waiting();
  /** How many seconds ago the shadows of each light were drawn. */
  private shadowAges = new Map<{ autoUpdate: boolean }, number>();
  /** The same ones by their numbers. */
  private numbered = new Map<number, RemoteAvatar>();
  private clock = new ServerClock();
  private campTime: CampTime | null = null;
  private campWeather: CampWeather | null = null;
  private campSeason: CampSeason = { season: seasonOn(new Date()), moves: true, days: null };
  private weatherNow = new WeatherNow();
  private seasonNow = new SeasonNow();
  private precipitation = new Precipitation();
  private awareness = new Awareness();
  private offer: Offer | null = null;
  /** Whether the player shows what they just caught to the camera. */
  private showing = false;
  /** What others did, for when they're seen to be there. */
  private soon: { at: number; run: () => void }[] = [];
  /** Hears about it when that changes, and where in the world to show it. */
  onOffer: (offer: (Offer & { slot: HTMLElement }) | null) => void = () => {};
  /** Hears about whether they could make a snowball right here, or have one. */
  onSnowball: (snowball: 'near' | 'held' | null) => void = () => {};
  private snowNow: 'near' | 'held' | null = null;
  private snowSeen = 0;
  /** Hears about what the player caught, and says what's special about it. */
  onCatch: (caught: Catch) => string | null = () => null;
  private offerSpot = new Label(document.createElement('div'));
  /** Who there is to do something with. */
  private neighbor: Neighbor | null = null;
  /** Who offers the player something to eat, and until when. */
  private treat: { from: string; until: number } | null = null;
  /** Hears about it when that changes, and where on them to offer it. */
  onNeighbor: (neighbor: (Neighbor & { slot: HTMLElement }) | null) => void = () => {};
  /** While this is on, the neighbor stays the same for as long as they're close. */
  keepNeighbor = false;
  /** On the way to someone, to touch them. `left` is how much longer it tries, in seconds. */
  private errand: { touch: Touch | 'food'; to: string; left: number } | null = null;
  /** Who the player hands food to or gets it from, and for how long they face each other, in seconds. */
  private hands: { other: string; left: number } | null = null;
  private before: Before | null = null;
  /** How long it has been in deep water, in seconds. */
  private sinking: number | null = null;
  /** How much longer it has its paws in the snow, in seconds, and stays where it is. */
  private scooping = 0;
  /** Whether they fly, as those who look after the game can, or are on their way down from that. */
  private flight: 'up' | 'landing' | null = null;
  /** The edge it's about to sit down on. `left` is how much longer it tries to get there, in seconds. */
  private seat: { x: number; z: number; yaw: number; left: number; arrive: () => void } | null = null;
  /** Who pats the player. */
  private patting: Cat | null = null;
  /** Which way it turns past those it pats, 1 or -1: towards the camera. */
  private patSide = 1;
  private lastSent = '';
  private lastSentAt = 0;
  private lastFrame = performance.now();
  private dueAt = 0;

  constructor(
    private container: HTMLElement,
    look: Look,
    private send: (event: ClientEvent) => void,
  ) {
    const canvas = this.renderer.domElement;
    canvas.className = 'game-canvas';
    this.labels.element.className = 'game-labels';
    container.append(canvas, this.labels.element);

    this.renderer.shadowMap.enabled = true;
    findCastersOnce(this.renderer);
    // Looking for mistakes in shaders means waiting for each of them
    this.renderer.debug.checkShaderErrors = import.meta.env.DEV;
    this.scene.fog = this.sky.fog;
    makeShapes();
    this.scene.add(this.lampLights.root, this.sky.root, this.world.root, this.splashes.root, this.precipitation.root);
    this.scene.add(this.farShadows.root, this.snowballs.root);

    // The first to hear about a finger
    this.stick = new TouchStick(canvas, this.listeners.signal);
    this.controls = new Controls(this.stick, this.listeners.signal);
    canvas.after(this.stick.element);
    this.orbit = new OrbitCamera(canvas, this.listeners.signal);
    Object.assign(this.orbit, menuCamera());
    this.orbit.camera.layers.enable(SUN_ONLY);
    this.table = new AtTable(
      canvas,
      this.orbit.camera,
      (event) => this.send(event),
      () => this.world.boards,
      () => this.myId,
      this.listeners.signal,
    );
    this.table.onChange = (board) => this.onBoard(board);
    this.hearWorld();
    this.me = new Avatar(look);
    this.scene.add(this.me.cat.root, this.me.angler.root, this.me.lamp.root, this.me.skewer.root);
    this.scene.add(this.offerSpot);
    this.labels.add(this.me.label);
    this.labels.add(this.offerSpot);
    this.portraits = new Portraits(look);
    this.orbit.snap(this.eyes());
    this.orbit.spin = this.spinCat;
    this.splashes.onPlop = (at, size) => this.noises.plop(at, size);
    this.splashes.onJumpIn = (at, depth, strength) => this.noises.jumpIn(at, depth, strength);
    this.snowballs.onThrow = (at) => this.noises.snow(at, 'throw');
    this.snowballs.onComing = (closest, from, skip) => this.noises.comes(closest, from, skip);
    this.snowballs.onHit = (to) => {
      this.send({ type: 'splat', to });
      this.splat(this.myId, to);
    };
    this.snowballs.onLand = (at, hit, way) => {
      if (hit === 'water') {
        this.splashes.plop(at.x, at.z, SNOW_PLOP);
        return;
      }
      this.noises.snow(at, 'breaks');
      this.world.particles.burst(at, 1, way);
      if (hit === 'branches') this.world.particles.burst({ ...at, y: at.y - OFF_BRANCHES.low }, OFF_BRANCHES.much);
    };
    canvas.addEventListener(
      'pointerdown',
      ({ button }) => {
        if (mouse.held && button === 0 && this.me.thrower.isReady) this.snowball();
      },
      { signal: this.listeners.signal },
    );

    // Nothing is drawn while nobody looks
    document.addEventListener('visibilitychange', () => this.frames.clear(), { signal: this.listeners.signal });
    window.addEventListener('focus', () => this.frames.settle(performance.now()), { signal: this.listeners.signal });
    this.resizes = new ResizeObserver(() => this.resize());
    this.resizes.observe(container);
    this.resize();
  }

  /**
   * Starts to draw, once the graphics card is ready for all of it. Without that, the first picture would have it get
   * ready for one thing after the other, with everything else standing still meanwhile.
   */
  async start() {
    const { renderer, listeners } = this;
    // React makes everything twice while developing, and takes the first one away at once
    await Promise.resolve();
    if (listeners.signal.aborted) return;
    await this.prepare();
    if (listeners.signal.aborted) return;
    renderer.setAnimationLoop(() => this.isDue() && this.frame());
  }

  /** Has the graphics card get ready for everything on the island, also for how it looks while it gives way to the player. */
  private async prepare() {
    const { renderer, scene } = this;
    const { island, decorations } = this.world;
    decorations.prepare(this.seasonSeen);
    decorations.onMade = async ({ root, givingWay }) => {
      for (const kind of KINDS) {
        const pose = () => {
          givingWay?.setAll(kind);
          return () => {};
        };
        await makeShaders({ renderer, scene, camera: this.orbit.camera, root, pose });
      }
      sendPictures(renderer, root);
    };
    for (const kind of KINDS) {
      island.givingWay.setAll(kind);
      decorations.setAll(kind);
      renderer.compile(scene, this.orbit.camera);
    }
    sendPictures(renderer, scene);
    // Only now, as shaders are made for the lights and shadows there are
    this.portraits.prepare(renderer, scene);
    makeCasters(renderer, scene, this.orbit.camera);
    await finishShaders(renderer);
  }

  /** Before playing, dragging turns the cat around instead of the camera. */
  private spinCat = (angle: number) => {
    this.yaw += angle;
  };

  setLook(look: Look) {
    const { taller } = this.me.cat;
    this.me.setLook(look);
    // Long ears and tall hats need more room next to the menu
    if (this.me.cat.taller !== taller) this.resize();
  }

  /** Puts the player's floatie on their cat, only to look at it. */
  tryFloatie(on: boolean) {
    this.me.cat.tryFloatie(on);
  }

  /** Takes out the player's lantern or torch, or puts it away. */
  setLight(on: boolean) {
    if (!this.playing) return;
    this.me.lamp.on = on;
    this.send({ type: 'light', on });
  }

  /** Has the player's cat hold it only for them to look at. */
  tryLight(on: boolean) {
    this.me.lamp.tried = on;
  }

  /**
   * Every piece that is put down, and every bird that flies away. Not a part of `goTo`: whatever is made in there keeps
   * the island before for as long as there's this one, and that one the island before it.
   */
  private hearWorld() {
    this.world.creatures.onTakeOff = (at) => this.noises.takeOff(at);
    for (const view of this.world.boards.views)
      view.onPiece = (at, takes) => this.noises.piece(at, view.stands ? 'falls' : takes ? 'takes' : 'put');
  }

  /** Goes to another island: everything on it is made anew, which takes a moment. */
  private goTo(seed: LandSeed) {
    if (isHere(seed)) return;
    moveTo(seed);
    this.sinking = null;
    const before = this.world;
    this.world = new World(this.feet);
    this.hearWorld();
    this.table.forget();
    this.scene.remove(before.root);
    this.scene.add(this.world.root);
    this.lit = null;
    this.setSettings(this.settings);
    // Both use the same shaders, which are kept for as long as something needs them
    requestAnimationFrame(() => void this.prepare().finally(() => before.dispose()));
  }

  /** Those whose names show even if others' don't. */
  closeOnes: ReadonlySet<string> = new Set();

  setSettings(settings: Settings) {
    this.settings = settings;
    void this.changeLights();
    this.world.island.plants.setAmount(SHARES[settings.plants]);
    CHOSEN.particles.value = SHARES[settings.particles];
    CHOSEN.animals = settings.animals;
    CHOSEN.hearsUntil = settings.hearsUntil;
    CHOSEN.lessMotion = this.orbit.steady = settings.lessMotion;
    this.sky.clouds.shown = settings.clouds;
    showLines(settings.outlines);
    const [brightness, colors] = [BRIGHTNESS[settings.brightness], COLORFULNESS[settings.colors]];
    // Only when there's something to change, as it's one more thing to do for every frame
    this.renderer.domElement.style.filter =
      brightness === 1 && colors === 1 ? '' : `brightness(${brightness}) saturate(${colors})`;
    this.orbit.sensitivity = settings.sensitivity / 100;
    this.orbit.zoomSpeed = settings.zoomSpeed / 100;
    this.orbit.reversed = settings.reverseLook;
    this.controls.setKeys(settings.keys);
    this.controls.setRun(settings.run);
    this.stick.setSettings(settings);
    this.resize();
  }

  /** What the lights are like now, which is a moment behind the settings while the graphics card gets ready for it. */
  private lit: Lit | null = null;

  /**
   * Has the lights be as in the settings. Every shader is made for how many there are and how many of them have shadows,
   * and making all of them anew stops the game for up to seconds, so that's done before anyone sees the difference.
   */
  private async changeLights() {
    const { lit, settings } = this;
    const { shadows, lamps } = settings;
    if (lit?.shadows === shadows && lit.lamps === lamps) return;
    if (lit && shadersFor(lit) !== shadersFor(settings)) {
      await this.getLightsReady(settings);
      // Changed again since then, or on another island, which has the lights it should have from the start
      if (this.settings.shadows !== shadows || this.settings.lamps !== lamps || this.lit !== lit) return;
    }
    this.lit = { shadows, lamps };
    this.sky.setShadows(shadows);
    this.world.island.fireLight.setShadows(shadows);
    this.lampLights.setShadows(shadows);
    this.lampLights.setCount(Number(lamps));
    UNDER_EVERYONE.value = shadows === 'static';
  }

  /** Has all shaders made for lights like that, while everything is still drawn with those there are. */
  private async getLightsReady({ shadows, lamps }: Lit) {
    const { renderer, scene, orbit, lampLights } = this;
    const { island, decorations } = this.world;
    const lights = [island.fireLight.light, ...lampLights.lights];
    for (const kind of KINDS) {
      const pose = () => {
        island.givingWay.setAll(kind);
        decorations.setAll(kind);
        const before = lights.map(({ visible, castShadow }) => ({ visible, castShadow }));
        lights.forEach((light, i) => {
          // The fire comes first, and then the only lamp that has shadows
          light.visible = i <= Number(lamps);
          light.castShadow = i <= 1 && isCastByAll(shadows);
        });
        return () => lights.forEach((light, i) => Object.assign(light, before[i]));
      };
      await makeShaders({ renderer, scene, camera: orbit.camera, root: scene, onlyLit: true, pose });
    }
  }

  /** Frames drawn in the last second. */
  get fps() {
    return this.frames.fps(performance.now());
  }

  /** What there was to draw for the last one, on how many pixels, and how many bytes the graphics card keeps for that. */
  get drawn() {
    const { info, domElement } = this.renderer;
    const { triangles, calls } = info.render;
    return { triangles, calls, width: domElement.width, height: domElement.height, memory: this.memory.total };
  }

  setMenuSize(left: number, bottom: number, top: number) {
    this.menu = { left, bottom, top };
    this.resize();
    if (!this.playing) this.orbit.snap(this.eyes());
  }

  /** Whether the camera looks at the player's cat from the front, next to a menu, as it does before playing. */
  setPosing(on: boolean) {
    if (!this.playing || on === (this.posing !== null)) return;
    this.stick.setOn(!on);
    const { yaw, pitch, distance } = this.orbit;
    if (on) {
      this.posing = { yaw, pitch, distance };
      // The short way around
      this.orbit.yaw += turn(yaw, this.yaw + MENU_CAMERA.yaw);
      this.orbit.pitch = MENU_CAMERA.pitch;
    } else {
      const before = this.posing;
      this.posing = null;
      if (before) Object.assign(this.orbit, { ...before, yaw: yaw + turn(yaw, before.yaw) });
    }
    this.resize();
  }

  private get isPosing() {
    return !this.playing || this.posing !== null;
  }

  /** Where the player is now. */
  pose(): Pose {
    const round = (value: number) => Math.round(value * 1000) / 1000;
    const { x, y, z, grounded } = this.body;
    return {
      x: round(x),
      y: round(y),
      z: round(z),
      yaw: round(this.yaw),
      speed: round(this.speed),
      grounded,
      ...(this.isFlying && { flies: true }),
    };
  }

  /** Takes off, or comes down again. Only those who look after the game can. */
  fly(on: boolean) {
    const { body } = this;
    if (on && this.flight === 'landing') {
      // Still allowed to until they are down, and caught in the middle of the fall
      this.flight = 'up';
      this.drift.set(body.vx, body.rise, body.vz);
    } else if (on) this.send({ type: 'ghost', flying: true });
    else if (this.flight) {
      this.flight = 'landing';
      // On from there no faster than anyone can be on foot, or the server would put them back once they're down
      const { x, y, z } = this.drift;
      const slower = Math.min(1, RUN_SPEED / (Math.hypot(x, z) || 1));
      Object.assign(body, { vx: x * slower, vz: z * slower, rise: Math.min(y, 0) });
      body.pace = Math.max(WALK_SPEED, Math.hypot(body.vx, body.vz));
      if (!land.isTooFar(body.x, body.z)) return;
      // There's nothing out there to land on
      Object.assign(body, land.shoreNear(body.x, body.z));
      this.orbit.snap(this.eyes());
    }
  }

  /** Goes back to the fire in the middle, even while going under. */
  respawn() {
    this.sinking = null;
    this.send({ type: 'respawn' });
  }

  get isFlying() {
    return this.flight === 'up';
  }

  /** Busy with someone, which decides where to look. */
  private get isTouching() {
    return this.errand !== null || isTouch(this.currentEmote);
  }

  /** What the player's cat is doing. */
  get currentEmote() {
    return this.me.cat.currentEmote;
  }

  /** The camp's clock, in ms. */
  get now() {
    return this.clock.time(performance.now());
  }

  /** What time it is at the camp, from 0 up to 24, and whether it goes on. */
  get time() {
    const { campTime } = this;
    const { moves, zone } = campTime ?? {};
    return campTime && { hour: hourAt(campTime, this.clock.time(performance.now())), moves, zone };
  }

  /** What the weather is like at the camp, and whether it changes by itself. */
  get weather() {
    const { campWeather, campSeason } = this;
    const time = this.clock.time(performance.now());
    return (
      campWeather && { kind: weatherAt(campWeather, campSeason.season, time), changes: campWeather.picked === null }
    );
  }

  /** What goes on by itself at the camp, and how fast. */
  get rules() {
    const { campTime, campWeather, campSeason } = this;
    return campTime && campWeather && rulesOf(campTime, campWeather, campSeason);
  }

  /** Which season it is at the camp, and whether it changes by itself. */
  get season() {
    return this.campSeason;
  }

  /** Which season the player sees: their own, or the camp's. */
  private get seasonSeen() {
    const { season: own } = this.settings;
    return own === 'camp' ? this.campSeason.season : own;
  }

  /** The aurora tonight, if there is one: the player's own, or the camp's, where they are rare unless it says otherwise. */
  private get aurora() {
    const { campTime, campWeather } = this;
    const { aurora: own } = this.settings;
    if (own !== 'camp') return own === 'on' ? 'always' : 'none';
    if (this.isPosing || !campTime || campWeather?.auroras === 'never') return 'none';
    if (campWeather?.auroras === 'always') return 'always';
    return hasAurora(campTime, this.clock.time(performance.now())) ? 'clear' : 'none';
  }

  /** The same as pressing Space. */
  jump() {
    if (this.playing) this.controls.jump();
  }

  /** Asking for the same thing again ends it, except that whoever lies down rolls over. */
  emote(picked: PickedEmote, move?: DanceMove) {
    // On a bench there's only room to sit
    if (!this.playing || (this.table.sits && isLasting(picked))) return;
    const { currentEmote } = this;
    const seed = move === undefined ? undefined : DANCE_MOVES.indexOf(move);
    const isSame = picked === currentEmote && (seed === undefined || seed === this.me.cat.dance?.seed);
    if (isSame && picked !== 'lie' && isLasting(picked)) {
      this.stopEmote();
      return;
    }
    // There's only room to sit in a floatie, and in water heads would be below it
    const emote = isLying(picked) && this.isInWater ? 'sit' : picked === 'lie' ? lieDown(currentEmote) : picked;
    if (emote !== picked && emote === currentEmote) return;
    this.choose(emote);
    // With a line in the water or something over the fire it sits down right here
    const seat = emote === 'sit' && this.body.grounded && !this.isBusy ? seatNearby(this.body, this.yaw) : null;
    if (seat) {
      this.stopEmote();
      this.seat = { ...seat, left: ERRAND_SECONDS, arrive: () => this.act('sit', null) };
      return;
    }
    this.act(emote, emote === 'dance' ? this.danceNow(seed ?? mixedDance()) : null);
  }

  /** Joins the neighbor's dance, move for move. */
  danceAlong() {
    const dance = this.neighbor && this.others.get(this.neighbor.id)?.cat.dance;
    if (!dance) return;
    this.choose('dance');
    this.act('dance', dance);
  }

  /** Which way there's snow to make one of, for someone who has their paws free. */
  private get snowWay() {
    const { body, me } = this;
    if (
      this.table.sits ||
      me.thrower.phase ||
      this.isBusy ||
      me.angler.phase ||
      this.sinking !== null ||
      !body.grounded
    )
      return null;
    // Both where everyone is and in what this player sees, which they can choose
    const isThere = [this.campSeason.season, this.seasonSeen].every((season) => hasSnow(land, season, body));
    return isThere ? wayToSnow(body, this.yaw) : null;
  }

  /** Now and then, as nobody has to know right away. */
  private findSnow(seconds: number) {
    this.snowSeen += seconds;
    if (this.snowSeen < SNOW_SEEN) return;
    this.snowSeen = 0;
    const isNear = this.playing && this.snowWay !== null;
    const snowball = this.playing && this.me.thrower.phase ? 'held' : isNear ? 'near' : null;
    if (snowball === this.snowNow) return;
    this.snowNow = snowball;
    this.onSnowball(snowball);
  }

  /** Makes a snowball, or throws the one it has. */
  snowball() {
    const { body, me } = this;
    if (!this.playing || this.sinking !== null || this.scooping > 0 || this.table.sits) return;
    if (me.thrower.isReady) {
      const { thrown, yaw } = this.aimed();
      me.thrower.throw(yaw);
      this.sendPose(performance.now());
      this.send({ type: 'throw', ...thrown });
      this.snowballs.add(this.myId, thrown, this.winterThings);
      // Whoever stands there turns along
      if (this.speed < 0.1 && this.currentEmote !== 'sit') this.heading = { yaw, calm: false };
      return;
    }
    if (me.thrower.phase || !body.grounded || this.errand || this.seat || isTouch(this.currentEmote)) return;
    if (this.isBusy || me.angler.phase) {
      me.warn('My paws are full', NO_SNOW_SECONDS);
      return;
    }
    const way = this.snowWay;
    if (way === null) {
      me.warn('No snow here', NO_SNOW_SECONDS);
      return;
    }
    if (isLasting(this.currentEmote) && this.currentEmote !== 'sit') this.stopEmote();
    this.scooping = SNOWBALL.scoop;
    this.heading = { yaw: way, calm: false };
    this.speed = body.vx = body.vz = 0;
    this.sendPose(performance.now());
    this.send({ type: 'snowball' });
    me.thrower.scoop();
  }

  /** Where the player's snowball would go, and the way they face then. */
  private aimed(): { thrown: Throw; yaw: number; target: Pose | null } {
    const { body, orbit } = this;
    const from = pawOf(body, orbit.yaw + Math.PI, body);
    const { velocity, target } = aim(from, orbit.yaw + Math.PI, orbit.pitch, this.others.values());
    return { thrown: { from, velocity }, yaw: Math.atan2(velocity.x, velocity.z), target };
  }

  /** What only stands there in winter, which snowballs hit as well. */
  private get winterThings() {
    return extras.in(this.campSeason.season);
  }

  /** Someone's snowball hit someone. */
  private splat(id: string, to: string) {
    const target = to === this.myId ? this.me : this.others.get(to);
    const way = this.snowballs.end(id);
    if (!target) return;
    const { cat } = target;
    const thrower = this.everyone().get(id)?.cat.root.position ?? cat.root.position;
    const at = cat.headTop();
    cat.pelt(thrower);
    cat.onSnowOff = () => this.world.particles.burst(cat.headTop(), 0.8);
    this.noises.snow(at, 'hits');
    this.world.particles.burst(at, 1, way ?? undefined);
  }

  /** Offers what's on the stick to the neighbor. */
  offerFood() {
    if (!this.neighbor?.hungry) return;
    const other = this.others.get(this.neighbor.id);
    if (other) this.faceTo(other.pose);
    this.sendPose(performance.now());
    this.send({ type: 'offer', to: this.neighbor.id });
  }

  /** Takes what the neighbor offers, and walks up to them for that if they aren't close enough yet. */
  acceptFood() {
    const { neighbor } = this;
    const other = neighbor?.treat && !this.errand ? this.others.get(neighbor.id) : null;
    if (!neighbor || !other) return;
    this.errand = { touch: 'food', to: neighbor.id, left: ERRAND_SECONDS };
    if (Math.hypot(other.pose.x - this.body.x, other.pose.z - this.body.z) < ARMS_LENGTH) this.finishErrand();
    else if (isLasting(this.currentEmote)) this.stopEmote();
  }

  private danceNow(seed: number): Dance {
    return { seed, since: this.clock.time(performance.now()) };
  }

  /** Walks up to whoever is there, to pat or hug them. Those who don't expect a hug see open arms first. */
  touch(touch: Touch) {
    const { neighbor } = this;
    if (!this.playing || !neighbor || this.errand) return;
    if (touch === 'hug' && !neighbor.open) {
      if (this.currentEmote === 'openArms') this.stopEmote();
      else {
        this.choose('openArms');
        this.act('openArms', null, neighbor.id);
        const text = OFFERS[Math.floor(Math.random() * OFFERS.length)] ?? OFFERS[0];
        this.send({ type: 'chat', text, to: neighbor.id });
      }
      return;
    }
    const before = touch === 'hug' ? this.remember() : null;
    if (isLasting(this.currentEmote)) this.stopEmote();
    this.before = before;
    this.leave('before', 'heading', 'hands');
    this.me.thrower.stop();
    this.errand = { touch, to: neighbor.id, left: ERRAND_SECONDS };
  }

  /** Drops everything the player was about to do by themselves, but for what they `keep`. */
  private leave(...keep: Plan[]) {
    for (const plan of PLANS) if (!keep.includes(plan)) this[plan] = null;
  }

  /** What to go back to, which may be from before it all started. */
  private remember(): Before {
    if (this.before) return this.before;
    const { currentEmote } = this;
    return {
      at: new THREE.Vector3(this.body.x, this.body.y, this.body.z),
      yaw: this.heading?.yaw ?? this.yaw,
      emote: isTouch(currentEmote) || currentEmote === 'openArms' || !isLasting(currentEmote) ? null : currentEmote,
      seed: this.me.cat.dance?.seed,
      left: AFTERGLOW,
    };
  }

  /** The player picks something to do, so that's what goes on after a pat. Open arms are only for now. */
  private choose(emote: Emote | null) {
    if (emote === 'openArms') this.before = this.remember();
    else this.before = this.patting && this.before ? { ...this.before, emote: null } : null;
  }

  /** Back to how it was before a pat or a hug, once that's over. Returns the spot to walk to, if that's elsewhere. */
  private goBack(seconds: number) {
    const { before, currentEmote } = this;
    if (!before) return null;
    if (this.patting || this.isTouching || currentEmote === 'openArms') {
      before.left = AFTERGLOW;
      if (this.heading?.calm) this.heading = null;
      return null;
    }
    before.left -= seconds;
    if (before.left > 0) return null;
    const { at, yaw, emote, seed } = before;
    const far = Math.hypot(at.x - this.body.x, at.z - this.body.z) > ARRIVED;
    // There's no walking up onto a log
    const canReach = surfaceAt(land, at.x, at.z, this.body.y, 0).height > at.y - SAME_HEIGHT;
    if (far && canReach && before.left > -BACK_SECONDS) return at;
    this.heading = { yaw, calm: true };
    const resumes = !far && emote && !currentEmote;
    // Sitting down or dancing comes after turning around
    if (resumes && Math.abs(turn(this.yaw, yaw)) > TAP.ahead) return null;
    this.before = null;
    if (!resumes) return null;
    const dances = [...this.others.values()].map(({ cat }) => cat.dance);
    this.act(emote, seed === undefined ? null : (dances.find((dance) => dance?.seed === seed) ?? this.danceNow(seed)));
    return null;
  }

  /** Arrived. A hug starts once the server says so, for both at once. */
  private finishErrand() {
    const { errand } = this;
    this.errand = null;
    if (!errand) return;
    this.speed = this.body.vx = this.body.vz = 0;
    this.sendPose(performance.now());
    if (errand.touch === 'food') {
      this.send({ type: 'accept', from: errand.to });
      return;
    }
    const seed = this.countOf(errand.touch);
    if (errand.touch === 'pat') this.me.cat.play('pat', null, errand.to, seed);
    this.send({ type: 'touch', touch: errand.touch, to: errand.to, seed });
  }

  /** Where to stand to touch someone, coming from where the player is. */
  private placeBeside({ cat }: RemoteAvatar, touch: Touch | 'food') {
    const root = new THREE.Vector2(cat.root.position.x, cat.root.position.z);
    const top = cat.headTop();
    const head = touch === 'pat' ? new THREE.Vector2(top.x, top.z) : root;
    const way = new THREE.Vector2(this.body.x, this.body.z).sub(head);
    if (way.lengthSq() < 1e-6) way.set(0, 1);
    way.normalize();
    const { yaw } = this.orbit;
    const [toCamera, across] = [
      new THREE.Vector2(Math.sin(yaw), Math.cos(yaw)),
      new THREE.Vector2(Math.cos(yaw), -Math.sin(yaw)),
    ];
    const inLine = THREE.MathUtils.clamp(way.dot(toCamera), -IN_LINE, IN_LINE);
    // Those who lie down take up the room on one side of their head
    const lies = touch === 'pat' && isLying(cat.currentEmote);
    const body = head.clone().sub(root).normalize();
    const free = lies ? body.dot(across) : 0;
    const side = (Math.abs(free) > IN_LINE ? free : way.dot(across)) < 0 ? -1 : 1;
    way.copy(toCamera.multiplyScalar(inLine)).addScaledVector(across, side * Math.sqrt(1 - inLine ** 2));
    if (lies) {
      // Not on top of the rest of them
      const behind = way.dot(body);
      if (behind < 0) way.addScaledVector(body, -behind).normalize();
    }
    return way.multiplyScalar(APART[touch]).add(head);
  }

  private act(emote: Exclude<Emote, Touch>, dance: Dance | null, other: string | null = null) {
    this.leave('before', 'heading', 'hands');
    // Whoever let go of the keys has stopped, even if the next frame is yet to show it. That goes out first,
    // or the last steps would end an emote that lasts until the player moves.
    if (this.controls.direction().lengthSq() === 0) {
      this.speed = this.body.vx = this.body.vz = 0;
      this.drift.set(0, 0, 0);
    }
    this.sendPose(performance.now());
    if (emote !== 'sit' && this.me.angler.isFishing) this.me.angler.stop();
    if (emote !== 'sit') this.me.thrower.stop();
    const seed = dance?.seed ?? this.countOf(emote);
    this.me.cat.play(emote, dance, other, seed);
    this.send({ type: 'emote', emote, seed, to: other ?? undefined });
  }

  /** How many times they did it by now, from any number on, for everyone to see the same way of doing it. */
  private countOf(emote: Emote) {
    const count = ((this.counts[emote] ?? Math.floor(Math.random() * SEEDS)) + 1) % SEEDS;
    this.counts[emote] = count;
    return count;
  }
  private counts: Partial<Record<Emote, number>> = {};

  /** After losing the connection, the camp has to hear what the cat is still doing. */
  private goOn() {
    const { currentEmote } = this;
    if (this.me.cat.hasFloatie) this.setFloatie(true);
    if (this.me.lamp.on) this.setLight(true);
    if (!currentEmote || isTouch(currentEmote) || !isLasting(currentEmote)) return;
    const seed = this.me.cat.dance?.seed;
    // The server's clock may be another one now
    if (seed !== undefined) this.me.cat.correct(this.danceNow(seed));
    this.send({ type: 'emote', emote: currentEmote, seed, to: this.me.cat.other ?? undefined });
  }

  /** Gets up, or stops dancing. */
  stopEmote() {
    if (this.table.sits) return;
    this.choose(null);
    this.me.cat.stopLooping();
    this.send({ type: 'emote', emote: null });
  }

  /** `now` is when it arrived. */
  handle(event: ServerEvent, now: number) {
    this.waiting.handle(event);
    switch (event.type) {
      case 'welcome': {
        this.clearOthers();
        this.me.angler.stop();
        this.me.skewer.stop();
        this.me.thrower.stop();
        this.snowballs.clear();
        this.goTo(landOf(event.about));
        land.fires.forEach((_, i) => setLit(i, event.lit.includes(i)));
        this.clock = new ServerClock();
        this.clock.sync(event.time, now);
        // Until the server knows that they are back, the seat belongs to who they were
        const sat = event.tables.some(({ seats }) => this.myId !== '' && seats.includes(this.myId));
        this.myId = event.you;
        event.tables.forEach((state, at) => this.world.boards.set(at, state));
        if (!sat) this.table.forget();
        this.me.cat.setWho(event.you);
        this.campTime = event.campTime;
        this.campWeather = event.campWeather;
        this.campSeason = event.campSeason;
        this.weatherNow = new WeatherNow();
        const before = { ...this.body, yaw: this.yaw };
        for (const player of event.players) {
          if (player.id !== event.you) continue;
          this.myName = player.name;
          this.moveTo(player.pose);
        }
        this.waiting.add(
          event.players.filter(({ id }) => id !== event.you),
          this.body,
        );
        if (!this.playing) {
          Object.assign(this.orbit, PLAY_CAMERA, { yaw: this.yaw + Math.PI });
          const { x, y, z } = this.body;
          this.orbit.carry(new THREE.Vector3(x - before.x, y - before.y, z - before.z), this.yaw - before.yaw);
        } else {
          this.goOn();
          if (Math.hypot(this.body.x - before.x, this.body.z - before.z) > LEAP) {
            this.orbit.yaw = this.yaw + Math.PI;
            this.orbit.snap(this.eyes());
          }
        }
        this.playing = true;
        mouse.start(this.renderer.domElement);
        // A press from before joining doesn't count
        this.controls.takeJump();
        this.orbit.spin = null;
        this.stick.setOn(true);
        this.resize();
        break;
      }
      case 'table':
        // Once, and not again for whatever they want next
        if (!this.world.boards.views[event.table]?.state?.ended) this.celebrate(event);
        this.world.boards.set(event.table, event.state);
        this.table.check(event.table, this.body);
        break;
      case 'played':
        this.world.boards.played(event.table, event.move, event.until);
        this.table.changed(event.table);
        break;
      case 'about':
        if (isHere(landOf(event.about))) break;
        // Where everyone is on the new one comes next
        this.me.angler.stop();
        this.goTo(landOf(event.about));
        this.orbit.yaw = land.heading;
        break;
      case 'joined':
        this.addOther(new RemoteAvatar(event.player), event.player.id);
        break;
      case 'left':
        this.removeOther(event.id);
        break;
      case 'moves':
        this.clock.sync(event.time, now);
        for (const [number, pose] of event.moves) this.numbered.get(number)?.motion.add(event.time, pose);
        break;
      case 'emote':
        if (event.id !== this.myId) this.others.get(event.id)?.playLater(event, now);
        else if (event.emote === 'hug') this.me.cat.play('hug', event.dance, event.to);
        else if (event.dance) this.me.cat.correct(event.dance);
        break;
      case 'look':
        this.others.get(event.id)?.setLook(event.look);
        break;
      case 'floatie':
        this.others.get(event.id)?.cat.setFloatie(event.on);
        break;
      case 'time':
        this.campTime = event.campTime;
        break;
      case 'weather':
        this.campWeather = event.campWeather;
        this.campTime = event.campTime;
        break;
      case 'camp':
      case 'rule':
        this.campTime = event.campTime;
        this.campWeather = event.campWeather;
        this.campSeason = event.campSeason;
        break;
      case 'season':
        this.campSeason = event.campSeason;
        break;
      case 'light': {
        const other = this.others.get(event.id);
        if (other) other.lamp.on = event.on;
        break;
      }
      case 'fishing':
        this.forOther(event.id, now, ({ angler }) => {
          if (event.at) angler.cast(event.at);
          // What came up already is theirs to keep
          else if (angler.isFishing) angler.stop();
        });
        break;
      case 'bite':
        this.forOther(event.id, now, ({ angler }) => angler.bite(this.splashes));
        break;
      case 'catch':
        this.forOther(event.id, now, ({ angler }) => {
          if (event.id === this.myId && !event.catch) this.me.warn('Too early!', MISSED_SECONDS);
          if (event.id === this.myId) this.me.news = event.catch && this.onCatch(event.catch);
          angler.reel(event.catch);
        });
        break;
      case 'release':
        this.forOther(event.id, now, ({ angler }) => angler.release(event.at));
        break;
      case 'snack':
        if (event.id === this.myId && event.other) this.hands = { other: event.other, left: HANDING };
        this.forOther(event.id, now, (avatar) => {
          const other = event.other === this.myId ? this.me : (this.others.get(event.other ?? '') ?? null);
          avatar.serve(event, other, this.clock.time(now));
        });
        break;
      case 'snowball':
        this.forOther(event.id, now, ({ thrower }) => (event.on ? thrower.scoop() : thrower.stop()));
        break;
      case 'throw':
        this.forOther(event.id, now, ({ thrower }) => {
          thrower.throw(Math.atan2(event.velocity.x, event.velocity.z));
          this.snowballs.add(event.id, event, this.winterThings);
        });
        break;
      case 'splat':
        this.forOther(event.id, now, () => this.splat(event.id, event.to));
        break;
      case 'fire': {
        setLit(event.fire, event.lit);
        const fire = land.fires[event.fire];
        if (fire) this.noises.fire({ ...fire, y: land.terrainHeight(fire.x, fire.z) }, event.lit);
        break;
      }
      case 'offer': {
        const giver = event.id === this.myId ? this.me : this.others.get(event.id);
        const snack = giver?.skewer.ready;
        if (!snack) break;
        this.awareness.offer(event.id, event.to, OFFER_TIME / 1000);
        if (event.to === this.myId) this.treat = { from: event.id, until: now + OFFER_TIME };
        const what = describeSnack(snack, this.clock.time(now));
        giver.tell([`${what.charAt(0).toUpperCase()}${what.slice(1)}?`], OFFER_SECONDS);
        break;
      }
      case 'chat':
        (event.id === this.myId ? this.me : this.others.get(event.id))?.say(event.text, event.to !== undefined, [
          { name: this.myName },
          ...this.others.values(),
        ]);
        break;
      case 'typing': {
        const other = this.others.get(event.id);
        if (other) other.isTyping = event.on;
        break;
      }
      case 'ghost':
        this.hidden = event.hidden;
        // Until they are down, the server lets them fall from as high as they are
        if (!event.flying) this.flight = null;
        else if (this.flight !== 'landing') {
          // As fast as they are now, not as they were when they last flew. Even out of the water while they're going under.
          if (this.sinking !== null) this.drift.set(0, 0, 0);
          else if (this.flight === null) this.drift.set(this.body.vx, this.body.rise, this.body.vz);
          this.flight = 'up';
          this.sinking = null;
        }
        break;
      case 'correct': {
        // Whoever is going under ends up on the beach anyway, and would only start over
        if (this.sinking !== null && event.by === undefined) break;
        const isFar = Math.hypot(event.pose.x - this.body.x, event.pose.z - this.body.z) > LEAP;
        this.moveTo(event.pose);
        this.table.forget();
        // Unless the server still has them at a table
        this.table.check(-1, this.body);
        // Nobody wants to watch the whole way there
        if (isFar) this.orbit.snap(this.eyes());
      }
    }
  }

  /** Whoever wins is happy about it, unless the other one just left. */
  private celebrate({ state: { ended, seats } }: Extract<ServerEvent, { type: 'table' }>) {
    if (ended?.how !== 'played' || ended.winner === null || seats[ended.winner] !== this.myId) return;
    if (this.currentEmote === 'sit') this.act('cheer', null);
  }

  /** Others are seen a moment late, so what they do with their rods and sticks has to wait for that too. */
  private forOther(id: string, now: number, run: (avatar: Avatar) => void) {
    if (id === this.myId) run(this.me);
    else
      this.soon.push({
        at: now + (this.others.get(id)?.motion.delay ?? 0) + 50,
        run: () => {
          const other = this.others.get(id);
          if (other) run(other);
        },
      });
  }

  /** Back to the menu. */
  stop() {
    this.playing = false;
    this.flight = null;
    mouse.stop();
    this.posing = null;
    this.me.angler.stop();
    this.me.skewer.stop();
    this.me.thrower.stop();
    this.snowballs.clear();
    this.table.stop();
    this.leave();
    this.clearOthers();
    this.me.cat.setFloatie(false);
    this.me.lamp.on = false;
    const { heading, spawn } = land;
    this.moveTo({ ...spawn, y: land.floorHeight(spawn.x, spawn.z), yaw: heading, speed: 0, grounded: true });
    this.me.cat.stopLooping();
    Object.assign(this.orbit, menuCamera(), { range: DISTANCE, spin: this.spinCat });
    this.stick.setOn(false);
    this.resize();
    this.orbit.snap(this.eyes());
  }

  dispose() {
    this.renderer.setAnimationLoop(null);
    mouse.stop();
    this.listeners.abort();
    this.resizes.disconnect();
    this.clearOthers();
    this.me.dispose();
    this.portraits.dispose();
    this.findPictures.dispose();
    this.noises.dispose();
    this.ambience.dispose();
    this.splashes.dispose();
    this.snowballs.dispose();
    this.farShadows.dispose();
    this.precipitation.dispose();
    this.world.dispose();
    this.lampLights.dispose();
    this.sky.dispose();
    stopMakingShapes();
    catShapes.dispose();
    this.renderer.dispose();
    this.renderer.domElement.remove();
    this.stick.element.remove();
    this.labels.element.remove();
  }

  /** Whether it's time for the next frame, for those who don't want as many as their screen can show. */
  private isDue() {
    const { frames } = this.settings;
    if (frames === 'all') return true;
    const [now, gap] = [performance.now(), 1000 / Number(frames)];
    if (now < this.dueAt - EARLY) return false;
    // Counted on from when it should have been, for the right number of them on every screen
    this.dueAt = Math.max(this.dueAt + gap, now);
    return true;
  }

  private frame() {
    const now = performance.now();
    const gap = now - this.lastFrame;
    const seconds = Math.min(LONGEST_FRAME, gap / 1000);
    this.lastFrame = now;

    sharedTime.follow(this.clock.time(now), seconds);
    if (this.playing) this.walk(seconds);
    this.look(seconds);
    for (const { run } of this.soon.filter(({ at }) => now >= at)) run();
    this.soon = this.soon.filter(({ at }) => now < at);
    this.joinPaws();
    this.awareness.update(seconds, this.clock.time(now), this.everyone(), (id) => this.world.boards.watchedBy(id));
    for (const { cat, lamp } of this.everyone().values()) lamp.reach(seconds, hasNoPaws(cat));
    this.me.update(this.pose(), seconds, this.clock.time(now), this.orbit.yaw);
    this.addWaiting(now);
    this.showOthers(now, seconds);
    const cats = [...this.everyone().values()].map(({ cat }) => cat);
    for (const { cat, angler, skewer, thrower, pose } of this.everyone().values()) {
      thrower.update(seconds, hasNoPaws(cat));
      if (angler.isFishing && (pose.speed > 0.1 || !pose.grounded)) angler.stop();
      angler.update(seconds, this.splashes, hasNoPaws(cat));
      skewer.update(seconds, this.clock.time(now), hasNoPaws(cat) || angler.phase !== null, cats);
    }
    this.snowballs.update(seconds, this.myId, this.everyone());
    this.snowballs.preview(this.me.thrower.isReady && !this.isPosing ? this.aimed() : null, this.winterThings);
    this.findNeighbor();
    this.findOffer();
    this.findSnow(seconds);
    if (this.playing && now - this.lastSentAt >= 1000 / SEND_RATE) this.sendPose(now);

    if (this.playing) this.shiftView(1 - Math.exp(-12 * seconds));
    const eyes = this.eyes();
    this.orbit.update(eyes, seconds, !this.body.grounded);
    this.leanOver(seconds);
    this.clearView(eyes);
    this.world.boards.update(seconds, this.orbit.camera.position, this.sky.dark, this.renderer.domElement.height);
    const lamps = [...this.everyone().values()].map(({ lamp }) => lamp);
    for (const lamp of lamps) lamp.update(seconds);
    this.lampLights.update(
      [...lamps, ...this.world.boards.lights, ...this.world.island.otherFires(eyes)],
      eyes,
      seconds,
      now / 1000,
    );
    const visitors = this.whoIsThere(seconds);
    this.world.island.update(
      seconds,
      visitors,
      this.orbit.camera,
      eyes,
      this.sky.dark,
      this.renderer.domElement.height,
    );
    const { rain, snow } = this.weatherNow.now;
    this.world.creatures.update(
      seconds,
      visitors,
      this.sky.dark,
      Math.max(rain, snow, this.weatherNow.settled.snow, shareOf('winter')),
      this.orbit.camera.position,
      this.renderer.domElement.height,
    );
    this.splashes.follow(new Map([...this.everyone()].map(([id, { pose }]) => [id, pose])), seconds);
    for (const { cat, skewer } of this.everyone().values()) {
      const { x, y, z } = cat.root.position;
      skewer.stir(this.splashes);
      if (cat.sinking !== null) this.splashes.struggle(x, y, z, cat.sinking, seconds);
      if (cat.soaked) this.splashes.fling(x, y, z, cat.soaked, cat.shaking, seconds);
    }
    this.splashes.update(seconds);
    this.world.particles.update(seconds, this.everyone(), eyes);
    this.me.cat.hasGuest = this.guestOn('');
    for (const [id, { cat }] of this.others) cat.hasGuest = this.guestOn(id);
    this.sky.setShadowReach(
      this.playing ? SHADOW_REACH.play * SHADOW_DISTANCES[this.settings.shadowDistance] : SHADOW_REACH.menu,
    );
    this.sky.hour = HOURS[this.settings.time] ?? (this.isPosing ? MENU_HOUR : (this.time?.hour ?? MENU_HOUR));
    this.sky.aurora = this.aurora;
    this.sky.rainbow = this.seasonSeen === 'pride';
    this.changeWeather(seconds, eyes);
    this.sky.update(seconds, eyes, this.orbit.camera.position);
    this.listen(seconds);
    this.world.decorations.update(
      this.seasonSeen,
      {
        seconds,
        now: this.clock.time(now),
        dark: this.sky.dark,
        height: this.renderer.domElement.height,
        visitors,
      },
      this.orbit.camera.position,
      eyes,
    );
    this.farShadows.update([...this.others.values()].map(({ cat }) => cat));
    this.shareShadows(seconds);
    // Until everyone is there, the graphics card is busy with them, and would have the game wait for each picture
    if (this.waiting.isEmpty) this.portraits.takeWaiting(this.renderer);
    this.findPictures.takeWaiting(this.renderer);
    const draws = performance.now();
    this.card.start();
    this.renderer.render(this.scene, this.orbit.camera);
    this.card.stop();
    const drawing = performance.now() - draws;
    this.labels.update(this.orbit.camera);
    this.frames.add(now, gap, performance.now() - now - drawing, drawing);
  }

  /** Looks at the board while the player plays. */
  private leanOver(seconds: number) {
    const { table, orbit, stick } = this;
    table.look(seconds, this.isPosing);
    table.tell();
    if (orbit.isOff !== table.leans) {
      orbit.isOff = table.leans;
      stick.setOn(!table.leans && !this.isPosing);
    }
    this.me.cat.root.visible = !table.isInside;
  }

  /** Adds those who were here before the player, as many as there's time for, and at least one. */
  private addWaiting(now: number) {
    do {
      const player = this.waiting.take();
      if (!player) return;
      this.addOther(new RemoteAvatar(player), player.id);
    } while (performance.now() < now + ARRIVALS);
  }

  private get crowded() {
    return this.others.size >= CROWD;
  }

  /**
   * Shadows don't have to be drawn as often as everything else on fast screens, where the lights take turns. In a crowd,
   * and with simple shadows, the fire and the lamp do so anyway, as everyone is drawn six more times for each of them.
   * With simple ones, those of the sun further away have a turn of their own as well, as they have the whole camp in them.
   */
  private shareShadows(seconds: number) {
    const { shadowAges, crowded } = this;
    const isSimple = this.settings.shadows === 'simple';
    const rates = isSimple ? SIMPLE_SHADOW_RATES : SHADOW_RATES;
    const sun = this.sky.shadow;
    const fire = this.world.island.fireLight.light.shadow;
    const lamp = this.lampLights.shadow;
    const lights = [
      { shadow: sun, map: sun.map, rate: rates.sun },
      ...(isSimple ? [{ shadow: sun.coarse, map: sun.map, rate: SIMPLE_SHADOW_RATES.coarse }] : []),
      { shadow: fire, map: fire?.map, rate: rates.flames },
      { shadow: lamp, map: lamp?.map, rate: rates.flames },
    ];
    const due = lights.flatMap(({ shadow, map, rate }) => {
      if (!shadow?.autoUpdate) return [];
      const age = (shadowAges.get(shadow) ?? Infinity) + seconds;
      shadowAges.set(shadow, age);
      shadow.autoUpdate = false;
      // In the frame that is the closest to when it should be
      return (age + seconds / 2) * rate >= 1 ? [{ shadow, late: map ? age * rate : Infinity }] : [];
    });
    const most = seconds < 1 / rates.sun ? 1 : crowded || isSimple ? 2 : lights.length;
    for (const [i, { shadow, late }] of due.sort((a, b) => b.late - a.late).entries()) {
      if (i >= most && late < Infinity) continue;
      shadow.autoUpdate = true;
      shadowAges.set(shadow, 0);
      // It's only ever drawn along with the fine one
      if (shadow === sun.coarse) sun.autoUpdate = true;
    }
  }

  /** Everyone else where they are, with less care for those who are far away or not in the picture. */
  private showOthers(now: number, seconds: number) {
    const { camera, yaw } = this.orbit;
    const { height } = this.renderer.domElement;
    startDetail(camera, height / Math.max(1, this.renderer.getPixelRatio()), height);
    this.me.cat.setDistance(this.eyes().distanceTo(camera.position), this.crowded);
    this.view.setFromProjectionMatrix(
      this.projection.multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse),
    );
    const { names } = this.settings;
    for (const [id, other] of this.others) {
      const { root } = other.cat;
      const { position } = root;
      this.around.center.copy(position);
      const distance = position.distanceTo(camera.position);
      root.shadowless = FarShadows.isFor(distance, this.crowded);
      other.isNameless = names === 'nobody' || (names === 'friends' && !this.closeOnes.has(id));
      other.show(this.clock, now, seconds, yaw, {
        distance,
        away: position.distanceTo(this.me.cat.root.position),
        isSeen: this.view.intersectsSphere(this.around),
        crowded: this.crowded,
      });
    }
  }

  /**
   * Rain, snow, fog and lightning, as the player wants it or as it is at the camp. That's always nice while their cat poses,
   * but snow stays where it is.
   */
  private changeWeather(seconds: number, eyes: THREE.Vector3) {
    const { weatherNow, seasonNow, campWeather, sky } = this;
    const nature = natureOf(this.seasonSeen);
    seasonNow.update(nature, seconds);
    this.world.island.plants.setNature(nature);
    this.world.particles.nature = nature;
    const time = this.clock.time(performance.now());
    const storm = campWeather && lightningAt(campWeather, time);
    const { weather: own } = this.settings;
    // In a season of their own, the weather goes along with it, unless the camp's is fixed
    const weatherOf = (when: number) =>
      own !== 'camp' ? own : campWeather ? weatherAt(campWeather, this.seasonSeen, when) : 'clear';
    const ground = {
      hidden: own === 'camp' && this.isPosing,
      lies: shareOf('winter') * WINTER_SNOW,
      turning: seasonNow.turning,
    };
    // Whoever joins finds the puddles that the last rain left
    if (!weatherNow.started && campWeather)
      for (let ago = SETTLED_AFTER; ago > 0; ago--)
        weatherNow.update(weatherOf(time - ago * 1000), 1, null, { ...ground, turning: false });
    weatherNow.update(weatherOf(time), seconds, storm, ground);
    const { now, settled, bolt, flash } = weatherNow;
    Object.assign(sky.weather, { overcast: now.overcast, gloom: now.gloom, haze: now.haze, bolt, flash });
    // Whoever chose a clear sky for themselves doesn't see any of it
    if (weatherNow.isStormy && storm && storm.shape !== sky.lightning?.shape) this.awareness.flash(storm);
    sky.lightning = storm;
    SETTLED.snowCover.value = settled.snow;
    SETTLED.wetness.value = settled.wet;
    SETTLED.puddles.value = settled.puddles;
    SETTLED.rain.value = now.rain;
    this.precipitation.update(seconds, now, eyes);
    this.world.island.wind = now.wind;
  }

  /** What there is to hear around the player. */
  private listen(seconds: number) {
    const { ears } = this.places();
    const { sky, weatherNow } = this;
    this.noises.update(seconds, this.everyone(), ears, this.me);
    this.ambience.update(seconds, {
      ears,
      dark: sky.dark,
      weather: weatherNow.now,
      nature: natureOf(this.seasonSeen),
      lightning: weatherNow.isStormy ? sky.lightning : null,
      creatures: this.world.creatures,
    });
  }

  /** Turns and zooms the camera with a controller. */
  private look(seconds: number) {
    if (pad.mode === 'menu' || this.table.leans) return;
    const { x, y } = pad.look;
    // Slower close to the middle, to look at something exactly
    const pushed = Math.hypot(x, y) * (this.settings.padSensitivity / 100) * seconds;
    this.orbit.turn(x * pushed * LOOK.turn);
    this.orbit.tilt(y * pushed * LOOK.tilt);
    // The arrows go through the menu, where the triggers have nothing else to do
    const [closer, further] = pad.mode === 'look' ? (['r2', 'l2'] as const) : (['up', 'down'] as const);
    const zoom = Number(pad.held.has(further)) - Number(pad.held.has(closer));
    if (zoom) this.orbit.zoom(Math.exp(zoom * LOOK.zoom * seconds));
  }

  /** While the player's cat poses, nobody stands in front of the camera. */
  private clearView(eyes: THREE.Vector3) {
    const { position } = this.orbit.camera;
    const view = new THREE.Line3(position, eyes);
    for (const { cat, angler, isAway } of this.others.values()) {
      const chest = cat.root.position.clone().setY(eyes.y);
      const part = view.closestPointToPointParameter(chest, true);
      const distance = view.at(part, new THREE.Vector3()).distanceTo(chest);
      const isClear = this.posing === null || part > IN_THE_WAY.until || distance > IN_THE_WAY.near;
      angler.root.visible = isClear;
      cat.root.visible = isClear && !isAway;
    }
  }

  private everyone() {
    return new Map<string, Avatar>([[this.myId, this.me], ...this.others]);
  }

  private findOffer() {
    const { x, y, z } = this.body;
    let kind: Offer['kind'] | null = null;
    const rack = land.racks.find(
      (one) => Math.hypot(x - one.x, z - one.z) < RACK_REACH && Math.abs(y - one.y) < RACK_HIGH,
    );
    if (this.playing && this.sinking === null && rack) {
      kind = this.me.cat.hasFloatie ? 'returnFloatie' : 'takeFloatie';
      this.offerSpot.position.set(rack.x, rack.y + RACK_TOP, rack.z);
    }
    const { angler } = this.me;
    if (angler.isFishing) {
      kind = angler.phase === 'bite' ? 'hooked' : angler.phase === 'wait' ? 'reel' : null;
      this.offerSpot.position.copy(angler.spot).setY(ABOVE_WATER);
    } else if (angler.carried && this.findWater()) {
      kind = angler.caught?.kind === 'boot' ? 'throwBack' : 'letGo';
      this.offerSpot.position.copy(angler.carried);
    } else if (!kind) {
      const spot = this.findFish();
      if (spot) {
        kind = 'cast';
        this.offerSpot.position.set(spot.x, ABOVE_WATER, spot.z);
      }
    }
    if (this.playing) kind = this.findMeal() ?? kind;
    const seat = kind ? null : this.findSeat();
    if (seat) kind = 'play';
    if (this.table.sits) kind = null;
    const { offer } = this;
    const isSame =
      seat?.game === offer?.seat?.game &&
      seat?.at === offer?.seat?.at &&
      seat?.seat === offer?.seat?.seat &&
      seat?.other === offer?.seat?.other;
    if (kind === (offer?.kind ?? null) && isSame) return;
    this.offer = kind && { kind, ...(seat && { seat }) };
    this.onOffer(this.offer && { ...this.offer, slot: this.offerSpot.element });
  }

  /** A free seat to play at, for those who have nothing else to do. */
  private findSeat() {
    const { angler, skewer } = this.me;
    const isBusy = angler.phase || skewer.phase || this.errand || this.seat || this.sinking !== null || this.flight;
    if (!this.playing || isBusy || !this.body.grounded || this.isTouching) return null;
    const seat = this.table.findSeat(this.body);
    if (!seat) return null;
    const { x, y, z } = seat.table;
    this.offerSpot.position.set(x, y + (seat.game === 'connectFour' ? ABOVE_TABLE.stands : ABOVE_TABLE.flat), z);
    return seat;
  }

  /** What a pawn becomes, or null to leave it where it was. */
  promote(into: Promotion | null) {
    this.table.promote(into);
  }

  /** Looks at the board or around, or plays once more when it's over. */
  nextAtTable() {
    this.table.next();
  }

  /** Plays that at the table close by, or next at the one where they sit. */
  playGame(game: GameName) {
    if (this.table.sits) this.table.want(game);
    else if (this.offer?.seat) this.sitDown(this.offer.seat, game);
  }

  /** Walks to a seat and sits down there. */
  private sitDown(free: FreeSeat, game: GameName) {
    if (this.hidden) {
      this.me.warn('Nobody can see me', NO_SEAT_SECONDS);
      return;
    }
    if (isLasting(this.currentEmote)) this.stopEmote();
    this.leave('heading', 'hands');
    this.me.thrower.stop();
    const spots = this.table.wayTo(free, this.body);
    const { yaw: facing } = seatAt(free.table, free.seat);
    const goOn = (i: number) => {
      const [spot, next] = [spots[i], spots[i + 1]];
      if (!spot) {
        this.seat = null;
        this.speed = this.body.vx = this.body.vz = 0;
        this.sendPose(performance.now());
        this.send({ type: 'sit-down', table: free.at, seat: free.seat, game });
        return;
      }
      const yaw = next ? Math.atan2(next.x - spot.x, next.z - spot.z) : facing;
      this.seat = { ...spot, yaw, left: ERRAND_SECONDS, arrive: () => goOn(i + 1) };
    };
    goOn(0);
  }

  /** What there is to cook, or to do with what's on the stick. */
  private findMeal(): Offer['kind'] | null {
    const { angler, skewer } = this.me;
    if (skewer.food) {
      this.offerSpot.position.copy(skewer.food).setY(skewer.food.y + ABOVE_FOOD);
      if (skewer.phase === 'hold') return 'eat';
      if (skewer.stage === 'burning') return 'takeOffBurning';
      return skewer.stage === 'golden' ? 'takeOffDone' : 'takeOff';
    }
    const { x, y, z } = this.body;
    const fire = fireNear(x, z);
    const far = Math.hypot(x - fire.x, z - fire.z);
    const isBusy = skewer.phase || angler.isFishing || this.errand || this.seat || this.sinking !== null;
    if (far > COOK_OFFERED || !this.body.grounded || isBusy || this.isTouching) return null;
    if (fire.burns && isInFire(land, this.body)) return null;
    const caught = angler.carried && angler.caught;
    if (angler.phase && !(caught && isEdible(caught))) return null;
    this.offerSpot.position.set(fire.x, y + ABOVE_FIRE, fire.z);
    if (!fire.burns) return 'kindle';
    return caught ? 'cookCatch' : 'cook';
  }

  /** Goes to where the stick reaches the fire, next to whoever stands there already, and cooks. */
  cook(food: Food | 'catch') {
    if (!this.playing || (this.offer?.kind !== 'cook' && this.offer?.kind !== 'cookCatch')) return;
    const fire = land.fireNear(this.body.x, this.body.z);
    const way = Math.atan2(this.body.x - fire.x, this.body.z - fire.z);
    const spots = BESIDE_FIRE.map((turned) => ({
      x: fire.x + Math.sin(way + turned) * COOK_AT,
      z: fire.z + Math.cos(way + turned) * COOK_AT,
    }));
    const isFree = ({ x, z }: Point) =>
      !land.isBlocked(x, z) &&
      [...this.others.values()].every(({ pose }) => Math.hypot(pose.x - x, pose.z - z) > ELBOW_ROOM);
    const spot = spots.find(isFree) ?? spots[0];
    if (!spot) return;
    if (isLasting(this.currentEmote)) this.stopEmote();
    this.leave('heading', 'hands');
    const yaw = Math.atan2(fire.x - spot.x, fire.z - spot.z);
    const arrive = () => {
      this.seat = null;
      this.speed = this.body.vx = this.body.vz = 0;
      // The camp has to know that they've stopped, or the last step would take it off the fire again
      this.sendPose(performance.now());
      this.me.thrower.stop();
      this.send({ type: 'cook', food });
    };
    this.seat = { ...spot, yaw, left: ERRAND_SECONDS, arrive };
  }

  /** Whether there's something in its paws that goes on while it sits down. */
  private get isBusy() {
    return this.me.angler.isFishing || this.me.skewer.phase !== null;
  }

  takeOffer() {
    if (this.table.sits) {
      this.table.next();
      return;
    }
    switch (this.offer?.kind) {
      case 'play':
        // Whoever is there first picks one of them
        if (this.offer.seat?.other) this.sitDown(this.offer.seat, this.offer.seat.game);
        break;
      case 'kindle':
        this.send({ type: 'kindle' });
        break;
      case 'cookCatch':
        this.cook('catch');
        break;
      case 'takeOff':
      case 'takeOffDone':
      case 'takeOffBurning':
        this.send({ type: 'take' });
        break;
      case 'eat':
        this.send({ type: 'eat' });
        break;
      case 'takeFloatie':
      case 'returnFloatie':
        this.setFloatie(this.offer.kind === 'takeFloatie');
        break;
      case 'cast':
        this.cast();
        break;
      case 'reel':
      case 'hooked':
        this.send({ type: 'reel' });
        break;
      case 'letGo':
      case 'throwBack':
        this.letGo(this.findWater());
    }
  }

  /** Where the player's line would go: into the water ahead, if they're standing or sitting still. */
  private findFish() {
    const { currentEmote, body } = this;
    const settled = body.grounded && this.speed < 0.1 && this.sinking === null;
    const busy =
      this.me.angler.phase || this.me.skewer.phase || this.errand || this.seat || this.before || this.heading;
    if (!this.playing || !settled || busy || (currentEmote && currentEmote !== 'sit')) return null;
    const ahead = (distance: number) => ({
      x: body.x + Math.sin(this.yaw) * distance,
      z: body.z + Math.cos(this.yaw) * distance,
    });
    return CASTS.map(ahead).find((spot) => hasFish(land, spot)) ?? null;
  }

  /** Where to throw back a catch, if there's water close by. */
  private findWater() {
    if (!this.playing || this.sinking !== null || this.isTouching || isLying(this.currentEmote)) return null;
    if (this.body.y > THROWS_FROM) return null;
    for (const turn of AROUND) {
      const yaw = this.yaw + turn;
      for (const distance of CASTS) {
        const spot = { x: this.body.x + Math.sin(yaw) * distance, z: this.body.z + Math.cos(yaw) * distance };
        if (hasFish(land, spot)) return spot;
      }
    }
    return null;
  }

  private letGo(at: Point | null) {
    if (!at || !this.me.angler.carried) return;
    this.send({ type: 'release', at });
    this.me.angler.release(at);
    // Ready for the next one
    if (this.speed < 0.1 && this.currentEmote !== 'sit') this.faceTo(at);
  }

  private faceTo({ x, z }: Point) {
    this.heading = { yaw: Math.atan2(x - this.body.x, z - this.body.z), calm: true };
  }

  private cast() {
    const spot = this.findFish();
    if (!spot) return;
    // The camp has to know that they've stopped, or it takes the last step for leaving again
    this.sendPose(performance.now());
    this.me.thrower.stop();
    this.send({ type: 'cast', at: spot });
    this.me.angler.cast(spot);
  }

  /** Shows on the player themselves that they are writing something. */
  set isTyping(on: boolean) {
    this.me.isTyping = on;
  }

  private setFloatie(on: boolean) {
    this.me.cat.setFloatie(on);
    this.send({ type: 'floatie', on });
  }

  /** Whether the player's floatie carries them right now. */
  private get isFloating() {
    const { x, y, z } = this.body;
    return this.me.cat.hasFloatie && y <= -FLOAT_DEPTH && land.terrainHeight(x, z) < -FLOAT_DEPTH;
  }

  /** Whether it's too deep around the player to lie down, floating or not. */
  private get isInWater() {
    const { x, y, z } = this.body;
    if (land.inSpring(this.body) > LIES_IN) return true;
    return this.isFloating || (y < -LIES_IN && land.terrainHeight(x, z) < 0);
  }

  private findNeighbor() {
    const { currentEmote, neighbor } = this;
    const busy = !this.playing || this.errand || isTouch(currentEmote) || this.table.sits;
    const mine = this.me.cat.root.position;
    const isFree = !this.me.skewer.phase && !this.me.angler.phase;
    if (this.treat && performance.now() > this.treat.until) this.treat = null;
    let closest: Neighbor | null = null;
    let least = Infinity;
    for (const [id, { cat, angler, skewer }] of busy ? [] : this.others) {
      const { position } = cat.root;
      const distance = Math.hypot(position.x - mine.x, position.z - mine.z);
      const known = id === neighbor?.id;
      if (distance > (known ? NEIGHBOR.far : NEIGHBOR.near)) continue;
      if (Math.abs(position.y - mine.y) > SAME_LEVEL || cat.currentEmote === 'hug') continue;
      const kept = known && this.keepNeighbor;
      const food = isFree && this.treat?.from === id ? skewer.ready : null;
      // Whoever holds something out to the player comes first
      const rank = kept ? -1 : food ? 0 : distance;
      if (rank >= least) continue;
      const dances = cat.dance !== null && cat.dance.seed !== this.me.cat.dance?.seed;
      const hungry = this.me.skewer.phase === 'hold' && !skewer.phase && !angler.phase;
      const treat = food && describeSnack(food, this.clock.time(performance.now()));
      // Open arms are for one player, and nobody else gets to hug them
      const open = cat.currentEmote === 'openArms' && cat.other === this.myId;
      closest = { id, open, dances, hungry, treat };
      least = rank;
    }
    const isSame = NEIGHBOR_PARTS.every((part) => closest?.[part] === neighbor?.[part]);
    if (isSame) return;
    if (neighbor) this.others.get(neighbor.id)?.makeRoom(false);
    this.neighbor = closest;
    const slot = closest && this.others.get(closest.id)?.makeRoom(true);
    this.onNeighbor(closest && slot ? { ...closest, slot } : null);
  }

  /** Brings those who pat or hug together, and ends it once one of them is gone. */
  private joinPaws() {
    const cats = this.everyone();
    this.patting = null;
    for (const { cat } of cats.values()) {
      if (!isTouch(cat.currentEmote)) continue;
      if (cat.other === this.myId && cat.currentEmote === 'pat') this.patting = cat;
      const other = cats.get(cat.other ?? '')?.cat;
      const distance = other?.root.position.distanceTo(cat.root.position) ?? Infinity;
      if (!other || distance > TOUCH_REACH) {
        cat.stopLooping();
      } else if (cat.currentEmote === 'pat') {
        cat.reachFor.copy(other.headSpot(cat.root.position));
        if (cat.emoteSeconds < PAT.bow) other.pat(cat.root.position, cat.isPatting);
      } else if (other.currentEmote !== 'hug' && cat.emoteSeconds > HUG_PATIENCE) {
        cat.stopLooping();
      }
    }
  }

  /** The way to face to see whoever the player is busy with. */
  private facing() {
    const { angler } = this.me;
    if ((angler.isFishing || this.showing) && this.currentEmote !== 'sit') {
      // A catch is for everyone to see, which is where the camera is
      if (this.showing) return this.orbit.yaw;
      return Math.atan2(angler.spot.x - this.body.x, angler.spot.z - this.body.z);
    }
    if (this.patting && (!this.currentEmote || this.currentEmote === 'dance') && !this.errand) {
      const { x, z } = this.patting.root.position;
      return Math.atan2(x - this.body.x, z - this.body.z);
    }
    const id =
      this.errand?.to ??
      this.hands?.other ??
      (isTouch(this.currentEmote) || this.currentEmote === 'openArms' ? this.me.cat.other : null);
    const other = id === null ? undefined : this.others.get(id)?.cat;
    if (!other) return null;
    const pat = (this.errand?.touch ?? this.currentEmote) === 'pat';
    const { x, z } = pat ? other.headTop() : other.root.position;
    const yaw = Math.atan2(x - this.body.x, z - this.body.z);
    if (pat && this.errand) this.patSide = Math.sign(turn(yaw, this.orbit.yaw)) || 1;
    if (pat) return yaw + PAT.turn * this.patSide;
    return yaw;
  }

  /** Everyone on the island, for the animals. */
  private whoIsThere(seconds: number) {
    const cats = new Map([['', this.me], ...this.others]);
    for (const id of this.visitors.keys()) if (!cats.has(id)) this.visitors.delete(id);
    for (const [id, { cat }] of cats) {
      const { x, y, z } = cat.root.position;
      const known = this.visitors.get(id);
      const who = id || this.myId;
      const seen = known?.cat === cat && known.id === who ? known : new Someone(who, cat);
      // A head with a paw on it is no place to land either
      const moved = Math.hypot(seen.x - x, seen.y - y, seen.z - z) > 0.005 || cat.isPatted || isTouch(cat.currentEmote);
      Object.assign(seen, { x, y, z, still: moved ? 0 : seen.still + seconds });
      this.visitors.set(id, seen);
    }
    return [...this.visitors.values()];
  }

  private guestOn(id: string) {
    const visitor = this.visitors.get(id);
    return visitor !== undefined && this.world.creatures.sitsOn(visitor);
  }

  /** Whether the direction held only turns the cat for now, towards `yaw`. */
  private isTapping(yaw: number, seconds: number) {
    // A stick only has to lean a little for that
    const lean = this.controls.lean();
    if (lean !== null) {
      const turns = lean < LEAN && this.body.grounded && !this.isTouching;
      if (turns) this.heading = { yaw, calm: false };
      return turns;
    }
    const keys = this.controls.directions;
    const { tap } = this;
    if (keys && !tap.keys) {
      const settled = isLasting(this.currentEmote);
      const stands = this.body.grounded && !this.controls.hurries && !this.isTouching && this.speed < WALK_SPEED / 4;
      const turns = settled || Math.abs(turn(this.yaw, yaw)) > TAP.ahead;
      tap.left = stands && turns ? TAP.seconds : 0;
    } else {
      tap.left -= seconds;
    }
    const taps = keys > 0 && tap.left > 0;
    // Two keys are never let go of at quite the same time, so only another one changes the way
    if (taps && keys > tap.keys) this.heading = { yaw, calm: false };
    tap.keys = keys;
    return taps;
  }

  /** The way to a spot, slowing down close to it. */
  private towards(x: number, z: number) {
    const way = new THREE.Vector2(x - this.body.x, z - this.body.z);
    const distance = way.length();
    way.multiplyScalar(Math.min(1, distance / SLOW_DOWN) / distance);
    return { x: way.x, z: way.y };
  }

  /** Out of its depth: struggles, goes under, and washes up on the beach nearby. */
  private sink(seconds: number, sinking: number) {
    const { body } = this;
    this.controls.takeJump();
    const time = (this.sinking = sinking + seconds);
    const target = -WADE_DEPTH - 0.04 - sinkDepth(time, SINK_DEPTH - WADE_DEPTH);
    body.y += (target - body.y) * (1 - Math.exp(-14 * seconds));
    if (land.terrainHeight(body.x, body.z) > -SINK_DEPTH) {
      // Out to where the coast is further away
      const from = (dx: number, dz: number) => land.coastDistance(body.x + dx, body.z + dz);
      const [outX, outZ] = [from(1, 0) - from(-1, 0), from(0, 1) - from(0, -1)];
      const away = (DRIFT * seconds) / Math.max(0.01, Math.hypot(outX, outZ));
      body.x += outX * away;
      body.z += outZ * away;
    }
    this.speed = 0;
    if (time < SINKING.gone) return;
    const { x, z } = this.pose();
    const shore = land.shoreNear(x, z);
    this.sinking = null;
    const y = land.floorHeight(shore.x, shore.z) + WASHED_UP;
    // Looking at the sea it came from
    Object.assign(body, { ...shore, ...STANDING, y, grounded: false });
    this.yaw = Math.atan2(x - shore.x, z - shore.z);
    this.sendPose(performance.now());
  }

  /** Straight ahead, up, down and through everything. */
  private soar(seconds: number) {
    const { body, controls, orbit } = this;
    // On phones, every tap gives a little push
    if (controls.takeJump()) this.drift.y = FLIGHT.speed;
    const { x: side, y: back } = controls.direction();
    const [sin, cos] = [Math.sin(orbit.yaw), Math.cos(orbit.yaw)];
    const way = new THREE.Vector3(side * cos + back * sin, controls.lift, back * cos - side * sin);
    way.clampLength(0, 1).multiplyScalar(controls.run ? FLIGHT.fast : FLIGHT.speed);
    this.drift.lerp(way, 1 - Math.exp(-FLIGHT_EASE * seconds));

    const [x, z] = [body.x + this.drift.x * seconds, body.z + this.drift.z * seconds];
    if (canFlyTo(land, x, z)) Object.assign(body, { x, z });
    const floor = Math.max(land.terrainHeight(body.x, body.z), 0);
    body.y = THREE.MathUtils.clamp(body.y + this.drift.y * seconds, floor, FLIGHT.top);
    body.grounded = false;
    body.rise = 0;
    const pace = Math.hypot(way.x, way.z);
    if (pace > 0) this.yaw += turn(this.yaw, Math.atan2(way.x, way.z)) * (1 - Math.exp(-10 * seconds));
    if (way.lengthSq() > 0) this.me.cat.stopLooping();
    this.speed = Math.hypot(this.drift.x, this.drift.z);
    this.leave();
  }
  private drift = new THREE.Vector3();

  private walk(seconds: number) {
    this.orbit.keepsUp = this.flight !== null;
    if (this.flight === 'up') {
      if (this.table.sits) this.table.forget();
      this.soar(seconds);
      return;
    }
    if (this.flight === 'landing' && this.body.grounded) {
      this.flight = null;
      this.sendPose(performance.now());
      this.send({ type: 'ghost', flying: false });
    }
    if (this.sinking !== null) {
      this.sink(seconds, this.sinking);
      return;
    }
    if (this.table.sits) {
      this.stay(seconds);
      return;
    }
    this.scooping = Math.max(0, this.scooping - seconds);
    if (this.scooping > 0) {
      this.controls.takeJump();
      if (this.heading) this.yaw += turn(this.yaw, this.heading.yaw) * (1 - Math.exp(-14 * seconds));
      return;
    }
    const direction = this.controls.direction();
    const steering = direction.lengthSq() > 0;
    // Up on the keyboard is away from the camera
    const sin = Math.sin(this.orbit.yaw);
    const cos = Math.cos(this.orbit.yaw);
    let x = direction.x * cos + direction.y * sin;
    let z = direction.y * cos - direction.x * sin;
    const way = Math.atan2(x, z);
    const moving = steering && !this.isTapping(way, seconds);
    if (!steering) this.tap.keys = 0;
    if (!moving) x = z = 0;

    let jump = this.controls.takeJump();
    if (jump && (this.currentEmote === 'sit' || isLying(this.currentEmote))) {
      // Getting up comes first
      this.stopEmote();
      jump = false;
    }
    // Whoever takes over the wheel has changed their mind
    if (steering || jump) this.leave('heading');
    if (this.patting) this.before = this.remember();
    const back = this.goBack(seconds);
    const { errand, hands } = this;
    if (hands && (hands.left -= seconds) <= 0) this.hands = null;
    let wayBack: number | null = null;
    if (errand) {
      const other = this.others.get(errand.to);
      errand.left -= seconds;
      if (!other) {
        this.errand = null;
      } else if (errand.left <= 0) {
        // Something is in the way, so from here
        this.finishErrand();
      } else {
        const { x: placeX, y: placeZ } = this.placeBeside(other, errand.touch);
        if (Math.hypot(placeX - this.body.x, placeZ - this.body.z) < ARRIVED) this.finishErrand();
        else ({ x, z } = this.towards(placeX, placeZ));
      }
    } else if (this.seat) {
      const { seat } = this;
      seat.left -= seconds;
      const far = Math.hypot(seat.x - this.body.x, seat.z - this.body.z) > ARRIVED;
      if (far) ({ x, z } = this.towards(seat.x, seat.z));
      this.heading = { yaw: seat.yaw, calm: true };
      if (seat.left <= 0 || (!far && Math.abs(turn(this.yaw, seat.yaw)) < TAP.ahead)) seat.arrive();
    } else if (back) {
      ({ x, z } = this.towards(back.x, back.z));
      wayBack = Math.atan2(x, z);
      // Turning around comes first
      const ahead = Math.max(0, Math.cos(turn(this.yaw, wayBack)));
      x *= ahead;
      z *= ahead;
    }
    const before = { x: this.body.x, z: this.body.z };
    step(
      land,
      this.body,
      {
        x,
        z,
        run: this.controls.run,
        jump,
        floats: this.me.cat.hasFloatie,
        isCold: !fireNear(this.body.x, this.body.z).burns,
      },
      seconds,
      extras.in(this.seasonSeen),
    );
    if (this.body.y <= -WADE_DEPTH && land.isDeep(this.body.x, this.body.z, this.body.y)) {
      this.sinking = 0;
      this.body.grounded = false;
      this.leave();
      this.letGo(this.body);
      this.heading = null;
      this.me.cat.stopLooping();
      return;
    }

    if (moving) this.yaw += turn(this.yaw, way) * (1 - Math.exp(-14 * seconds));
    if (moving || this.isTouching || this.me.angler.isFishing) this.heading = null;
    // Whoever turns away while they hold their arms open means it
    if (this.heading !== null && this.currentEmote === 'openArms') this.me.cat.other = null;
    const { angler } = this.me;
    this.showing = angler.phase === 'pull' || (angler.phase === 'carry' && angler.time < PROUD / 2);
    const facing = moving ? null : (wayBack ?? this.heading?.yaw ?? this.facing());
    if (facing !== null && (wayBack !== null || this.showing || this.heading?.calm)) {
      const speed = THREE.MathUtils.clamp(turn(this.yaw, facing) * CALM.slowDown, -CALM.speed, CALM.speed);
      this.spin += (speed - this.spin) * (1 - Math.exp(-CALM.ease * seconds));
      this.yaw += this.spin * seconds;
    } else {
      this.spin = 0;
      if (facing !== null) this.yaw += turn(this.yaw, facing) * (1 - Math.exp(-10 * seconds));
    }
    if (this.heading && Math.abs(turn(this.yaw, this.heading.yaw)) < 0.01) this.heading = null;
    if (moving || !this.body.grounded) this.me.cat.stopLooping();
    if (seconds > 0) this.speed = Math.hypot(this.body.x - before.x, this.body.z - before.z) / seconds;
  }

  /** On a bench at a table, or on the way onto it or off it. */
  private stay(seconds: number) {
    this.leave();
    this.speed = 0;
    const { yaw, arrived } = this.table.keep(this.body, this.yaw, seconds, this.controls);
    this.yaw = yaw;
    if (!this.body.grounded) this.me.cat.stopLooping();
    // The camera is behind them when they look up from the board
    if (arrived) this.orbit.yaw += turn(this.orbit.yaw, yaw + Math.PI);
    if (this.table.isSettled && !this.currentEmote) this.act('sit', null);
  }

  private sendPose(now: number) {
    const pose = this.pose();
    const text = JSON.stringify(pose);
    if (text === this.lastSent) return;
    this.lastSent = text;
    this.lastSentAt = now;
    this.send({ type: 'move', pose });
  }

  private moveTo(pose: Pose) {
    Object.assign(this.body, { x: pose.x, y: pose.y, z: pose.z, ...STANDING, grounded: pose.grounded });
    this.yaw = pose.yaw;
    this.leave('errand', 'hands');
    this.sinking = null;
    this.speed = 0;
    this.lastSent = JSON.stringify(this.pose());
  }

  private eyes() {
    const emote = this.me.cat.currentEmote;
    const low = isLying(emote) ? LOW_EYES.lie : emote === 'sit' ? LOW_EYES.sit : EYE_HEIGHT;
    // From all of it up to its face, the closer the player zooms in on it
    const closer = THREE.MathUtils.smoothstep(1 - this.orbit.distance / this.fit, 0, 1 - MENU_ZOOM.min);
    const height = this.isPosing
      ? THREE.MathUtils.lerp(Math.min(low, MENU_FRAME.middle + this.me.cat.taller / 2), low, closer)
      : low;
    // The camera doesn't go under with it
    const y = this.sinking === null ? this.body.y : Math.max(this.body.y, -WADE_DEPTH);
    return new THREE.Vector3(this.body.x, y + height, this.body.z);
  }

  /** Where the player listens from, and where everyone else is. */
  places(): Places {
    const headOf = ({ cat }: Avatar) => {
      const { x, y, z } = cat.root.position;
      return { x, y, z };
    };
    return {
      ears: { ...headOf(this.me), yaw: this.orbit.yaw },
      others: new Map([...this.others].map(([id, other]) => [id, headOf(other)])),
    };
  }

  /** Which way the player looks, for the map. */
  get direction() {
    return this.me.cat.root.rotation.y;
  }

  showVoice(id: string, heard: Heard | null) {
    this.everyone().get(id)?.showVoice(heard);
  }

  private addOther(avatar: RemoteAvatar, id: string) {
    this.others.set(id, avatar);
    this.numbered.set(avatar.number, avatar);
    this.scene.add(avatar.cat.root, avatar.angler.root, avatar.lamp.root, avatar.skewer.root);
    this.labels.add(avatar.label);
  }

  private removeOther(id: string) {
    const other = this.others.get(id);
    if (!other) return;
    this.labels.remove(other.label);
    other.dispose();
    this.others.delete(id);
    this.numbered.delete(other.number);
  }

  private clearOthers() {
    this.waiting.clear();
    for (const id of this.others.keys()) this.removeOther(id);
  }

  private resize() {
    const { clientWidth: width, clientHeight: height } = this.container;
    if (!width || !height) return;
    const { camera } = this.orbit;
    const ratio = Math.min(window.devicePixelRatio, 2) * RESOLUTIONS[this.settings.resolution];
    const size = this.renderer.getSize(new THREE.Vector2());
    // Only when it changes, as that clears the picture
    if (ratio !== this.renderer.getPixelRatio() || size.x !== width || size.y !== height) {
      this.renderer.setPixelRatio(ratio);
      this.renderer.setSize(width, height);
      this.labels.setSize(width, height);
      // The next one can't wait
      this.dueAt = 0;
    }
    camera.aspect = width / height;
    camera.fov = this.isPosing ? FIELD_OF_VIEW.usual : this.settings.fieldOfView;
    this.orbit.looksUp = !this.isPosing;
    if (this.isPosing) {
      // The cat stands in the middle of what the menu leaves free, as big as fits
      const { left, bottom, top } = this.menu;
      // Not even next to a menu that covers nearly everything does it end up far away
      const free = {
        width: Math.max(width * MENU_FRAME.least, width - left),
        height: Math.max(height * MENU_FRAME.least, height - bottom - top),
      };
      const metres =
        Math.max(MENU_FRAME.width / free.width, (MENU_FRAME.height + this.me.cat.taller) / free.height) * height;
      const fit = metres / (2 * Math.tan(THREE.MathUtils.degToRad(camera.fov / 2)));
      // Still zoomed in as much as before
      const zoom = this.orbit.range === DISTANCE ? 1 : this.orbit.distance / this.fit;
      this.fit = fit;
      this.orbit.distance = fit * zoom;
      this.orbit.range = { min: fit * MENU_ZOOM.min, max: fit * MENU_ZOOM.max };
    } else this.orbit.range = DISTANCE;
    this.shiftView(this.playing ? 0 : 1);
    camera.updateProjectionMatrix();
  }

  /** Moves the picture over to what the menu leaves free, or back: all the way at 1. */
  private shiftView(part: number) {
    const { left, bottom, top } = this.menu;
    const target = this.isPosing
      ? new THREE.Vector2(-left / 2, (bottom - top) / 2)
      : new THREE.Vector2(0, this.table.wants ? PANEL / 2 : 0);
    if (part > 0 && part < 1 && this.shift.equals(target)) return;
    this.shift.lerp(target, part);
    if (this.shift.distanceTo(target) < 0.5) this.shift.copy(target);
    const { clientWidth: width, clientHeight: height } = this.container;
    this.orbit.camera.setViewOffset(width, height, this.shift.x, this.shift.y, width, height);
  }
}
