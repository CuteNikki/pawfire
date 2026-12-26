import { cn } from 'cn';
import { useEffect, useRef, useState } from 'react';

import { useStore } from '@/store';

import { Key, KEY_IN } from './key';
import { useKeyName } from './use-key';

const LEARNED = 'campfire:threw-snowball';

function hasLearned() {
  try {
    return localStorage.getItem(LEARNED) !== null;
  } catch {
    return false;
  }
}

/** How snowballs work, wherever there's snow, until the player has thrown one. */
export function SnowHint({ hidden }: { hidden: boolean }) {
  const snowball = useStore((state) => state.snowball);
  const device = useStore((state) => state.device);
  const key = useKeyName('snowball');
  const [learned, setLearned] = useState(hasLearned);
  const held = useRef(false);

  useEffect(() => {
    if (held.current && snowball !== 'held') {
      setLearned(true);
      try {
        localStorage.setItem(LEARNED, 'yes');
      } catch {
        // Then they see it again next time
      }
    }
    held.current = snowball === 'held';
  }, [snowball]);

  // Phones have a button for it
  if (learned || device === 'touch') return null;
  const isShown = snowball !== null && !hidden;
  return (
    <div
      className={`absolute inset-x-4 bottom-20 flex justify-center transition-[opacity,visibility] ${isShown ? '' : 'invisible opacity-0'}`}
    >
      <p
        className={cn(
          'flex items-center gap-2 bg-card py-1.5 pr-4 text-sm font-bold whitespace-nowrap shadow-md',
          KEY_IN.pill,
        )}
      >
        {device === 'pad' ? <Key>Right</Key> : <Key>{key}</Key>}
        {snowball === 'held' ? 'Throw it' : 'Make a snowball'}
      </p>
    </div>
  );
}
