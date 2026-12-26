import type { Device } from '@/device';
import type { Button } from '@/pad';
import { useStore } from '@/store';

/** A key by its name, or a button of the controller, and what it does. */
type Control = readonly [key: string | { button: Button }, action: string];

interface Controls {
  /** What a new player has to know. */
  first: readonly Control[];
  /** The rest, which the game shows when there's a use for it, or which nobody needs. */
  more: readonly Control[];
}

const CONTROLS: Record<Device, Controls> = {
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
      ['Esc', 'Menu'],
    ],
    more: [
      ['Scroll', 'Zoom'],
      ['1 to 6', 'Emotes, right away'],
      ['F', "Do what's offered"],
      ['R', 'Accept a hug'],
      ['T', 'Lantern or torch'],
      ['X', 'Make or throw a snowball'],
      ['V', 'Talk, while held'],
      ['B', 'Talk to your party'],
      ['Tab', 'See who is here'],
      ['M', 'Map'],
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
      [{ button: 'l2' }, 'Talk, while held'],
      ['Left', 'Talk to your party'],
      ['Right', 'Make or throw a snowball'],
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

/** For those who walk with the right thumb. */
const SWAPPED: Controls = {
  ...CONTROLS.touch,
  first: [
    ['Right thumb', 'Walk'],
    ['Push further', 'Run'],
    ['Left thumb', 'Look around'],
    ['Two fingers', 'Zoom'],
  ],
};

/** What does what on the device the player uses. */
export const useControls = () =>
  useStore(({ device, settings }) =>
    device === 'touch' && settings.walkSide === 'right' ? SWAPPED : CONTROLS[device],
  );
