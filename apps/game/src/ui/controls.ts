import { nameOfKey, type Action } from '@/keys';
import type { Button } from '@/pad';
import { useStore } from '@/store';

/** A key by its name, or a button of the controller, and what it does. */
export type Control = readonly [key: string | { button: Button }, action: string];

/** What there is to a controller, the most important first. */
export function usePadControls(): readonly Control[] {
  const isSwapped = useStore((state) => state.settings.swapSticks);
  const [walks, looks] = isSwapped ? ['Right stick', 'Left stick'] : ['Left stick', 'Right stick'];
  return [
    [walks, 'Walk'],
    [looks, 'Look around'],
    [{ button: 'r2' }, 'Run'],
    [{ button: 'south' }, 'Jump'],
    [{ button: 'l1' }, 'Emotes'],
    [{ button: 'north' }, 'Interact'],
    [{ button: 'west' }, 'Use what is in front of you'],
    [{ button: 'menu' }, 'Menu'],
    [`${walks}, a little`, 'Turn on the spot'],
    [`${walks}, pressed`, 'Keep running'],
    ['Up and down', 'Zoom'],
    [{ button: 'east' }, 'Accept a hug, go back'],
    [{ button: 'r1' }, 'Lantern or torch'],
    [{ button: 'l2' }, 'Talk, while held'],
    ['Left', 'Talk to your party'],
    ['Right', 'Make or throw a snowball'],
    [{ button: 'view' }, 'See who is here'],
  ];
}

/** What the player's keyboard has on it for each of these, together if they are single letters. */
function useKeyNames(...actions: Action[]) {
  return useStore(({ settings, layout }) => {
    const names = actions.map((action) => nameOfKey(settings.keys[action], layout));
    return names.join(names.every(({ length }) => length === 1) ? '' : ' ');
  });
}

const useWalkKeys = () => useKeyNames('forward', 'left', 'back', 'right');

/** What there is to know about the mouse and the keys that can't be changed. */
export function useFixedKeys(): readonly Control[] {
  const walk = useWalkKeys();
  return [
    ['Mouse', 'Look around'],
    ['Scroll', 'Zoom'],
    [`Tap ${walk}`, 'Turn on the spot'],
    ['1 to 6', 'Quick emotes'],
    ['1 to 9', 'Pick from an open wheel'],
    ['Right click', 'Close a wheel'],
    ['/', 'Write a command'],
    ['Tab', 'Fill in a name or command in the chat'],
    ['Backspace', 'Write to everyone again'],
    ['Arrows, + and -', 'Move and zoom the map'],
    ['Esc', 'Menu, or go back'],
  ];
}

/** What fingers do on a touch screen. */
export function useTouchControls(): readonly Control[] {
  const { walkSide, alwaysRun } = useStore((state) => state.settings);
  const [walks, looks] = walkSide === 'left' ? ['Left thumb', 'Right thumb'] : ['Right thumb', 'Left thumb'];
  return [
    [walks, 'Walk'],
    [alwaysRun ? 'Push all the way' : 'Push further', 'Run'],
    [looks, 'Look around'],
    ['Two fingers', 'Zoom'],
    ['Push a little', 'Turn on the spot'],
    ['Tap a name', 'Interact'],
  ];
}
