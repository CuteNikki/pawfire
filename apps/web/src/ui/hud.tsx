import { LogOut, Menu as MenuIcon, Smile } from 'lucide-react';
import { useCallback, useEffect, useRef, useState, type ComponentProps } from 'react';

import { EMOTES, type PickedEmote } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { isForInterface } from '@/game/controls';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { Chat } from './chat';
import { ControlsHint } from './controls-hint';
import { EmoteWheel } from './emote-wheel';
import { Fps } from './fps';
import { InteractWheel } from './interact-wheel';
import { Menu, type MenuPage } from './menu';
import { OfferButton } from './offer';
import { PlayerList } from './player-list';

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
  const [wheel, setWheel] = useState<'emotes' | 'interact' | null>(null);
  const [menu, setMenu] = useState<MenuPage | null>(null);
  /** The menu's button, if the keyboard pressed it, for the focus to go back to. */
  const opener = useRef<HTMLButtonElement | null>(null);
  useEffect(() => {
    if (menu !== null) return;
    opener.current?.focus();
    opener.current = null;
  }, [menu]);
  const openEmotes = useCallback((open: boolean) => setWheel(open ? 'emotes' : null), []);
  const openInteract = useCallback((open: boolean) => setWheel(open ? 'interact' : null), []);
  const pick = useCallback((emote: PickedEmote) => session.emote(emote), [session]);

  const stop = useCallback(() => session.stopEmote(), [session]);

  // The number keys are a shortcut past the wheel, unless they pick from the other one
  useEffect(() => {
    if (wheel === 'interact') return;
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
  }, [pick, wheel]);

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
        <RoundButton label='Emotes (Q)' onClick={() => setWheel('emotes')}>
          <Smile />
        </RoundButton>
        <RoundButton
          label='Menu (Esc)'
          aria-haspopup='dialog'
          onClick={({ detail, currentTarget }) => {
            opener.current = detail === 0 ? currentTarget : null;
            setMenu('list');
          }}
        >
          <MenuIcon />
        </RoundButton>
        <RoundButton label='Leave the camp' onClick={() => session.leave()}>
          <LogOut />
        </RoundButton>
      </div>

      <Fps session={session} />

      <div className='absolute inset-x-4 top-16 flex justify-center'>
        {reconnecting ? (
          <output className='rounded-full bg-card px-4 py-2 text-sm font-bold whitespace-nowrap shadow-md'>
            Connection lost, reconnecting...
          </output>
        ) : (
          <ControlsHint hidden={menu !== null} />
        )}
      </div>

      <Chat onSend={(text, to) => session.say(text, to)} />
      <EmoteWheel
        open={wheel === 'emotes'}
        current={session.currentEmote}
        onOpenChange={openEmotes}
        onPick={pick}
        onStop={stop}
      />
      <Menu session={session} page={menu} busy={wheel !== null} onPageChange={setMenu} />
      <OfferButton session={session} />
      <InteractWheel session={session} open={wheel === 'interact'} onOpenChange={openInteract} />
    </div>
  );
}
