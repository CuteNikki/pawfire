import { useEffect, useState } from 'react';

import { useStore } from '@/store';

import { CONTROLS } from './controls';
import { Key } from './key';

const SEEN = 'campfire:seen-controls';
/** How long it stays, in ms, before it fades. */
const STAY = 9000;

function isFirstVisit() {
  try {
    return localStorage.getItem(SEEN) === null;
  } catch {
    // Without storage it would come back on every visit
    return false;
  }
}

/** How to play, shown once to someone who has never played, for a moment. */
export function ControlsHint({ hidden }: { hidden: boolean }) {
  const [first] = useState(isFirstVisit);
  const [faded, setFaded] = useState(false);

  useEffect(() => {
    if (!first) return;
    try {
      localStorage.setItem(SEEN, 'yes');
    } catch {
      // Then they see it again next time
    }
    const timer = setTimeout(() => setFaded(true), STAY);
    return () => clearTimeout(timer);
  }, [first]);

  const device = useStore((state) => state.device);
  if (!first) return null;

  return (
    <dl
      className={`grid w-max max-w-full grid-cols-[auto_auto] gap-x-6 gap-y-2 rounded-xl bg-card px-5 py-4 text-sm shadow-lg transition-[opacity,visibility] duration-700 md:grid-cols-4 ${faded || hidden ? 'invisible opacity-0' : ''}`}
    >
      {CONTROLS[device].first.map(([key, action]) => (
        <div key={action} className='flex items-center gap-2 touch:flex-col touch:gap-1'>
          <dt className='whitespace-nowrap'>{typeof key === 'string' ? <Key>{key}</Key> : <Key {...key} />}</dt>
          <dd className='text-muted-foreground'>{action}</dd>
        </div>
      ))}
    </dl>
  );
}
