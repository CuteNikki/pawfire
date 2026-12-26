import { useEffect, useState } from 'react';

import type { Session } from '@/session';
import { useStore } from '@/store';

/** How many frames a second the game draws, for those who want to know. */
export function Fps({ session }: { session: Session }) {
  const shown = useStore((state) => state.settings.showFps);
  const [fps, setFps] = useState(0);

  useEffect(() => {
    if (!shown) return;
    const timer = setInterval(() => setFps(session.fps), 500);
    return () => clearInterval(timer);
  }, [shown, session]);

  if (!shown) return null;
  return (
    <p className='absolute top-3 left-3 flex h-9 items-center gap-1 rounded-full bg-card px-3 text-sm font-bold tabular-nums shadow-md sm:top-4 sm:left-4 touch:group-has-[#chat-input:focus]/hud:invisible'>
      {fps} <span className='max-sm:sr-only'>FPS</span>
    </p>
  );
}
