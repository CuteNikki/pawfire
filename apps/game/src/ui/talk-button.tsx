import { cn } from 'cn';
import { Headset, Mic, MicOff } from 'lucide-react';

import { isBarred } from '@/moderation';
import { hasToAgree } from '@/recording';
import type { Session } from '@/session';
import { addLine, useStore } from '@/store';
import type { ChannelKind } from '@/voice/channel';

import { CornerKey } from './key';
import { RoundButton } from './round-button';
import { useKey, useKeyName } from './use-key';

const TALKS = {
  near: { label: 'Talk', action: 'talk', on: Mic, off: MicOff },
  party: { label: 'Talk to your party', action: 'party', on: Headset, off: Headset },
} as const;

function sayWhy(kind: ChannelKind) {
  const isUnseen = useStore.getState().channels[kind]?.unseen;
  if (!isUnseen && hasToAgree()) useStore.setState({ asksRecording: true });
  else
    addLine(
      null,
      isUnseen
        ? "You can't talk while you listen without being seen"
        : 'Guests can only listen. Sign in under Menu > Account to talk',
      'error',
    );
}

/** Shows whether those close by, or the party, can hear the player, and turns their microphone on. */
export function TalkButton({ session, kind }: { session: Session; kind: ChannelKind }) {
  const shown = useStore((state) => state.settings.voice && state.channels[kind] !== null);
  const listensOnly = useStore((state) => state.channels[kind]?.listensOnly ?? false);
  const isConnected = useStore((state) => state.channels[kind]?.isConnected ?? false);
  const on = useStore((state) => state.channels[kind]?.isOn ?? false);
  const { label, action, ...icons } = TALKS[kind];
  const key = useKeyName(action);
  const Icon = on ? icons.on : icons.off;

  const press = () => {
    if (listensOnly) sayWhy(kind);
    else if (!isBarred('voice')) session.voice.press(kind, true);
  };
  // Lets go of it in any case, or they would be heard without knowing
  useKey(action, press, { on: shown, onLift: () => session.voice.press(kind, false) });
  const isOff = useStore(({ camp, settings }) => kind === 'near' && settings.voice && camp?.about.voice === false);
  useKey(action, () => addLine(null, 'The owner has turned the voice chat off at this camp', 'error'), { on: isOff });

  if (!shown) return null;
  return (
    <RoundButton
      label={`${label} (${key})`}
      // Hard to miss, as others hear them now
      variant={on ? 'default' : 'secondary'}
      className={cn('pointer-events-auto relative rounded-full shadow-md', !on && 'bg-card')}
      aria-pressed={on}
      disabled={!isConnected && !listensOnly}
      onClick={() => {
        if (listensOnly) sayWhy(kind);
        else if (!isBarred('voice')) session.voice.toggle(kind);
      }}
    >
      <Icon className={on ? undefined : 'text-muted-foreground'} />
      <CornerKey action={action} />
    </RoundButton>
  );
}
