import type { Device } from '@/device';
import type { Button } from '@/pad';

/** A key by its name, or a button of the controller, and what it does. */
type Control = readonly [key: string | { button: Button }, action: string];

interface Controls {
  /** What a new player has to know. */
  first: readonly Control[];
  /** The rest, which the game shows when there's a use for it, or which nobody needs. */
  more: readonly Control[];
}

export const CONTROLS: Record<Device, Controls> = {
  keys: {
    first: [
      ['WASD', 'Walk'],
      ['Tap WASD', 'Turn'],
      ['Shift', 'Run'],
      ['Space', 'Jump'],
      ['Mouse', 'Look around'],
      ['Q', 'Emotes'],
      ['E', 'Interact'],
      ['Enter', 'Chat'],
    ],
    more: [
      ['Scroll', 'Zoom'],
      ['1 to 6', 'Emotes, right away'],
      ['F', "Do what's offered"],
      ['R', 'Accept a hug'],
      ['T', 'Lantern or torch'],
      ['Tab', 'See who is here'],
      ['Esc', 'Menu, and the cursor back'],
    ],
  },
  pad: {
    first: [
      ['Left stick', 'Walk'],
      ['Right stick', 'Look around'],
      [{ button: 'r2' }, 'Run'],
      [{ button: 'south' }, 'Jump'],
      [{ button: 'l1' }, 'Emotes'],
      [{ button: 'north' }, 'Interact'],
      [{ button: 'west' }, "Do what's offered"],
      [{ button: 'menu' }, 'Menu'],
    ],
    more: [
      ['Left stick, a little', 'Turn'],
      ['Left stick, pressed', 'Keep running'],
      ['Up and down', 'Zoom'],
      [{ button: 'east' }, 'Accept a hug, go back'],
      [{ button: 'r1' }, 'Lantern or torch'],
      [{ button: 'view' }, 'See who is here'],
    ],
  },
  touch: {
    first: [
      ['Left thumb', 'Walk'],
      ['Push further', 'Run'],
      ['Right thumb', 'Look around'],
      ['Two fingers', 'Zoom'],
    ],
    more: [
      ['Push a little', 'Turn'],
      ['Tap a name', 'Interact'],
    ],
  },
};
