import type { Device } from '@/device';
import { nameOfKey, type Action } from '@/keys';
import type { Button } from '@/pad';
import { useStore } from '@/store';

/** A key by its name, or a button of the controller, and what it does. */
export type Control = readonly [key: string | { button: Button }, action: string];

/** What a new player has to know about a controller, and the rest. */
function usePadParts(): Record<'first' | 'more', readonly Control[]> {
  const isSwapped = useStore((state) => state.settings.swapSticks);
  const [walks, looks] = isSwapped ? ['Right stick', 'Left stick'] : ['Left stick', 'Right stick'];
  return {
    first: [
      [walks, 'Walk'],
      [looks, 'Look around'],
      [{ button: 'r2' }, 'Run'],
      [{ button: 'south' }, 'Jump'],
      [{ button: 'l1' }, 'Emotes'],
      [{ button: 'north' }, 'Interact'],
      [{ button: 'west' }, "Do what's offered"],
      [{ button: 'menu' }, 'Menu'],
    ],
    more: [
      [`${walks}, a little`, 'Turn'],
      [`${walks}, pressed`, 'Keep running'],
      ['Up and down', 'Zoom'],
      [{ button: 'east' }, 'Accept a hug, go back'],
      [{ button: 'r1' }, 'Lantern or torch'],
      [{ button: 'l2' }, 'Talk, while held'],
      ['Left', 'Talk to your party'],
      ['Right', 'Make or throw a snowball'],
      [{ button: 'view' }, 'See who is here'],
    ],
  };
}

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

export function usePadControls(): readonly Control[] {
  const { first, more } = usePadParts();
  return [...first, ...more];
}

export function useTouchControls(): Record<'first' | 'more', readonly Control[]> {
  const { walkSide, alwaysRun } = useStore((state) => state.settings);
  const [walks, looks] = walkSide === 'left' ? ['Left thumb', 'Right thumb'] : ['Right thumb', 'Left thumb'];
  return {
    first: [
      [walks, 'Walk'],
      [alwaysRun ? 'Push all the way' : 'Push further', 'Run'],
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
  const pad = usePadParts().first;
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
    pad,
    touch,
  };
  return controls[device];
}
