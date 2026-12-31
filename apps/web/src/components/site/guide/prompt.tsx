import { cn } from 'cn';
import { ArrowBigUp, ArrowRightToLine, CornerDownLeft, Space, type LucideIcon } from 'lucide-react';
import type { ReactNode } from 'react';

import PROMPTS from '@/lib/prompts.json';

/** Whether keys that have a sign say what they are called as well. */
const HAS_WORDS = true;
/** What's drawn on them on most keyboards. */
const SIGNS: Record<string, LucideIcon> = {
  Shift: ArrowBigUp,
  Tab: ArrowRightToLine,
  Enter: CornerDownLeft,
  Space,
};
/** As it's on the key, where the whole name is long. */
const SHORT: Record<string, string> = { Escape: 'Esc' };

interface Drawing {
  name: string;
  window: string;
  ink: string;
  /** What's meant of it, such as one way of a d-pad. */
  meant?: string;
}
const NAMED = new Map<string, Drawing>(Object.values(PROMPTS.others).map((one) => [one.name, one]));

/** What fingers do. */
export type Gesture = keyof typeof PROMPTS.gestures;
/** Which button of a controller, by where it is. */
export type Button = keyof typeof PROMPTS.Xbox;
/** The controllers there are icons for on the website. */
export const CONTROLLERS = ['Xbox', 'PlayStation'] as const;

/** From Kenney's Input Prompts (CC0), by way of apps/godot/tools/bakery/prompts.ts. */
const Picture = ({ name, window, ink, meant }: Drawing) => (
  <svg viewBox={window} role='img' className='size-7 shrink-0'>
    <title>{name}</title>
    {/* All of it can be pointed at, for its name */}
    <rect width='100%' height='100%' x={window.split(' ')[0]} y={window.split(' ')[1]} fill='transparent' />
    <path d={ink} fill='currentColor' />
    {meant && <path d={meant} className='fill-ember' />}
  </svg>
);

export const ButtonIcon = ({ controller, button }: { controller: (typeof CONTROLLERS)[number]; button: Button }) => (
  <Picture {...PROMPTS[controller][button]} />
);

/** A key, or a part of the mouse, by its name. */
export function Key({ name }: { name: string }) {
  const drawing = NAMED.get(name);
  if (drawing) return <Picture {...drawing} />;
  const Sign = SIGNS[name];
  const word = SHORT[name] ?? name;
  const isWhole = word === name && (HAS_WORDS || !Sign);
  return (
    <kbd
      title={isWhole ? undefined : name}
      className='inline-flex h-7 min-w-7 items-center justify-center gap-1.25 rounded-md bg-foreground px-1.5 font-sans text-[0.9375rem] leading-none font-extrabold text-card'
    >
      {Sign && <Sign aria-hidden className='size-4' strokeWidth={2.75} />}
      {(HAS_WORDS || !Sign) && <span aria-hidden={!isWhole}>{word}</span>}
      {!isWhole && <span className='sr-only'>{name}</span>}
    </kbd>
  );
}

/** What fingers do, for next to words that say it: the pack only has right hands. */
export const GestureIcon = ({ gesture, isLeft }: { gesture: Gesture; isLeft?: boolean }) => (
  <svg viewBox={PROMPTS.gestures[gesture].window} aria-hidden className={cn('size-8', isLeft && '-scale-x-100')}>
    <path d={PROMPTS.gestures[gesture].ink} fill='currentColor' />
  </svg>
);

/** A button of the game on touchscreens, with what's on it there. */
export const TouchButton = ({ look, isWide, children }: { look: string; isWide?: boolean; children: ReactNode }) => (
  <span
    title={look}
    className={cn(
      'flex h-7 items-center justify-center gap-1 rounded-full bg-foreground text-[0.9375rem] leading-none font-extrabold text-card',
      isWide ? 'px-2.5' : 'w-7',
    )}
  >
    {children}
  </span>
);
