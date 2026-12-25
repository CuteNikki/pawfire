import { EyeOff, Feather } from 'lucide-react';
import { useEffect } from 'react';

import { isForInterface } from '@/game/controls';
import type { Session } from '@/session';
import { myRole, useStore } from '@/store';

/** Turns flying (G) and being invisible (H) on and off for those who look after the game, and shows them that it's on. */
export function Ghost({ session }: { session: Session }) {
  const isStaff = useStore((state) => myRole(state) !== null);
  const { hidden, flying } = useStore((state) => state.ghost);

  useEffect(() => {
    if (!isStaff) return;
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.repeat || event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        if (event.code === 'KeyG') session.setFlying(!flying);
        if (event.code === 'KeyH') session.setHidden(!hidden);
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  }, [isStaff, hidden, flying, session]);

  if (!hidden && !flying) return null;
  return (
    <output className='flex w-fit shrink-0 items-center gap-3 rounded-full bg-card px-4 py-2 text-sm font-bold whitespace-nowrap shadow-md'>
      {hidden && (
        <span className='flex items-center gap-1.5'>
          <EyeOff aria-hidden className='size-4' />
          Nobody sees you
        </span>
      )}
      {flying && (
        <span className='flex items-center gap-1.5'>
          <Feather aria-hidden className='size-4' />
          Flying
        </span>
      )}
    </output>
  );
}
