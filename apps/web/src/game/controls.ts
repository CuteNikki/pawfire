import * as THREE from 'three';

import { cameraFloor } from './island';

const MOVE_KEYS: Record<string, [x: number, z: number]> = {
  KeyW: [0, -1],
  ArrowUp: [0, -1],
  KeyS: [0, 1],
  ArrowDown: [0, 1],
  KeyA: [-1, 0],
  ArrowLeft: [-1, 0],
  KeyD: [1, 0],
  ArrowRight: [1, 0],
};

/** Whether a key press belongs to a text field, to something marked with `data-keys`, or to a focused button. */
export function isForInterface(event: KeyboardEvent) {
  const { target } = event;
  if (!(target instanceof HTMLElement)) return false;
  if (target.closest('input, textarea, [contenteditable], [data-keys]')) return true;
  return ['Space', 'Enter'].includes(event.code) && !!target.closest('button, a');
}

/** Which keys are held. Keys go by their place on the keyboard, so WASD works on any layout. */
export class Keyboard {
  private held = new Set<string>();
  private jumped = false;

  constructor(signal: AbortSignal) {
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        this.held.add(event.code);
        if (event.code === 'Space' && !event.repeat) this.jumped = true;
        if (event.code === 'Space' || event.code.startsWith('Arrow')) event.preventDefault();
      },
      { signal },
    );
    window.addEventListener('keyup', (event) => this.held.delete(event.code), { signal });
    // A key let go of in another window, or in a text field, never sends its keyup here
    window.addEventListener('blur', () => this.held.clear(), { signal });
    window.addEventListener('focusin', () => this.held.clear(), { signal });
  }

  get run() {
    return this.held.has('ShiftLeft') || this.held.has('ShiftRight');
  }

  /** Whether jump was pressed since the last time this was asked, however short the tap. */
  takeJump() {
    const { jumped } = this;
    this.jumped = false;
    return jumped;
  }

  /** How many of the keys for a direction are held. */
  get directions() {
    return [...this.held].filter((code) => code in MOVE_KEYS).length;
  }

  /** The direction held, seen from the camera, at most 1 long. */
  direction() {
    const direction = new THREE.Vector2();
    for (const code of this.held) {
      const [x, z] = MOVE_KEYS[code] ?? [0, 0];
      direction.x += x;
      direction.y += z;
    }
    return direction.clampLength(0, 1);
  }
}

const PITCH = { min: -0.1, max: 1.25 };
/** How close the camera gets to the player's cat, and how far away, in metres. */
export const DISTANCE = { min: 2, max: 12 };

/** A camera on a string around the player: drag to turn, scroll to zoom. */
export class OrbitCamera {
  readonly camera = new THREE.PerspectiveCamera(50, 1, 0.1, 900);
  yaw = 0;
  pitch = 0.3;
  distance = 5.2;
  /** How close and how far away scrolling takes it. */
  range = DISTANCE;
  /** Dragging does nothing while this is off. */
  enabled = false;
  private focus = new THREE.Vector3();
  private shown = { yaw: 0, pitch: 0.3, distance: 5.2 };

  constructor(element: HTMLElement, signal: AbortSignal) {
    element.addEventListener('contextmenu', (event) => event.preventDefault(), { signal });
    element.addEventListener(
      'pointerdown',
      (event) => {
        if (this.enabled) element.setPointerCapture(event.pointerId);
      },
      { signal },
    );
    element.addEventListener(
      'pointermove',
      (event) => {
        if (!this.enabled || !element.hasPointerCapture(event.pointerId)) return;
        this.yaw -= event.movementX * 0.005;
        this.tilt(event.movementY);
      },
      { signal },
    );
    element.addEventListener(
      'wheel',
      (event) => {
        event.preventDefault();
        const factor = Math.exp(THREE.MathUtils.clamp(event.deltaY, -120, 120) * 0.0012);
        this.distance = THREE.MathUtils.clamp(this.distance * factor, this.range.min, this.range.max);
      },
      { signal, passive: false },
    );
  }

  /** Up and down, by as many pixels as the mouse moved. */
  tilt(pixels: number) {
    this.pitch = THREE.MathUtils.clamp(this.pitch + pixels * 0.004, PITCH.min, PITCH.max);
  }

  /** Goes straight to where it is headed, without the glide. */
  snap(target: THREE.Vector3) {
    this.focus.copy(target);
    this.shown = { yaw: this.yaw, pitch: this.pitch, distance: this.distance };
  }

  update(target: THREE.Vector3, seconds: number) {
    const glide = 1 - Math.exp(-12 * seconds);
    const { y } = this.focus;
    // Over to wherever someone washes ashore at an even pace, rather than in a flash
    const far = Math.max(0, this.focus.distanceTo(target) - 1);
    this.focus.lerp(target, 1 - Math.exp((-18 / (1 + far * 1.5)) * seconds));
    // Gently up and down, for whoever lies down or gets up
    this.focus.y = THREE.MathUtils.lerp(y, target.y, 1 - Math.exp(-10 * seconds));
    this.shown.yaw += (this.yaw - this.shown.yaw) * glide;
    this.shown.pitch += (this.pitch - this.shown.pitch) * glide;
    this.shown.distance += (this.distance - this.shown.distance) * (1 - Math.exp(-6 * seconds));

    const { yaw, pitch, distance } = this.shown;
    const { position } = this.camera;
    position.set(Math.sin(yaw) * Math.cos(pitch), Math.sin(pitch), Math.cos(yaw) * Math.cos(pitch));
    position.multiplyScalar(distance).add(this.focus);
    position.y = Math.max(position.y, cameraFloor(position.x, position.z));
    this.camera.lookAt(this.focus);
  }
}
