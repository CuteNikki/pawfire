import { cn } from 'cn';
import { Headset, Mic, MicOff } from 'lucide-react';
import { useEffect } from 'react';

import { isForInterface } from '@/game/controls';
import { isBarred } from '@/moderation';
import type { Session } from '@/session';
import { addLine, useStore } from '@/store';
import type { ChannelKind } from '@/voice/channel';

import { RoundButton } from './round-button';

const TALKS = {
  near: { label: 'Talk (V)', code: 'KeyV', on: Mic, off: MicOff },
  party: { label: 'Talk to your party (B)', code: 'KeyB', on: Headset, off: Headset },
};

const sayClosed = () =>
  addLine(null, 'Voice chat is only for players with an account. Sign in under Menu > Account', 'error');

/** Shows whether those close by, or the party, can hear the player, and turns their microphone on. */
export function TalkButton({ session, kind }: { session: Session; kind: ChannelKind }) {
  /** They could talk if they had an account. */
  const isClosed = useStore((state) => kind === 'near' && state.voiceClosed);
  const shown = useStore((state) => state.settings.voice && (isClosed || state.channels[kind] !== null));
  const isConnected = useStore((state) => state.channels[kind]?.isConnected ?? false);
  const on = useStore((state) => state.channels[kind]?.isOn ?? false);
  const { label, code, ...icons } = TALKS[kind];
  const Icon = on ? icons.on : icons.off;

  useEffect(() => {
    if (!shown) return;
    const { voice } = session;
    const listeners = new AbortController();
    const { signal } = listeners;
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.repeat || event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        if (event.code !== code) return;
        if (isClosed) sayClosed();
        else if (!isBarred('voice')) voice.press(kind, true);
      },
      { signal },
    );
    // Wherever that happens, or they would be heard without knowing
    window.addEventListener('keyup', (event) => event.code === code && voice.press(kind, false), { signal });
    window.addEventListener('blur', () => voice.press(kind, false), { signal });
    return () => listeners.abort();
  }, [session, shown, isClosed, kind, code]);

  if (!shown) return null;
  return (
    <RoundButton
      label={label}
      // Hard to miss, as others hear them now
      variant={on ? 'default' : 'secondary'}
      className={cn('pointer-events-auto rounded-full shadow-md', !on && 'bg-card')}
      aria-pressed={on}
      disabled={!isConnected && !isClosed}
      onClick={() => {
        if (isClosed) sayClosed();
        else if (!isBarred('voice')) session.voice.toggle(kind);
      }}
    >
      <Icon className={on ? undefined : 'text-muted-foreground'} />
    </RoundButton>
  );
}
