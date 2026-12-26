import * as THREE from 'three';

import { codeOf, USUAL_KEYS, type Action, type Keys } from '@/keys';
import { mouse } from '@/mouse';
import { pad, type Stick } from '@/pad';
import { DEFAULT_SETTINGS, TOUCH_SIZES, type Settings } from '@/settings';

import { cameraFloor } from './island';
import { SEA_ENDS } from './sea';

const WAYS = {
  forward: [0, -1],
  back: [0, 1],
  left: [-1, 0],
  right: [1, 0],
} as const satisfies Partial<Record<Action, readonly [x: number, z: number]>>;
type Way = keyof typeof WAYS;
const WAY_NAMES = Object.keys(WAYS) as Way[];
/** These always walk, next to the keys the player has picked for it. */
const ARROWS: Record<string, Way> = { ArrowUp: 'forward', ArrowDown: 'back', ArrowLeft: 'left', ArrowRight: 'right' };

/**
 * Whether a key press belongs to a text field, to something marked with `data-keys`, or to a focused button. Whoever
 * goes through the buttons with Tab keeps it for that.
 */
export function isForInterface(event: KeyboardEvent) {
  const { target } = event;
  if (!(target instanceof HTMLElement)) return false;
  if (target.closest('input, textarea, [contenteditable], [data-keys]')) return true;
  if (event.code === 'Tab') return target.matches('button:focus-visible');
  return ['Space', 'Enter'].includes(event.code) && !!target.closest('button, a');
}

/** Which keys are held. */
export class Keyboard {
  /** Which key is for what. */
  keys: Keys = USUAL_KEYS;
  /** Hears about every press of the key to run, and once more if it was only to type something. */
  onRun = () => {};
  private held = new Set<string>();
  private jumped = false;

  constructor(signal: AbortSignal) {
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        const code = codeOf(event);
        this.held.add(code);
        const jumps = code === this.keys.jump;
        if (jumps && !event.repeat) this.jumped = true;
        if (code === this.keys.run && !event.repeat) this.onRun();
        if (jumps || this.wayOf(code)) event.preventDefault();
      },
      { signal },
    );
    window.addEventListener('keyup', (event) => this.held.delete(codeOf(event)), { signal });
    // A key let go of in another window, or in a text field, never sends its keyup here
    window.addEventListener('blur', () => this.held.clear(), { signal });
    window.addEventListener(
      'focusin',
      () => {
        // On some keyboards, the slash that starts a command needs Shift
        if (this.isHeld('run')) this.onRun();
        this.held.clear();
      },
      { signal },
    );
  }

  private wayOf(code: string) {
    return ARROWS[code] ?? WAY_NAMES.find((way) => this.keys[way] === code);
  }

  private isHeld(action: Action) {
    return this.held.has(this.keys[action]);
  }

  get run() {
    return this.isHeld('run');
  }

  /** Up at 1 and down at -1, for those who fly. */
  get lift() {
    return Number(this.isHeld('jump')) - Number(this.isHeld('sink'));
  }

  /** Whether jump was pressed since the last time this was asked, however short the tap. */
  takeJump() {
    const { jumped } = this;
    this.jumped = false;
    return jumped;
  }

  /** How many of the keys for a direction are held. */
  get directions() {
    return [...this.held].filter((code) => this.wayOf(code)).length;
  }

  /** The direction held, seen from the camera, at most 1 long. */
  direction() {
    const direction = new THREE.Vector2();
    for (const code of this.held) {
      const way = this.wayOf(code);
      if (!way) continue;
      const [x, z] = WAYS[way];
      direction.x += x;
      direction.y += z;
    }
    return direction.clampLength(0, 1);
  }
}

/**
 * How far a thumb goes from the middle of the stick on the screen to its edge, in pixels, and to run: further than that,
 * or almost there for those who always do.
 */
const THUMB = { reach: 52, run: 78, always: 48, still: 0.14 };
/** The part of the screen, from the side and from the top, where a finger takes hold of the stick if it comes to it. */
const STICK_AREA = { width: 0.45, top: 0.35 };
/** How far from its middle a finger takes hold of one that stays where it is, next to how large it is. */
const GRASP = 0.7;

/** What the player can choose about the stick. */
type StickSettings = Pick<Settings, 'walkSide' | 'stickPlace' | 'touchSize' | 'touchVisibility' | 'alwaysRun'>;

/** A stick on the screen, for phones. */
export class TouchStick {
  readonly element = document.createElement('div');
  /** How far it's pushed, at most 1. */
  pushed: Stick = { x: 0, y: 0 };
  run = false;
  private settings: StickSettings = DEFAULT_SETTINGS;
  private knob = document.createElement('div');
  private finger: number | null = null;
  private middle = { x: 0, y: 0 };
  private on = false;

