import { Music } from 'lucide-react';
import { useEffect } from 'react';

import { Button } from '@/components/ui/button';
import { isForInterface } from '@/game/controls';
import { useStore } from '@/store';

import { Key } from './key';

/** Shows up next to someone who dances, to dance the same moves together. */
export function DanceAlong({ onJoin }: { onJoin: () => void }) {
  const name = useStore(({ partner, players }) => (partner ? players[partner]?.name : undefined));

  useEffect(() => {
    if (!name) return;
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.code !== 'KeyF' || event.repeat || event.ctrlKey || event.metaKey || event.altKey) return;
        if (!isForInterface(event)) onJoin();
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  }, [name, onJoin]);

  if (!name) return null;

  return (
    <Button
      variant='secondary'
      className='pointer-events-auto max-w-full animate-pop rounded-full bg-card shadow-md'
      onClick={onJoin}
    >
      <span className='pointer-coarse:hidden'>
        <Key>F</Key>
      </span>
      <Music className='hidden pointer-coarse:block' aria-hidden />
      <span className='truncate'>Dance with {name}</span>
    </Button>
  );
}
