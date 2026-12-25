import { ChevronsUp, Flame, LogOut, Menu as MenuIcon, MessageCircle, Smile } from 'lucide-react';
import { useCallback, useEffect, useRef, useState } from 'react';

import { EMOTES, type PickedEmote } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { isForInterface } from '@/game/controls';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { Chat } from './chat';
import { CHAT_INPUT } from './chat-field';
import { ControlsHint } from './controls-hint';
import { EmoteWheel } from './emote-wheel';
import { Fps } from './fps';
import { AskingCount } from './friends';
import { InteractWheel } from './interact-wheel';
import { Menu } from './menu';
import type { MenuPage } from './menu-pages';
import { OfferButton } from './offer';
import { PlayerList } from './player-list';
import { RoundButton } from './round-button';

/** Where the other thumb is, on phones. */
function JumpButton({ session }: { session: Session }) {
  return (
    <div className='absolute right-0 bottom-0 screen-edges'>
      <Button
        variant='secondary'
        className='pointer-events-auto mr-3 mb-6 size-18 touch-none rounded-full bg-card/80 shadow-md active:bg-primary active:text-primary-foreground'
        aria-label='Jump'
        // As soon as it's touched, not once the finger is gone
        onPointerDown={() => session.jump()}
        onClick={({ detail }) => detail === 0 && session.jump()}
      >
        <ChevronsUp className='size-8' />
      </Button>
    </div>
  );
}

/** Takes out a lantern or a torch, whichever the player has picked. */
function LightButton({ session }: { session: Session }) {
  const on = useStore((state) => state.light);
  useEffect(() => {
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.repeat || event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        if (event.code === 'KeyT') session.setLight(!on);
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  }, [on, session]);

  return (
    <RoundButton label='Light (T)' aria-pressed={on} onClick={() => session.setLight(!on)}>
      <Flame className={on ? 'fill-primary text-primary' : undefined} />
    </RoundButton>
  );
}

export function Hud({ session }: { session: Session }) {
  const touch = useStore((state) => state.device === 'touch');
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
    <div className='pointer-events-none absolute inset-0 flex flex-col justify-between gap-4 screen-edges touch:justify-start'>
      <div className='flex items-center justify-end gap-2'>
        <PlayerList />
        <RoundButton label='Emotes (Q)' onClick={() => setWheel('emotes')}>
          <Smile />
        </RoundButton>
        <LightButton session={session} />
        <RoundButton
          label='Menu (Esc)'
          className='pointer-events-auto relative rounded-full bg-card shadow-md'
          aria-haspopup='dialog'
          onClick={({ detail, currentTarget }) => {
            opener.current = detail === 0 ? currentTarget : null;
            setMenu('list');
          }}
        >
          <MenuIcon />
          <AskingCount className='absolute -top-1 -right-1' />
        </RoundButton>
        {/* Small screens have no room for the text field, and leaving is in the menu too */}
        {touch ? (
          <RoundButton label='Chat' asChild>
            <label htmlFor={CHAT_INPUT}>
              <MessageCircle />
            </label>
          </RoundButton>
        ) : (
          <RoundButton label='Leave the camp' onClick={() => session.leave()}>
            <LogOut />
          </RoundButton>
        )}
      </div>
      {touch && menu === null && <JumpButton session={session} />}

      <Fps session={session} />

      {/* On phones there is chat in the corner, and thumbs at the bottom */}
      <div className='absolute inset-x-4 top-16 flex justify-center'>
        {reconnecting ? (
          <output className='rounded-full bg-card px-4 py-2 text-sm font-bold whitespace-nowrap shadow-md'>
            Connection lost, reconnecting...
          </output>
        ) : (
          <ControlsHint hidden={menu !== null || wheel !== null} />
        )}
      </div>

      <Chat session={session} />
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