  /** Has to be there before the camera, which gets the fingers this one leaves. */
  constructor(area: HTMLElement, signal: AbortSignal) {
    this.element.className = 'game-stick';
    this.knob.className = 'game-stick-knob';
    this.element.append(this.knob);
    area.addEventListener(
      'pointerdown',
      (event) => {
        const { width, height, left, top } = area.getBoundingClientRect();
        const [x, y] = [event.clientX - left, event.clientY - top];
        if (!this.on || event.pointerType !== 'touch' || this.finger !== null) return;
        const { walkSide, stickPlace } = this.settings;
        const stays = stickPlace === 'corner';
        const own = this.element.getBoundingClientRect();
        const middle = stays ? { x: own.x + own.width / 2 - left, y: own.y + own.height / 2 - top } : { x, y };
        const fromSide = walkSide === 'left' ? x : width - x;
        const within = stays
          ? Math.hypot(x - middle.x, y - middle.y) < own.width * GRASP
          : fromSide < width * STICK_AREA.width && y > height * STICK_AREA.top;
        if (!within) return;
        event.stopImmediatePropagation();
        area.setPointerCapture(event.pointerId);
        this.finger = event.pointerId;
        this.middle = middle;
        if (!stays) this.element.style.translate = `calc(${x}px - 50%) calc(${y}px - 50%)`;
        this.element.dataset.held = '';
        this.push(x - middle.x, y - middle.y);
      },
      { signal },
    );
    area.addEventListener(
      'pointermove',
      (event) => {
        if (event.pointerId !== this.finger) return;
        event.stopImmediatePropagation();
        const { left, top } = area.getBoundingClientRect();
        this.push(event.clientX - left - this.middle.x, event.clientY - top - this.middle.y);
      },
      { signal },
    );
    for (const type of ['pointerup', 'pointercancel', 'lostpointercapture'] as const) {
      area.addEventListener(type, (event) => event.pointerId === this.finger && this.letGo(), { signal });
    }
  }

  /** Whether there's any walking to do. */
  setOn(on: boolean) {
    this.on = on;
    this.element.toggleAttribute('data-on', on);
    if (!on) this.letGo();
  }

  setSettings(settings: StickSettings) {
    const isSame = (['walkSide', 'stickPlace', 'touchSize'] as const).every(
      (key) => settings[key] === this.settings[key],
    );
    if (!isSame) this.letGo();
    this.settings = settings;
    this.element.dataset.side = settings.walkSide;
    this.element.style.setProperty('--size', String(TOUCH_SIZES[settings.touchSize]));
    this.element.style.setProperty('--visibility', `${settings.touchVisibility}%`);
  }

  private push(x: number, y: number) {
    const { touchSize, alwaysRun } = this.settings;
    const size = TOUCH_SIZES[touchSize];
    const [reach, run] = [THUMB.reach * size, (alwaysRun ? THUMB.always : THUMB.run) * size];
    const far = Math.hypot(x, y);
    const part = Math.min(1, reach / (far || 1));
    this.knob.style.translate = `${x * part}px ${y * part}px`;
    this.run = far > run;
    this.element.toggleAttribute('data-run', this.run);
    const length = Math.min(1, far / reach);
    this.pushed = length < THUMB.still ? { x: 0, y: 0 } : { x: (x / far) * length, y: (y / far) * length };
  }

  private letGo() {
    this.finger = null;
    this.element.style.translate = '';
    delete this.element.dataset.held;
    this.push(0, 0);
  }
}

/** How a player walks, with whatever they have. */
export class Controls {
  private keyboard: Keyboard;
  private jumped = false;
  /** Pressing the stick starts a run that lasts until it's let go of. */
  private sprints = false;
  /** Whether a press starts to run and another one ends it, and whether it's on. */
  private toggles = false;
  private toggled = false;
  private stopListening: () => void;

  constructor(
    private touch: TouchStick,
    signal: AbortSignal,
  ) {
    this.keyboard = new Keyboard(signal);
    this.keyboard.onRun = () => this.toggle();
    this.stopListening = pad.listen((button, down) => {
      if (!down || pad.mode !== 'play') return;
      if (button === pad.walkButton) this.sprints = true;
      if (button === 'r2') this.toggle();
    });
    signal.addEventListener('abort', () => this.stopListening());
  }

  setKeys(keys: Keys) {
    this.keyboard.keys = keys;
  }

  setRun(run: 'hold' | 'toggle') {
    this.toggles = run === 'toggle';
    if (!this.toggles) this.toggled = false;
  }

  private toggle() {
    this.toggled = this.toggles && !this.toggled;
  }

