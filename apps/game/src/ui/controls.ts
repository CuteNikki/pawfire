import type { Device } from '@/device';
import { nameOfKey, type Action } from '@/keys';
import type { Button } from '@/pad';
import { useStore } from '@/store';

/** A key by its name, or a button of the controller, and what it does. */
export type Control = readonly [key: string | { button: Button }, action: string];

/** What a new player has to know about a controller, and the rest. */
const PAD = {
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
} as const satisfies Record<string, readonly Control[]>;

/** What the player's keyboard has on it for each of these, together if they are single letters. */
export function useKeyNames(...actions: Action[]) {
  return useStore(({ settings, layout }) => {
    const names = actions.map((action) => nameOfKey(settings.keys[action], layout));
    return names.join(names.every(({ length }) => length === 1) ? '' : ' ');
  });
}

export const useWalkKeys = () => useKeyNames('forward', 'left', 'back', 'right');

/** What there is to know about the mouse and the keys that can't be changed. */
export function useFixedKeys(): readonly Control[] {
  const walk = useWalkKeys();
  return [
    ['Mouse', 'Look around'],
    ['Scroll', 'Zoom'],
    [`Tap ${walk}`, 'Turn'],
    ['1 to 6', 'Emotes, right away'],
    ['Esc', 'Menu'],
  ];
}

export const usePadControls = (): readonly Control[] => [...PAD.first, ...PAD.more];

export function useTouchControls(): Record<'first' | 'more', readonly Control[]> {
  const walkSide = useStore((state) => state.settings.walkSide);
  const [walks, looks] = walkSide === 'left' ? ['Left thumb', 'Right thumb'] : ['Right thumb', 'Left thumb'];
  return {
    first: [
      [walks, 'Walk'],
      ['Push further', 'Run'],
      [looks, 'Look around'],
      ['Two fingers', 'Zoom'],
    ],
    more: [
      ['Push a little', 'Turn'],
      ['Tap a name', 'Interact'],
    ],
  };
}

/** What a new player has to know, on the device they use. */
export function useFirstControls(): readonly Control[] {
  const device = useStore((state) => state.device);
  const walk = useWalkKeys();
  const run = useKeyNames('run');
  const jump = useKeyNames('jump');
  const emotes = useKeyNames('emotes');
  const interact = useKeyNames('interact');
  const chat = useKeyNames('chat');
  const touch = useTouchControls().first;
  const controls: Record<Device, readonly Control[]> = {
    keys: [
      [walk, 'Walk'],
      [`Tap ${walk}`, 'Turn'],
      [run, 'Run'],
      [jump, 'Jump'],
      ['Mouse', 'Look around'],
      [emotes, 'Emotes'],
      [interact, 'Interact'],
      [chat, 'Chat'],
      ['Esc', 'Menu'],
    ],
    pad: PAD.first,
    touch,
  };
  return controls[device];
}
