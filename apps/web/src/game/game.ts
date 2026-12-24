import * as THREE from 'three';
import { CSS2DRenderer } from 'three/addons/renderers/CSS2DRenderer.js';

import {
  floorHeight,
  isLasting,
  isLying,
  lieDown,
  SEEDS,
  SEND_RATE,
  SPAWN,
  step,
  WALK_SPEED,
  type Body,
  type ClientEvent,
  type Dance,
  type Emote,
  type Look,
  type PickedEmote,
  type Pose,
  type ServerEvent,
} from '@campfire/shared';
import { DEFAULT_SETTINGS, PLANTS, RESOLUTIONS, type Settings } from '@/settings';

import { Avatar, RemoteAvatar } from './avatar';
import { catShapes } from './cat-shapes';
import { Keyboard, OrbitCamera } from './controls';
import { Creatures, type Visitor } from './creatures';
import { Island } from './island';
import { Portraits } from './portraits';
import { ServerClock, turn } from './remote-motion';
import { Sky } from './sky';

/** The point on the player the camera looks at. */
const EYE_HEIGHT = 0.85;
/** The same for those who don't stand up. */
const LOW_EYES = { sit: 0.72, lie: 0.42 };
/** How far around the player there are shadows, in metres. The menu shows little of the island, but up close. */
const SHADOW_REACH = { menu: 9, play: 26 };
/** How close someone dancing has to be to dance along, in metres, and how far they can go before that ends. */
const PARTNER = { near: 2.5, far: 3 };
/** A frame never counts for more than this, so a pause doesn't end in a leap. */
const LONGEST_FRAME = 0.05;
const MENU_CAMERA = { yaw: 0.12, pitch: 0.05, distance: 2.6 };
/** The room the cat gets in the menu, in metres, and the height of its middle. */
const MENU_FRAME = { width: 1.15, height: 1.6, middle: 0.64 };
const PLAY_CAMERA = { yaw: 0, pitch: 0.3, distance: 5.2 };

/** The 3D world: the island, the player's own cat and everyone else's. */
export class Game {
  readonly portraits: Portraits;
  private renderer = new THREE.WebGLRenderer({ antialias: true, powerPreference: 'high-performance' });
  private labels = new CSS2DRenderer();
  private scene = new THREE.Scene();
  private sky = new Sky();
  private island = new Island();
  private creatures = new Creatures(this.island.plants.flowers);
  private visitors = new Map<string, Visitor>();
  private listeners = new AbortController();
  private keyboard = new Keyboard(this.listeners.signal);
  private orbit: OrbitCamera;
  private resizes: ResizeObserver;

  private readonly me: Avatar;
  private body: Body = {
    x: SPAWN.x,
    y: floorHeight(SPAWN.x, SPAWN.z),
    z: SPAWN.z,
    rise: 0,
    grounded: true,
    pace: WALK_SPEED,
  };
  private yaw = 0;
  private speed = 0;
  private playing = false;
  private menu = { left: 0, bottom: 0 };
  private settings = DEFAULT_SETTINGS;
  /** When the last frames were drawn. */
  private frames: number[] = [];

  private myId = '';
  private others = new Map<string, RemoteAvatar>();
  private clock = new ServerClock();
  /** Who there is to dance along with: the closest one who dances something else. */
  private partner: string | null = null;
  /** Hears about it when that changes, and where on them to offer it. */
  onPartner: (partner: { id: string; slot: HTMLElement } | null) => void = () => {};
  private lastSent = '';
  private lastSentAt = 0;
  private lastFrame = performance.now();