  /** The stick that is being pushed, if it's not the keys. */
  private get stick(): Stick | null {
    if (this.keyboard.directions) return null;
    const { walk } = pad;
    if (pad.mode === 'play' && (walk.x || walk.y)) return walk;
    const { pushed } = this.touch;
    return pushed.x || pushed.y ? pushed : null;
  }

  get run() {
    if (!this.stick) this.sprints = false;
    return this.touch.run || this.sprints || (this.toggles ? this.toggled : this.holdsRun);
  }

  private get holdsRun() {
    return this.keyboard.run || (pad.mode === 'play' && pad.held.has('r2'));
  }

  /** Whether they hold what makes them run, and so mean to go at once instead of only turning. */
  get hurries() {
    return !this.toggles && this.holdsRun;
  }

  /** The same with a controller. */
  get lift() {
    const { held, mode } = pad;
    const lift = mode === 'play' ? Number(held.has('south')) - Number(held.has('east')) : 0;
    return this.keyboard.lift || lift;
  }

  jump() {
    this.jumped = true;
  }

  /** Whether jump was pressed since the last time this was asked, however short the tap. */
  takeJump() {
    const jumped = this.keyboard.takeJump() || this.jumped;
    this.jumped = false;
    return jumped;
  }

  /** How many of the keys for a direction are held. */
  get directions() {
    return this.keyboard.directions;
  }

  /** How far a stick is pushed, or null if it isn't one that says where to go. */
  lean() {
    const { stick } = this;
    return stick && Math.hypot(stick.x, stick.y);
  }

  /** The direction to walk in, seen from the camera, at most 1 long: a stick pushed less walks slower. */
  direction() {
    const { stick } = this;
    return stick ? new THREE.Vector2(stick.x, stick.y) : this.keyboard.direction();
  }
}

/** How far up and down the camera looks, in radians. Below `low` it stays where it is and only looks up. */
const PITCH = { min: -1.2, low: -0.1, max: 1.25 };
/** How close the camera gets to the player's cat, and how far away, in metres. */
export const DISTANCE = { min: 2, max: 12 };

/** How far a drag goes, in radians for every pixel. */
const DRAG = { turn: 0.005, tilt: 0.004 };
/** The same for a mouse that is held in place, which does nothing else. */
const LOOK = { turn: 0.003, tilt: 0.0025 };
/** The cat turns this much further than the camera would, as there's nothing else to look at. */
const SPIN = 2.4;

/**
 * How quickly the camera goes up and down with the player. A steady one does the least of it in the air, and more the
 * further off they get, from and to so many metres, as that's no jump anymore.
 */
const RISES = { least: 0.6, most: 10, from: 1.5, to: 3 };

/** A camera on a string around the player: move the mouse or drag to turn, scroll to zoom. */
export class OrbitCamera {
  readonly camera = new THREE.PerspectiveCamera(50, 1, 0.1, SEA_ENDS);
  yaw = 0;
  pitch = 0.3;
  distance = 5.2;
  /** How close and how far away scrolling takes it. */
  range = DISTANCE;
  /** How much further than usual the camera turns when the player looks around. */
  sensitivity = 1;
  /** How much further than usual it zooms. */
  zoomSpeed = 1;
  /** Whether looking up and down is the other way around. */
  reversed = false;
  /** Whether it stays right with the player, who may be faster than anyone on foot. */
  keepsUp = false;
  /** Whether it turns without a glide, and stays down when the player jumps. */
  steady = false;
  /** Whether it can turn away from the player, up to the sky. */
  looksUp = true;
  /** Whether something else has the mouse and the fingers. */
  isOff = false;
  /** Gets the sideways part of a drag instead, in radians, to turn something else than the camera. */
  spin: ((angle: number) => void) | null = null;
  /** Where the mouse, or every finger, was last. */
  private fingers = new Map<number, { x: number; y: number }>();
  private focus = new THREE.Vector3();
  private shown = { yaw: 0, pitch: 0.3, distance: 5.2 };

