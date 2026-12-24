import { useEffect, useState } from 'react';

import { Key } from './key';

const SEEN = 'campfire:seen-controls';
/** How long it stays, in ms, before it fades. */
const STAY = 9000;

const CONTROLS = [
  ['WASD', 'Walk'],
  ['Tap WASD', 'Turn'],
  ['Shift', 'Run'],
  ['Space', 'Jump'],
  ['Drag', 'Look around'],
  ['Q', 'Emotes'],
  ['E', 'Interact'],
  ['Enter', 'Chat'],
] as const;

function isFirstVisit() {
  try {
    return localStorage.getItem(SEEN) === null;
  } catch {
    // Without storage it would come back on every visit
    return false;
  }
}

/** The keys, shown once to someone who has never played, for a moment. */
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

  if (!first) return null;

  return (
    <dl
      className={`grid w-max max-w-full grid-cols-[auto_auto] gap-x-6 gap-y-2 rounded-xl bg-card px-5 py-4 text-sm shadow-lg transition-[opacity,visibility] duration-700 md:grid-cols-4 pointer-coarse:hidden ${faded || hidden ? 'invisible opacity-0' : ''}`}
    >
      {CONTROLS.map(([key, action]) => (
        <div key={key} className='flex items-center gap-2'>
          <dt className='whitespace-nowrap'>
            <Key>{key}</Key>
          </dt>
          <dd className='text-muted-foreground'>{action}</dd>
        </div>
      ))}
    </dl>
  );
}
