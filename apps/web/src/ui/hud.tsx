import { LogOut, Settings, Smile } from 'lucide-react';
import { useCallback, useEffect, useState, type ComponentProps } from 'react';

import { EMOTES, type PickedEmote, type Touch } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { isForInterface } from '@/game/controls';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { Chat } from './chat';
import { ControlsHint } from './controls-hint';
import { DanceAlong } from './dance-along';
import { EmoteWheel } from './emote-wheel';
import { Fps } from './fps';
import { PlayerList } from './player-list';
import { SettingsDialog } from './settings-dialog';
import { TouchButtons } from './touch-buttons';

function RoundButton({ label, ...props }: { label: string } & ComponentProps<typeof Button>) {
  return (
    <Button
      variant='secondary'
      size='icon'
      className='pointer-events-auto rounded-full bg-card shadow-md'
      aria-label={label}
      title={label}
      {...props}
    />
  );
}

export function Hud({ session }: { session: Session }) {
  const reconnecting = useStore((state) => state.phase === 'reconnecting');
  const [wheelOpen, setWheelOpen] = useState(false);
  const pick = useCallback((emote: PickedEmote) => session.emote(emote), [session]);

  const stop = useCallback(() => session.stopEmote(), [session]);
  const danceAlong = useCallback(() => session.danceAlong(), [session]);
  const touch = useCallback((kind: Touch) => session.touch(kind), [session]);

  // The number keys are a shortcut past the wheel
  useEffect(() => {
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.repeat || event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        const emote = EMOTES[Number(/^Digit(\d)$/.exec(event.code)?.[1]) - 1];
        if (emote) pick(emote);
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  }, [pick]);

  // A button that was clicked would keep the focus, and take Space and Tab away from the game
  useEffect(() => {
    const listeners = new AbortController();
    window.addEventListener(
      'click',
      ({ detail }) => {
        // 0 for the keyboard, which does need the focus to stay
        if (detail > 0 && document.activeElement instanceof HTMLButtonElement) document.activeElement.blur();
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  }, []);

  return (
    <div className='pointer-events-none absolute inset-0 flex flex-col justify-between gap-4 p-3 sm:p-4'>
      <div className='flex items-center justify-end gap-2'>
        <PlayerList />
        <RoundButton label='Emotes (Q)' onClick={() => setWheelOpen(true)}>
          <Smile />
        </RoundButton>
        <SettingsDialog>
          <RoundButton label='Settings'>
            <Settings />
          </RoundButton>
        </SettingsDialog>
        <RoundButton label='Leave the camp' onClick={() => session.leave()}>
          <LogOut />
        </RoundButton>
      </div>

      <Fps session={session} />

      <DanceAlong onJoin={danceAlong} />
      <TouchButtons onTouch={touch} />
      <div className='absolute inset-x-4 top-16 flex justify-center'>
        {reconnecting ? (
          <output className='rounded-full bg-card px-4 py-2 text-sm font-bold whitespace-nowrap shadow-md'>
            Connection lost, reconnecting...
          </output>
        ) : (
          <ControlsHint />
        )}
      </div>

      <Chat onSend={(text, to) => session.say(text, to)} />
      <EmoteWheel
        open={wheelOpen}
        current={session.currentEmote}
        onOpenChange={setWheelOpen}
        onPick={pick}
        onStop={stop}
      />
    </div>
  );
}