  constructor(element: HTMLElement, signal: AbortSignal) {
    element.addEventListener('contextmenu', (event) => event.preventDefault(), { signal });
    element.addEventListener(
      'pointerdown',
      (event) => {
        if (mouse.held || this.isOff) return;
        element.setPointerCapture(event.pointerId);
        this.fingers.set(event.pointerId, { x: event.clientX, y: event.clientY });
      },
      { signal },
    );
    element.addEventListener(
      'pointermove',
      (event) => {
        if (mouse.held && event.pointerType === 'mouse') {
          if (mouse.pointing) return;
          this.turn(event.movementX * LOOK.turn * this.sensitivity);
          this.tilt(event.movementY * LOOK.tilt * this.sensitivity);
          return;
        }
        const finger = this.fingers.get(event.pointerId);
        if (!finger || this.isOff) return;
        // Let go where nobody noticed
        if (!event.buttons) return void this.fingers.delete(event.pointerId);
        const apart = this.apart();
        const [x, y] = [event.clientX - finger.x, event.clientY - finger.y];
        Object.assign(finger, { x: event.clientX, y: event.clientY });
        // Two fingers each count for half, and zoom by how much further apart they get
        const { size } = this.fingers;
        if (apart) this.zoom(apart / Math.max(1, this.apart()));
        this.turn((x / size) * DRAG.turn * (this.spin ? SPIN : this.sensitivity));
        this.tilt((y / size) * DRAG.tilt * (this.spin ? 1 : this.sensitivity));
      },
      { signal },
    );
    for (const type of ['pointerup', 'pointercancel', 'lostpointercapture'] as const) {
      element.addEventListener(type, ({ pointerId }) => this.fingers.delete(pointerId), { signal });
    }
    element.addEventListener(
      'wheel',
      (event) => {
        event.preventDefault();
        if (this.isOff) return;
        this.zoom(Math.exp(THREE.MathUtils.clamp(event.deltaY, -120, 120) * 0.0012));
      },
      { signal, passive: false },
    );
  }

  /** Around the cat, or the cat itself if it's the one that spins, in radians. */
  turn(angle: number) {
    if (this.spin) this.spin(angle);
    else this.yaw -= angle;
  }

  /** Up and down, in radians. */
  tilt(angle: number) {
    // Not next to a menu, where it's the cat that is dragged around
    const way = this.reversed && !this.spin ? -1 : 1;
    this.pitch = THREE.MathUtils.clamp(this.pitch + angle * way, this.looksUp ? PITCH.min : PITCH.low, PITCH.max);
  }

  /** Closer below 1, further away above it. */
  zoom(factor: number) {
    // Next to a menu it's as usual, like the turning
    const zoomed = factor ** (this.spin ? 1 : this.zoomSpeed);
    this.distance = THREE.MathUtils.clamp(this.distance * zoomed, this.range.min, this.range.max);
  }

  /** How far apart two fingers are, in pixels. */
  private apart() {
    const [a, b] = this.fingers.values();
    return a && b && this.fingers.size === 2 ? Math.hypot(a.x - b.x, a.y - b.y) : 0;
  }

  /** Goes straight to where it is headed, without the glide. */
  snap(target: THREE.Vector3) {
    this.focus.copy(target);
    this.shown = { yaw: this.yaw, pitch: this.pitch, distance: this.distance };
  }

  /** Goes along to where the player was put, seeing them from the same side as before, on its way to where it is headed. */
  carry(shift: THREE.Vector3, turned: number) {
    this.focus.add(shift);
    const yaw = this.shown.yaw + turned;
    // The short way around
    const left = this.yaw - yaw;
    this.shown.yaw = this.yaw - Math.atan2(Math.sin(left), Math.cos(left));
  }

  update(target: THREE.Vector3, seconds: number, inAir = false) {
    const glide = this.steady ? 1 : 1 - Math.exp(-12 * seconds);
    const { y } = this.focus;
    // Over to wherever someone washes ashore at an even pace, rather than in a flash
    const far = this.keepsUp ? 0 : Math.max(0, this.focus.distanceTo(target) - 1);
    this.focus.lerp(target, 1 - Math.exp((-18 / (1 + far * 1.5)) * seconds));
    // Gently up and down, for whoever lies down or gets up
    const { least, most, from, to } = RISES;
    const off = THREE.MathUtils.smoothstep(Math.abs(target.y - y), from, to);
    const rises = this.steady && inAir ? THREE.MathUtils.lerp(least, most, off) : most;
    if (!this.keepsUp) this.focus.y = THREE.MathUtils.lerp(y, target.y, 1 - Math.exp(-rises * seconds));
    this.shown.yaw += (this.yaw - this.shown.yaw) * glide;
    this.shown.pitch += (this.pitch - this.shown.pitch) * glide;
    this.shown.distance += (this.distance - this.shown.distance) * (this.steady ? 1 : 1 - Math.exp(-6 * seconds));

    const { yaw, distance } = this.shown;
    const pitch = Math.max(this.shown.pitch, PITCH.low);
    const { position } = this.camera;
    position.set(Math.sin(yaw) * Math.cos(pitch), Math.sin(pitch), Math.cos(yaw) * Math.cos(pitch));
    position.multiplyScalar(distance).add(this.focus);
    position.y = Math.max(position.y, cameraFloor(position.x, position.z, this.focus.y));
    this.camera.lookAt(this.focus);
    this.camera.rotateX(pitch - this.shown.pitch);
  }
}