  constructor(
    private container: HTMLElement,
    look: Look,
    private send: (event: ClientEvent) => void,
  ) {
    const canvas = this.renderer.domElement;
    canvas.className = 'game-canvas';
    this.labels.domElement.className = 'game-labels';
    container.append(canvas, this.labels.domElement);

    this.renderer.shadowMap.enabled = true;
    this.scene.fog = this.sky.fog;
    this.scene.add(this.sky.root, this.island.root, this.creatures.root);

    this.orbit = new OrbitCamera(canvas, this.listeners.signal);
    Object.assign(this.orbit, MENU_CAMERA);
    this.me = new Avatar(look);
    this.scene.add(this.me.cat.root);
    this.portraits = new Portraits(look);
    this.portraits.prepare(this.renderer, this.scene);
    this.orbit.snap(this.eyes());
    // In the menu, dragging turns the cat around
    canvas.addEventListener(
      'pointermove',
      (event) => {
        if (!this.playing && event.buttons) this.yaw += event.movementX * 0.012;
      },
      { signal: this.listeners.signal },
    );

    this.resizes = new ResizeObserver(() => this.resize());
    this.resizes.observe(container);
    this.resize();
    this.renderer.setAnimationLoop(() => this.frame());
  }

  setLook(look: Look) {
    this.me.cat.setLook(look);
  }

  setSettings(settings: Settings) {
    this.settings = settings;
    this.sky.setShadows(settings.shadows);
    this.island.plants.setAmount(PLANTS[settings.plants]);
    this.creatures.root.visible = settings.animals;
    this.resize();
  }

  /** Frames drawn in the last second. */
  get fps() {
    return this.frames.length;
  }

  setMenuSize(left: number, bottom: number) {
    this.menu = { left, bottom };
    this.resize();
    if (!this.playing) this.orbit.snap(this.eyes());
  }

  /** Where the player is now. */
  pose(): Pose {
    const round = (value: number) => Math.round(value * 1000) / 1000;
    const { x, y, z, grounded } = this.body;
    return { x: round(x), y: round(y), z: round(z), yaw: round(this.yaw), speed: round(this.speed), grounded };
  }

  /** What the player's cat is doing. */
  get currentEmote() {
    return this.me.cat.currentEmote;
  }

  /** Asking for the same thing again ends it, except that whoever lies down rolls over. */
  emote(picked: PickedEmote) {
    if (!this.playing) return;
    const { currentEmote } = this;
    if (picked === currentEmote && picked !== 'lie' && isLasting(picked)) {
      this.stopEmote();
      return;
    }
    const emote = picked === 'lie' ? lieDown(currentEmote) : picked;
    this.act(emote, emote === 'dance' ? this.danceNow(Math.floor(Math.random() * SEEDS)) : null);
  }

  /** Joins the closest dance, move for move. */
  danceAlong() {
    const dance = this.partner && this.others.get(this.partner)?.cat.dance;
    if (dance) this.act('dance', dance);
  }

  private danceNow(seed: number): Dance {
    return { seed, since: this.clock.time(performance.now()) };
  }

  private act(emote: Emote, dance: Dance | null) {
    // Whoever let go of the keys has stopped, even if the next frame is yet to show it. That goes out first,
    // or the last steps would end an emote that lasts until the player moves.
    if (this.keyboard.direction().lengthSq() === 0) this.speed = 0;
    this.sendPose(performance.now());
    this.me.cat.play(emote, dance);
    this.send({ type: 'emote', emote, seed: dance?.seed });
  }

  /** After losing the connection, the camp has to hear what the cat is still doing. */
  private goOn() {
    const { currentEmote } = this;
    if (!isLasting(currentEmote)) return;
    const seed = this.me.cat.dance?.seed;
    // The server's clock may be another one now
    if (seed !== undefined) this.me.cat.correct(this.danceNow(seed));
    this.send({ type: 'emote', emote: currentEmote, seed });
  }

  /** Gets up, or stops dancing. */
  stopEmote() {
    this.me.cat.stopLooping();
    this.send({ type: 'emote', emote: null });
  }

