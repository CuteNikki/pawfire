import { cn } from 'cn';
import { Mic, MicOff } from 'lucide-react';
import { useEffect } from 'react';

import { isForInterface } from '@/game/controls';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { RoundButton } from './round-button';

/** Shows whether others can hear the player, and turns their microphone on. */
export function TalkButton({ session }: { session: Session }) {
  const shown = useStore((state) => state.hasVoice && state.settings.voice);
  const isConnected = useStore((state) => state.voice === 'on');
  const on = useStore((state) => state.microphoneOn);

  useEffect(() => {
    if (!shown) return;
    const { voice } = session;
    const listeners = new AbortController();
    const { signal } = listeners;
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.repeat || event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        if (event.code === 'KeyV') voice.press(true);
      },
      { signal },
    );
    // Wherever that happens, or they would be heard without knowing
    window.addEventListener('keyup', (event) => event.code === 'KeyV' && voice.press(false), { signal });
    window.addEventListener('blur', () => voice.press(false), { signal });
    return () => listeners.abort();
  }, [session, shown]);

  if (!shown) return null;
  return (
    <RoundButton
      label='Talk (V)'
      // Hard to miss, as others hear them now
      variant={on ? 'default' : 'secondary'}
      className={cn('pointer-events-auto rounded-full shadow-md', !on && 'bg-card')}
      aria-pressed={on}
      disabled={!isConnected}
      onClick={() => session.voice.toggle()}
    >
      {on ? <Mic /> : <MicOff className='text-muted-foreground' />}
    </RoundButton>
  );
}
