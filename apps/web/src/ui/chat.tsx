import { X } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';

import { cleanText, MAX_CHAT_LENGTH } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { isForInterface } from '@/game/controls';
import { addLine, useStore } from '@/store';

import { readWhisper } from './whisper';

/** How many lines show while the chat isn't open. */
const RECENT_LINES = 5;
/** They fade once nothing has been said for this long, in ms. */
const FADE_AFTER = 12_000;

export function Chat({ onSend }: { onSend: (text: string, to?: string) => void }) {
  const chat = useStore((state) => state.chat);
  const whisperTo = useStore((state) => state.whisperTo);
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
    if (whisperTo?.write) input.current?.focus();
  }, [whisperTo]);

  /** Sends what was typed, or keeps it there if the one it's for isn't around. */
  const submit = () => {
    const { players, you } = useStore.getState();
    const others = Object.entries(players).flatMap(([id, { name }]) => (id === you ? [] : [{ id, name }]));
    const typed = readWhisper(text, others);
    if (typed && !typed.to) {
      addLine(null, 'Nobody here has that name');
      return;
    }
    const to = typed?.to ?? whisperTo;
    if (typed) useStore.setState({ whisperTo: to });
    if (to && !players[to.id]) {
      addLine(null, `${to.name} isn't here anymore`);
      return;
    }
    const message = cleanText(typed?.text ?? text, MAX_CHAT_LENGTH);
    setText('');
    // Only a name so far, so the message comes next
    if (typed && !message) return;
    if (message) onSend(message, to?.id);
    input.current?.blur();
  };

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
            className={`w-fit max-w-full rounded-md px-2.5 py-1 wrap-anywhere backdrop-blur-md ${line.whisper ? 'bg-accent/90 text-accent-foreground' : 'bg-foreground/65'}`}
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
        className='pointer-events-auto flex h-9 items-center rounded-md border border-input bg-card/80 shadow-xs backdrop-blur-md transition-[color,box-shadow] has-[input:focus-visible]:border-ring has-[input:focus-visible]:bg-card/95 has-[input:focus-visible]:ring-[3px] has-[input:focus-visible]:ring-ring/50'
        onSubmit={(event) => {
          event.preventDefault();
          submit();
        }}
      >
        {whisperTo && (
          <span className='ml-1.5 flex max-w-2/5 shrink-0 items-center rounded-full bg-accent pl-2.5 text-sm font-bold text-accent-foreground'>
            <span className='truncate'>To {whisperTo.name}</span>
            <Button
              type='button'
              variant='ghost'
              size='icon-xs'
              className='rounded-full'
              aria-label='Talk to everyone again'
              onClick={() => useStore.setState({ whisperTo: null })}
            >
              <X />
            </Button>
          </span>
        )}
        <Input
          ref={input}
          value={text}
          maxLength={MAX_CHAT_LENGTH}
          placeholder={whisperTo ? 'Whisper something' : 'Press Enter to chat'}
          aria-label='Chat message'
          autoComplete='off'
          // The box around it has the border and the ring
          className='h-full border-0 shadow-none focus-visible:ring-0'
          onChange={(event) => setText(event.target.value)}
          onKeyDown={({ key }) => {
            if (key === 'Backspace' && !text) useStore.setState({ whisperTo: null });
          }}
        />
      </form>
    </div>
  );
}