  handle(event: ServerEvent) {
    const now = performance.now();
    switch (event.type) {
      case 'welcome': {
        this.clearOthers();
        this.clock = new ServerClock();
        this.clock.sync(event.time, now);
        this.myId = event.you;
        for (const player of event.players) {
          if (player.id === event.you) this.moveTo(player.pose);
          else this.addOther(new RemoteAvatar(player), player.id);
        }
        if (this.playing) this.goOn();
        else Object.assign(this.orbit, PLAY_CAMERA);
        this.playing = true;
        // A press from before joining doesn't count
        this.keyboard.takeJump();
        this.orbit.enabled = true;
        this.resize();
        break;
      }
      case 'joined':
        this.addOther(new RemoteAvatar(event.player), event.player.id);
        break;
      case 'left':
        this.others.get(event.id)?.dispose();
        this.others.delete(event.id);
        break;
      case 'moves':
        this.clock.sync(event.time, now);
        for (const [id, pose] of event.moves) this.others.get(id)?.motion.add(event.time, pose);
        break;
      case 'emote':
        if (event.id !== this.myId) this.others.get(event.id)?.playLater(event.emote, event.dance, now);
        else if (event.dance) this.me.cat.correct(event.dance);
        break;
      case 'chat':
        (event.id === this.myId ? this.me : this.others.get(event.id))?.say(event.text);
        break;
      case 'correct':
        this.moveTo(event.pose);
    }
  }

  /** Back to the menu. */
  stop() {
    this.playing = false;
    this.clearOthers();
    this.moveTo({ ...SPAWN, y: floorHeight(SPAWN.x, SPAWN.z), yaw: 0, speed: 0, grounded: true });
    this.me.cat.stopLooping();
    Object.assign(this.orbit, MENU_CAMERA);
    this.orbit.enabled = false;
    this.resize();
    this.orbit.snap(this.eyes());
  }

  dispose() {
    this.renderer.setAnimationLoop(null);
    this.listeners.abort();
    this.resizes.disconnect();
    this.clearOthers();
    this.me.dispose();
    this.portraits.dispose();
    this.creatures.dispose();
    this.island.dispose();
    this.sky.dispose();
    catShapes.dispose();
    this.renderer.dispose();
    this.renderer.domElement.remove();
    this.labels.domElement.remove();
  }

  private frame() {
    const now = performance.now();
    const seconds = Math.min(LONGEST_FRAME, (now - this.lastFrame) / 1000);
    this.lastFrame = now;
    this.frames.push(now);
    while ((this.frames[0] ?? now) <= now - 1000) this.frames.shift();

    if (this.playing) this.walk(seconds);
    this.me.update(this.pose(), seconds, this.clock.time(now));
    for (const other of this.others.values()) other.show(this.clock, now, seconds);
    this.findPartner();
    if (this.playing && now - this.lastSentAt >= 1000 / SEND_RATE) this.sendPose(now);

    const eyes = this.eyes();
    this.orbit.update(eyes, seconds);
    const visitors = this.whoIsThere(seconds);
    this.island.update(seconds, visitors, this.orbit.camera.position, eyes);
    this.creatures.update(seconds, visitors);
    this.me.cat.hasGuest = this.guestOn('');
    for (const [id, { cat }] of this.others) cat.hasGuest = this.guestOn(id);
    this.sky.setShadowReach(this.playing ? SHADOW_REACH.play : SHADOW_REACH.menu);
    this.sky.update(seconds, eyes, this.orbit.camera.position);
    this.portraits.takeNext(this.renderer);
    this.renderer.render(this.scene, this.orbit.camera);
    this.labels.render(this.scene, this.orbit.camera);
  }

  private findPartner() {
    const mine = this.me.cat.dance?.seed;
    let closest: string | null = null;
    let least = Infinity;
    for (const [id, { cat }] of this.others) {
      if (!cat.dance || cat.dance.seed === mine) continue;
      const distance = cat.root.position.distanceTo(this.me.cat.root.position);
      if (distance > (id === this.partner ? PARTNER.far : PARTNER.near) || distance >= least) continue;
      closest = id;
      least = distance;
    }
    if (closest === this.partner) return;
    if (this.partner) this.others.get(this.partner)?.makeRoom(false);
    this.partner = closest;
    const slot = closest && this.others.get(closest)?.makeRoom(true);
    this.onPartner(closest && slot ? { id: closest, slot } : null);
  }

