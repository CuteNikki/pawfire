import { cn } from 'cn';
import { useEffect, useRef, useState, type RefObject } from 'react';

import { groupLines } from '@/chat-groups';
import { useCursor } from '@/mouse';
import { partyOthers } from '@/party';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { ChatField } from './chat-field';
import { BubbleGroup, PanelGroup } from './chat-lines';

/** How many lines show while the chat isn't open. On phones there's less room. */
const RECENT_LINES = { usual: 5, touch: 3 };
/** They fade once nothing has been said for this long, in ms. */
const FADE_AFTER = 12_000;
/** The last line that has shown already, in the menu or at the camp before. */
const shown = { upTo: -1 };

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
  const [fadedAt, setFadedAt] = useState(() => shown.upTo);
  const last = chat.at(-1)?.key ?? -1;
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

  // At the newest line, also once a keyboard has taken some of the room
  useEffect(() => {
    const { current } = list;
    if (!current) return;
    const observer = new ResizeObserver(() => current.scrollTo({ top: current.scrollHeight }));
    observer.observe(current);
    return () => observer.disconnect();
  }, []);

  useEffect(() => {
    list.current?.scrollTo({ top: list.current.scrollHeight });
    shown.upTo = last;
    if (open) return;
    const timer = setTimeout(() => setFadedAt(last), FADE_AFTER);
    return () => clearTimeout(timer);
  }, [last, open]);

  const faded = !open && last <= fadedAt;
  const Group = open ? PanelGroup : BubbleGroup;

  return (
    <div
      ref={whole}
      // On phones it's at the top of what the keyboard leaves free while someone types: sideways, that's hardly more
      className='group/chat flex w-full sized-text touch:focus-within:absolute touch:focus-within:inset-x-0 touch:focus-within:top-(--seen-top,0px) touch:focus-within:h-(--seen-height,100dvh) touch:focus-within:screen-edges touch:focus-within:pt-[max(--spacing(1),env(safe-area-inset-top))] touch:focus-within:pb-1'
    >
      <div
        className={cn(
          'flex w-full max-w-sm flex-col',
          open &&
            'pointer-events-auto max-h-[min(--spacing(112),70dvh)] self-end overflow-hidden rounded-xl border bg-card text-card-foreground shadow-xl touch:max-h-full touch:flex-col-reverse touch:self-start touch:small:landscape:max-w-3xl touch:small:landscape:flex-row-reverse touch:small:landscape:*:w-1/2',
        )}
      >
        <ul
          ref={list}
          data-keys
          aria-live='polite'
          aria-label='Chat'
          className={cn(
            'flex flex-col transition-opacity duration-500 group-has-[[role=listbox]]/chat:hidden',
            open
              ? 'min-h-0 scrollbar-thin [scrollbar-color:var(--input)_transparent] gap-3 overflow-y-auto overscroll-contain p-3.5 empty:hidden touch:small:landscape:gap-1 touch:small:landscape:px-2 touch:small:landscape:py-0.5'
              : 'gap-2',
            faded && 'opacity-0',
            // Next to the pictures of the party, and the microphones of those who talk
            hasParty && !open && 'touch:max-sm:mr-16',
          )}
        >
          {groupLines(open ? chat : chat.slice(-RECENT_LINES[touch ? 'touch' : 'usual'])).map((group) => (
            <Group key={group.key} group={group} />
          ))}
        </ul>
        <ChatField session={session} />
      </div>
    </div>
  );
}
