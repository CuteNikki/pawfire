import { useEffect, useState } from 'react';

const SEEN = 'campfire:seen-controls';
/** How long it stays, in ms, before it fades. */
const STAY = 9000;

const CONTROLS = [
  ['WASD', 'Walk'],
  ['Shift', 'Run'],
  ['Space', 'Jump'],
  ['Drag', 'Look around'],
  ['Q', 'Emotes'],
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
export function ControlsHint() {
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
      className={`absolute top-16 left-1/2 grid w-max max-w-[calc(100%-2rem)] -translate-x-1/2 grid-cols-2 gap-x-6 gap-y-2 rounded-xl bg-card px-5 py-4 text-sm shadow-lg transition-[opacity,visibility] duration-700 sm:grid-cols-3 pointer-coarse:hidden ${faded ? 'invisible opacity-0' : ''}`}
    >
      {CONTROLS.map(([key, action]) => (
        <div key={key} className='flex items-center gap-2'>
          <dt>
            <kbd className='rounded-md border border-input bg-muted px-2 py-0.5 font-sans font-bold'>{key}</kbd>
          </dt>
          <dd className='text-muted-foreground'>{action}</dd>
        </div>
      ))}
    </dl>
  );
}
