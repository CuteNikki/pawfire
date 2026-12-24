import { useEffect, useRef, useState } from 'react';

import { cleanText, MAX_CHAT_LENGTH } from '@campfire/shared';
import { Input } from '@/components/ui/input';
import { isForInterface } from '@/game/controls';
import { useStore } from '@/store';

/** How many lines show while the chat isn't open. */
const RECENT_LINES = 5;
/** They fade once nothing has been said for this long, in ms. */
const FADE_AFTER = 12_000;

export function Chat({ onSend }: { onSend: (text: string) => void }) {
  const chat = useStore((state) => state.chat);
  const [open, setOpen] = useState(false);
  /** The last line there was when the chat faded. A new one brings it back. */
  const [fadedAt, setFadedAt] = useState<number>();
  const [text, setText] = useState('');
  const whole = useRef<HTMLDivElement>(null);
  const input = useRef<HTMLInputElement>(null);
  const list = useRef<HTMLUListElement>(null);

  useEffect(() => {
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.code !== 'Enter' || isForInterface(event)) return;
        event.preventDefault();
        input.current?.focus();
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  }, []);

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
        if (key === 'Escape' && target instanceof HTMLElement) target.blur();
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
    <div ref={whole} className='flex w-full max-w-sm flex-col gap-2'>
      <ul
        ref={list}
        data-keys
        aria-live='polite'
        aria-label='Chat'
        className={`flex max-h-32 flex-col gap-1 rounded-lg text-sm text-background transition-opacity duration-500 sm:max-h-48 ${open ? 'pointer-events-auto overflow-y-auto' : 'overflow-hidden'} ${faded ? 'opacity-0' : ''}`}
      >
        {(open ? chat : chat.slice(-RECENT_LINES)).map((line) => (
          <li
            key={line.key}
            className='w-fit max-w-full rounded-md bg-foreground/65 px-2.5 py-1 wrap-anywhere backdrop-blur-md'
          >
            {line.name === null ? (
              <span className='italic'>{line.text}</span>
            ) : (
              <>
                <span className='font-extrabold'>{line.name}:</span> {line.text}
              </>
            )}
          </li>
        ))}
      </ul>
      <form
        className='pointer-events-auto'
        onSubmit={(event) => {
          event.preventDefault();
          const message = cleanText(text, MAX_CHAT_LENGTH);
          if (message) onSend(message);
          setText('');
          input.current?.blur();
        }}
      >
        <Input
          ref={input}
          value={text}
          maxLength={MAX_CHAT_LENGTH}
          placeholder='Press Enter to chat'
          aria-label='Chat message'
          autoComplete='off'
          className='bg-card/80 backdrop-blur-md focus-visible:bg-card/95'
          onChange={(event) => setText(event.target.value)}
        />
      </form>
    </div>
  );
}
