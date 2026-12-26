import { cn } from 'cn';
import { useEffect, useRef, useState, type RefObject } from 'react';

import { useCursor } from '@/mouse';
import { partyOthers } from '@/party';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { ChatField } from './chat-field';

/** How many lines show while the chat isn't open. */
const RECENT_LINES = 5;
/** They fade once nothing has been said for this long, in ms. */
const FADE_AFTER = 12_000;

const TONES = {
  plain: 'bg-tag/65',
  whisper: 'bg-accent/90 text-accent-foreground',
  party: 'bg-primary/85 text-primary-foreground',
  error: 'bg-destructive-fill/90 text-white',
  news: 'bg-secondary text-secondary-foreground ring-2 ring-primary ring-inset',
};

/**
 * Tells an element's styles which part of the page can be seen, as `--seen-top` and `--seen-height`. The keyboard of a
 * phone covers the rest, and the browser may move the page to show what's typed into.
 */
function useSeenPart(element: RefObject<HTMLElement | null>, needed: boolean) {
  useEffect(() => {
    const { visualViewport: seen } = window;
    const { style } = element.current ?? {};
    if (!needed || !seen || !style) return;
    const follow = () => {
      style.setProperty('--seen-top', `${seen.pageTop}px`);
      style.setProperty('--seen-height', `${seen.height}px`);
    };
    follow();
    const listeners = new AbortController();
    const { signal } = listeners;
    seen.addEventListener('resize', follow, { signal });
    seen.addEventListener('scroll', follow, { signal });
    return () => {
      listeners.abort();
      style.removeProperty('--seen-top');
      style.removeProperty('--seen-height');
      // Safari doesn't always move it back
      window.scrollTo(0, 0);
    };
  }, [element, needed]);
}

export function Chat({ session }: { session: Session }) {
  const chat = useStore((state) => state.chat);
  const hasParty = useStore((state) => partyOthers(state).length > 0);
  const [open, setOpen] = useState(false);
  /** The last line there was when the chat faded. A new one brings it back. */
  const [fadedAt, setFadedAt] = useState<number>();
  const whole = useRef<HTMLDivElement>(null);
  const list = useRef<HTMLUListElement>(null);
  const touch = useStore((state) => state.device === 'touch');
  useCursor(open);
  useSeenPart(whole, open && touch);

  // Open for as long as the focus is in here, as Tab goes from the text field to the lines above it
  useEffect(() => {
    const element = whole.current;
    if (!element) return;
    const listeners = new AbortController();
    const { signal } = listeners;
    element.addEventListener('focusin', () => setOpen(true), { signal });
    element.addEventListener(
      'focusout',
      ({ relatedTarget }) => setOpen(relatedTarget instanceof Node && element.contains(relatedTarget)),
      { signal },
    );
    element.addEventListener(
      'keydown',
      ({ key, target }) => {
        // Suggestions close first
        if (key !== 'Escape' || !(target instanceof HTMLElement) || target.ariaExpanded === 'true') return;
        target.blur();
      },
      { signal },
    );
    return () => listeners.abort();
  }, []);

  useEffect(() => {
    list.current?.scrollTo({ top: list.current.scrollHeight });
    if (open) return;
    const timer = setTimeout(() => setFadedAt(chat.at(-1)?.key), FADE_AFTER);
    return () => clearTimeout(timer);
  }, [chat, open]);

  const faded = !open && fadedAt === chat.at(-1)?.key;

  return (
    <div
      ref={whole}
      // On phones it's at the top of what the keyboard leaves free while someone types: sideways, that's hardly more
      className='flex w-full flex-col gap-2 *:max-w-sm touch:flex-col-reverse touch:justify-end touch:focus-within:absolute touch:focus-within:inset-x-0 touch:focus-within:top-(--seen-top,0px) touch:focus-within:max-h-(--seen-height,100dvh) touch:focus-within:screen-edges touch:focus-within:pt-[max(--spacing(1),env(safe-area-inset-top))] touch:focus-within:pb-1 touch:landscape:*:max-w-[min(50%,--spacing(96))]'
    >
      <ul
        ref={list}
        data-keys
        aria-live='polite'
        aria-label='Chat'
        className={cn(
          'flex max-h-32 min-h-0 scrollbar-thin [scrollbar-color:var(--input)_transparent] flex-col gap-1 rounded-lg text-sm text-tag-foreground transition-opacity duration-500 sm:max-h-48',
          open ? 'pointer-events-auto overflow-y-auto' : 'overflow-hidden',
          faded && 'opacity-0',
          // Next to the pictures of the party, and the microphones of those who talk
          hasParty && 'touch:max-sm:mr-16',
        )}
      >
        {(open ? chat : chat.slice(-RECENT_LINES)).map((line) => (
          // Blurring what moves behind them takes phones a lot of time
          <li
            key={line.key}
            className={`w-fit max-w-full rounded-md px-2.5 py-1 wrap-anywhere backdrop-blur-md touch:backdrop-blur-none ${TONES[line.tone ?? 'plain']}`}
          >
            {line.name === null ? (
              <span className='italic'>{line.parts.map(({ text }) => text).join('')}</span>
            ) : (
              <>
                <span className='font-extrabold'>{line.name}:</span>{' '}
                {line.parts.map(({ text, mention }, i) =>
                  mention ? (
                    <strong key={i} className='font-extrabold'>
                      {text}
                    </strong>
                  ) : (
                    text
                  ),
                )}
              </>
            )}
          </li>
        ))}
      </ul>
      <ChatField session={session} />
    </div>
  );
}
