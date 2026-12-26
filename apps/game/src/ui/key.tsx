import { Circle, Square, Triangle, X } from 'lucide-react';

import type { Action } from '@/keys';
import { pad, type Button, type Family } from '@/pad';
import { useStore } from '@/store';

import { useKeyName } from './use-key';

const NAMES: Record<Family, Partial<Record<Button, string>>> = {
  xbox: { south: 'A', east: 'B', west: 'X', north: 'Y', l1: 'LB', r1: 'RB', l2: 'LT', r2: 'RT', view: 'View' },
  playstation: { l1: 'L1', r1: 'R1', l2: 'L2', r2: 'R2', view: 'Create' },
  nintendo: { south: 'B', east: 'A', west: 'Y', north: 'X', l1: 'L', r1: 'R', l2: 'ZL', r2: 'ZR', view: '-' },
};
const MENU: Record<Family, string> = { xbox: 'Menu', playstation: 'Options', nintendo: '+' };
/** PlayStation has shapes instead of letters. */
const SHAPES = { south: X, east: Circle, west: Square, north: Triangle };

const SHAPE_NAMES = { south: 'Cross', east: 'Circle', west: 'Square', north: 'Triangle' };

const isShape = (button: Button): button is keyof typeof SHAPES => button in SHAPES;

function ButtonName({ button }: { button: Button }) {
  const { family } = pad;
  if (family === 'playstation' && isShape(button)) {
    const Shape = SHAPES[button];
    return (
      <>
        <Shape className='size-3.5' strokeWidth={3} aria-hidden />
        <span className='sr-only'>{SHAPE_NAMES[button]}</span>
      </>
    );
  }
  return button === 'menu' ? MENU[family] : (NAMES[family][button] ?? button);
}

/** For what begins with a key: it fills that end, as far from every side, and as round. One for pills, one for small buttons. */
export const KEY_IN = {
  pill: 'rounded-full has-[kbd]:pl-1.5 has-[>svg]:has-[kbd]:pl-1.5 [&_kbd]:min-w-6 [&_kbd]:justify-center [&_kbd]:rounded-full',
  button: 'has-[kbd]:pl-1 [&_kbd]:min-w-6 [&_kbd]:justify-center [&_kbd]:rounded-sm',
};

/** A key on the keyboard, a button of the controller, or what to do with a finger. */
export function Key({ children, button }: { children?: string; button?: Button }) {
  return (
    <kbd className='inline-flex h-6 items-center rounded-md border border-input bg-muted px-2 font-sans font-bold text-foreground'>
      {button ? <ButtonName button={button} /> : children}
    </kbd>
  );
}

/** The key for a button that can be clicked as well, unless there are none, or the player knows them all. */
function useShownKey(action: Action) {
  const name = useKeyName(action);
  const isShown = useStore(({ device, settings }) => device === 'keys' && settings.showKeys);
  return isShown ? name : null;
}

/** It next to what the button says. */
export function MenuKey({ action }: { action: Action }) {
  const name = useShownKey(action);
  return name && <Key>{name}</Key>;
}

/** Something small in the corner of a round button. */
export const CORNER =
  'pointer-events-none absolute -right-1 -bottom-1.5 rounded-sm border border-input bg-muted px-1 font-sans text-xs leading-tight font-bold text-muted-foreground tabular-nums';

/** It in the corner of a round button. */
export function CornerKey({ action }: { action: Action }) {
  const name = useShownKey(action);
  if (!name) return null;
  return (
    <kbd aria-hidden className={CORNER}>
      {name}
    </kbd>
  );
}

/** What to press for something that can be tapped as well, with whatever the player uses. */
export function ActionKey({ action, button }: { action: Action; button: Button }) {
  const name = useKeyName(action);
  const device = useStore((state) => state.device);
  if (device === 'touch') return null;
  return device === 'pad' ? <Key button={button} /> : <Key>{name}</Key>;
}
