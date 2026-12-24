import { Armchair, Hand, Laugh, LogOut, Music, PartyPopper, Users, type LucideIcon } from 'lucide-react';
import { useEffect } from 'react';

import { EMOTES, MAX_PLAYERS, type Emote } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { isForInterface } from '@/game/controls';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { Chat } from './chat';

const EMOTE_BUTTONS: Record<Emote, { label: string; icon: LucideIcon }> = {
  wave: { label: 'Wave', icon: Hand },
  cheer: { label: 'Cheer', icon: PartyPopper },
  laugh: { label: 'Laugh', icon: Laugh },
  dance: { label: 'Dance', icon: Music },
  sit: { label: 'Sit', icon: Armchair },
};

export function Hud({ session }: { session: Session }) {
  const reconnecting = useStore((state) => state.phase === 'reconnecting');
  const count = useStore((state) => Object.keys(state.players).length);

  useEffect(() => {
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.repeat || event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        const emote = EMOTES[Number(/^Digit(\d)$/.exec(event.code)?.[1]) - 1];
        if (emote) session.emote(emote);
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  }, [session]);

  return (
    <div className='pointer-events-none absolute inset-0 flex flex-col justify-between gap-4 p-3 sm:p-4'>
      <div className='flex items-start justify-between gap-2'>
        <p className='rounded-full bg-primary/75 px-3 py-1.5 text-sm font-semibold text-primary-foreground max-lg:hidden'>
          WASD to walk, Shift to run, Space to jump, drag to look around
        </p>
        <div className='ml-auto flex items-center gap-2'>
          <p className='flex h-9 items-center gap-2 rounded-full bg-card px-3 text-sm font-bold tabular-nums shadow-md'>
            <Users className='size-4' aria-hidden />
            <span className='sr-only'>Players:</span>
            {count} / {MAX_PLAYERS}
          </p>
          <Button
            variant='secondary'
            size='icon'
            className='pointer-events-auto rounded-full bg-card shadow-md'
            aria-label='Leave the camp'
            title='Leave the camp'
            onClick={() => session.leave()}
          >
            <LogOut />
          </Button>
        </div>
      </div>

      {reconnecting && (
        <output className='absolute top-16 left-1/2 -translate-x-1/2 rounded-full bg-card px-4 py-2 text-sm font-bold whitespace-nowrap shadow-md'>
          Connection lost, reconnecting...
        </output>
      )}

      <div className='flex flex-col gap-3 lg:grid lg:grid-cols-[1fr_auto_1fr] lg:items-end'>
        <Chat onSend={(text) => session.say(text)} />
        <div className='pointer-events-auto flex gap-1.5 self-center rounded-xl bg-card/90 p-1.5 shadow-md lg:self-end'>
          {EMOTES.map((emote, i) => {
            const { label, icon: Icon } = EMOTE_BUTTONS[emote];
            return (
              <Button
                key={emote}
                variant='ghost'
                className='h-auto w-13 flex-col gap-0.5 px-0 py-1.5 text-xs font-bold'
                aria-keyshortcuts={String(i + 1)}
                title={`${label} (${i + 1})`}
                // Keeps the focus where it was, so Space goes on jumping after a click
                onPointerDown={(event) => event.preventDefault()}
                onMouseDown={(event) => event.preventDefault()}
                onClick={() => session.emote(emote)}
              >
                <Icon className='size-5' />
                {label}
              </Button>
            );
          })}
        </div>
      </div>
    </div>
  );
}
