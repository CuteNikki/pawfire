import { DEAD_ZONE } from './settings';

/** The buttons of a controller by where they are, in the order the browser counts them. */
export const BUTTONS = [
  'south',
  'east',
  'west',
  'north',
  'l1',
  'r1',
  'l2',
  'r2',
  'view',
  'menu',
  'l3',
  'r3',
  'up',
  'down',
  'left',
  'right',
] as const;
export type Button = (typeof BUTTONS)[number];

/** Whose names the buttons go by. */
export type Family = 'xbox' | 'playstation' | 'nintendo';

export interface Stick {
  x: number;
  y: number;
}

/** Sticks don't all reach the edge. */
const EDGE = 0.94;
/** How far a trigger has to be pulled to count. */
const PULLED = 0.35;
const STILL: Stick = { x: 0, y: 0 };

/** How far a stick is pushed, from nothing at all up to 1. Up to `rest` it counts as let go of. */
export function readStick(x: number, y: number, rest: number): Stick {
  const length = Math.hypot(x, y);
  if (length <= rest) return STILL;
  const part = Math.min(1, (length - rest) / (EDGE - rest)) / length;
  return { x: x * part, y: y * part };
}

export function familyOf(id: string): Family {
  if (/054c|dualsense|dualshock|playstation|^wireless controller/i.test(id)) return 'playstation';
  if (/057e|nintendo|switch|joy-con/i.test(id)) return 'nintendo';
  return 'xbox';
}

type Listener = (button: Button, down: boolean) => void;

/** The controller that is being used, if there is one. */
class Pad {
  /** The stick that walks and goes through menus, and the one that looks around. */
  walk = STILL;
  look = STILL;
  /** Whether those are the right one and the left one, and not the other way around. */
  swapped = false;
  family: Family = 'xbox';
  /** How far a stick may be from the middle without anyone pushing it. */
  rest = DEAD_ZONE.usual / 100;
  readonly held = new Set<Button>();
  /** What it does right now: play, only look at the cat next to a menu, or neither. */
  mode: 'play' | 'look' | 'menu' = 'play';
  private index: number | null = null;
  private listeners = new Set<Listener>();

  /** Hears about every press, and every button that is let go of. Returns how to stop that. */
  listen(listener: Listener) {
    this.listeners.add(listener);
    return () => void this.listeners.delete(listener);
  }

  /** Reads it, as the browser doesn't tell when something changes. Returns whether it's in use. */
  poll() {
    // A window in the background would take the presses that are meant for another one
    const pads = document.hasFocus() ? navigator.getGamepads().filter((pad) => pad?.mapping === 'standard') : [];
    const used = pads.find(
      (pad) =>
        pad &&
        (pad.buttons.some(({ pressed, value }) => pressed || value > PULLED) ||
          pad.axes.slice(0, 4).some((axis) => Math.abs(axis) > 0.5)),
    );
    const pad = used ?? pads.find((one) => one?.index === this.index) ?? null;
    this.index = pad?.index ?? null;
    if (pad) this.family = familyOf(pad.id);
    const [x = 0, y = 0, rightX = 0, rightY = 0] = pad?.axes ?? [];
    const left = readStick(x, y, this.rest);
    const right = readStick(rightX, rightY, this.rest);
    [this.walk, this.look] = this.swapped ? [right, left] : [left, right];
    BUTTONS.forEach((button, i) => {
      const state = pad?.buttons[i];
      const down = state !== undefined && (state.pressed || state.value > PULLED);
      if (down === this.held.has(button)) return;
      if (down) this.held.add(button);
      else this.held.delete(button);
      for (const listener of this.listeners) listener(button, down);
    });
    return used !== undefined;
  }

  /** Pressing the stick that walks. */
  get walkButton(): Button {
    return this.swapped ? 'r3' : 'l3';
  }

  /** Shakes it for a moment. */
  rumble() {
    const pad = this.index === null ? null : navigator.getGamepads()[this.index];
    // Not every controller can, which is fine
    void pad?.vibrationActuator
      ?.playEffect('dual-rumble', { duration: 260, strongMagnitude: 0.5, weakMagnitude: 0.8 })
      .catch(() => {});
  }
}

export const pad = new Pad();
