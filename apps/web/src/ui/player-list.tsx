import { Crown, MessageCircle, Users } from 'lucide-react';
import { useEffect, useState } from 'react';

import { MAX_PLAYERS } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover';
import { isForInterface } from '@/game/controls';
import { useCursor } from '@/mouse';
import { useStore } from '@/store';

/** Whether Tab is held. Whoever is going through the buttons with it keeps it for that. */
function useTabHeld() {
  const [held, setHeld] = useState(false);

  useEffect(() => {
    const listeners = new AbortController();
    const { signal } = listeners;
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.code !== 'Tab' || event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        if (event.target instanceof Element && event.target.matches('button:focus-visible')) return;
        event.preventDefault();
        setHeld(true);
      },
      { signal },
    );
    window.addEventListener('keyup', (event) => event.code === 'Tab' && setHeld(false), { signal });
    window.addEventListener('blur', () => setHeld(false), { signal });
    return () => listeners.abort();
  }, []);

  return held;
}

/** How many players there are. Click it, or hold Tab, to see who. */
export function PlayerList() {
  const players = useStore((state) => state.players);
  const you = useStore((state) => state.you);
  const about = useStore((state) => state.camp?.about);
  const [clicked, setClicked] = useState(false);
  const held = useTabHeld();
  const open = clicked || held;
  useCursor(open);

  const everyone = Object.entries(players);
  const rows = [...everyone.filter(([id]) => id === you), ...everyone.filter(([id]) => id !== you)];

  return (
    <Popover open={open} onOpenChange={setClicked}>
      <PopoverTrigger asChild>
        <Button
          variant='secondary'
          className='pointer-events-auto rounded-full bg-card px-3 font-bold tabular-nums shadow-md'
          title='Players (Tab)'
        >
          <Users aria-hidden />
          <span className='sr-only'>Players:</span>
          {everyone.length} / {about?.size ?? MAX_PLAYERS}
        </Button>
      </PopoverTrigger>
      <PopoverContent
        align='end'
        sideOffset={8}
        collisionPadding={12}
        aria-label='Players'
        className='flex max-h-(--radix-popover-content-available-height) w-64 flex-col overflow-hidden rounded-xl p-0 shadow-lg'
        // The keys stay with the game
        onOpenAutoFocus={(event) => event.preventDefault()}
        onCloseAutoFocus={(event) => event.preventDefault()}
      >
        <p className='truncate px-3.5 pt-3 font-bold'>{about?.name}</p>
        <ul className='flex scrollbar-thin [scrollbar-color:var(--input)_transparent] flex-col overflow-y-auto p-2'>
          {rows.map(([id, { name, isOwner, portrait }]) => (
            <li key={id} className='flex items-center gap-3 px-1.5 py-1'>
              <span className='size-10 shrink-0 overflow-hidden rounded-full bg-accent'>
                {portrait && <img src={portrait} alt='' className='size-full' />}
              </span>
              <span className='flex min-w-0 flex-1 items-center gap-1.5 font-bold'>
                <span className='truncate'>{name}</span>
                {isOwner && (
                  <span title='Owns this camp' className='shrink-0 text-primary'>
                    <Crown aria-hidden className='size-4' />
                    <span className='sr-only'>Owns this camp</span>
                  </span>
                )}
              </span>
              {id === you ? (
                <span className='rounded-full bg-secondary px-2 py-0.5 text-xs font-bold text-muted-foreground'>
                  You
                </span>
              ) : (
                <Button
                  variant='ghost'
                  size='icon'
                  className='rounded-full'
                  aria-label={`Whisper to ${name}`}
                  title='Whisper'
                  onClick={() => {
                    setClicked(false);
                    useStore.setState({ whisperTo: { id, name, write: true } });
                  }}
                >
                  <MessageCircle />
                </Button>
              )}
            </li>
          ))}
        </ul>
        {rows.length === 1 && (
          <p className='px-3.5 pb-3 text-sm text-muted-foreground'>Nobody else is here right now.</p>
        )}
      </PopoverContent>
    </Popover>
  );
}