  /** Everyone on the island, for the animals. */
  private whoIsThere(seconds: number) {
    const cats = new Map([['', this.me], ...this.others]);
    for (const id of this.visitors.keys()) if (!cats.has(id)) this.visitors.delete(id);
    for (const [id, { cat }] of cats) {
      const { x, y, z } = cat.root.position;
      const seen = this.visitors.get(id) ?? { x: Infinity, y, z, still: 0, head: cat.headTop() };
      const moved = Math.hypot(seen.x - x, seen.y - y, seen.z - z) > 0.005;
      Object.assign(seen, { x, y, z, still: moved ? 0 : seen.still + seconds, head: cat.headTop() });
      this.visitors.set(id, seen);
    }
    return [...this.visitors.values()];
  }

  private guestOn(id: string) {
    const visitor = this.visitors.get(id);
    return visitor !== undefined && this.creatures.sitsOn(visitor);
  }

  private walk(seconds: number) {
    const direction = this.keyboard.direction();
    const moving = direction.lengthSq() > 0;
    // Up on the keyboard is away from the camera
    const sin = Math.sin(this.orbit.yaw);
    const cos = Math.cos(this.orbit.yaw);
    const x = direction.x * cos + direction.y * sin;
    const z = direction.y * cos - direction.x * sin;

    let jump = this.keyboard.takeJump();
    if (jump && (this.currentEmote === 'sit' || isLying(this.currentEmote))) {
      // Getting up comes first
      this.stopEmote();
      jump = false;
    }
    const before = { x: this.body.x, z: this.body.z };
    step(this.body, { x, z, run: this.keyboard.run, jump }, seconds);

    if (moving) this.yaw += turn(this.yaw, Math.atan2(x, z)) * (1 - Math.exp(-14 * seconds));
    if (moving || !this.body.grounded) this.me.cat.stopLooping();
    if (seconds > 0) this.speed = Math.hypot(this.body.x - before.x, this.body.z - before.z) / seconds;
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
    Object.assign(this.body, { x: pose.x, y: pose.y, z: pose.z, rise: 0, grounded: pose.grounded });
    this.yaw = pose.yaw;
    this.speed = 0;
    this.lastSent = JSON.stringify(this.pose());
  }

  private eyes() {
    const emote = this.me.cat.currentEmote;
    const low = isLying(emote) ? LOW_EYES.lie : emote === 'sit' ? LOW_EYES.sit : EYE_HEIGHT;
    const height = this.playing ? low : MENU_FRAME.middle;
    return new THREE.Vector3(this.body.x, this.body.y + height, this.body.z);
  }

  private addOther(avatar: RemoteAvatar, id: string) {
    this.others.set(id, avatar);
    this.scene.add(avatar.cat.root);
  }

  private clearOthers() {
    for (const other of this.others.values()) other.dispose();
    this.others.clear();
  }

  private resize() {
    const { clientWidth: width, clientHeight: height } = this.container;
    if (!width || !height) return;
    const { camera } = this.orbit;
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2) * RESOLUTIONS[this.settings.resolution]);
    this.renderer.setSize(width, height);
    this.labels.setSize(width, height);
    camera.aspect = width / height;
    if (this.playing) {
      camera.clearViewOffset();
    } else {
      // The cat stands in the middle of what the menu leaves free, as big as fits
      const { left, bottom } = this.menu;
      const free = { width: Math.max(1, width - left), height: Math.max(1, height - bottom) };
      const metres = Math.max(MENU_FRAME.width / free.width, MENU_FRAME.height / free.height) * height;
      this.orbit.distance = metres / (2 * Math.tan(THREE.MathUtils.degToRad(camera.fov / 2)));
      camera.setViewOffset(width, height, -left / 2, bottom / 2, width, height);
    }
    camera.updateProjectionMatrix();
  }
}
