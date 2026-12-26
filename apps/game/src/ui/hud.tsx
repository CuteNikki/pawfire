import { ChevronsUp, Flame, Menu as MenuIcon, MessageCircle, Smile, Snowflake } from 'lucide-react';
import { useCallback, useEffect, useState, type ReactNode } from 'react';

import type { DanceMove, PickedEmote } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { isForInterface } from '@/game/controls';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { AskingDialog } from './asking';
import { Chat } from './chat';
import { CHAT_INPUT } from './chat-field';
import { ControlsHint } from './controls-hint';
import { CookWheel } from './cook-wheel';
import { EmoteWheel } from './emote-wheel';
import { Fps } from './fps';
import { AskingCount } from './friends';
import { GameWheel } from './game-wheel';
import { Ghost } from './ghost';
import { InteractWheel } from './interact-wheel';
import { Menu } from './menu';
import type { MenuPage } from './menu-pages';
import { OfferButton } from './offer';
import { PartyList } from './party-list';
import { PlayerList } from './player-list';
import { RoundButton } from './round-button';
import { SnowHint } from './snow-hint';
import { TablePanel } from './table';
import { TalkButton } from './talk-button';

/** What the number keys do without the wheel, from 1 on. */
const QUICK_EMOTES: readonly PickedEmote[] = ['wave', 'cheer', 'laugh', 'dance', 'sit', 'lie'];

/** The corner where the thumb is that doesn't walk, on phones. */
function ThumbCorner({ children }: { children: ReactNode }) {
  const walkSide = useStore((state) => state.settings.walkSide);
  return (
    <div className={`absolute bottom-0 screen-edges ${walkSide === 'left' ? 'right-0' : 'left-0'}`}>{children}</div>
  );
}

function JumpButton({ session }: { session: Session }) {
  return (
    <ThumbCorner>
      <Button
        variant='secondary'
        className='pointer-events-auto mx-3 mb-6 size-18 touch-none rounded-full bg-card/80 shadow-md active:bg-primary active:text-primary-foreground'
        aria-label='Jump'
        // As soon as it's touched, not once the finger is gone
        onPointerDown={() => session.jump()}
        onClick={({ detail }) => detail === 0 && session.jump()}
      >
        <ChevronsUp className='size-8' />
      </Button>
    </ThumbCorner>
  );
}

/** Makes a snowball and throws it. On phones there's a button for it, wherever there's snow. */
function SnowButton({ session, touch }: { session: Session; touch: boolean }) {
  const isThere = useStore(({ snowball }) => snowball !== null);
  useEffect(() => {
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.repeat || event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        if (event.code === 'KeyX') session.snowball();
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  }, [session]);

  if (!touch) return null;
  return (
    <ThumbCorner>
      <Button
        variant='secondary'
        className={`pointer-events-auto mx-5 mb-26 size-14 touch-none rounded-full bg-card/80 shadow-md transition-[opacity,visibility] active:bg-primary active:text-primary-foreground ${isThere ? '' : 'invisible opacity-0'}`}
        aria-label='Snowball'
        onPointerDown={() => session.snowball()}
        onClick={({ detail }) => detail === 0 && session.snowball()}
      >
        <Snowflake className='size-6' />
      </Button>
    </ThumbCorner>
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
  const isAtTable = useStore((state) => state.board !== null);
  const reconnecting = useStore((state) => state.phase === 'reconnecting');
  const [wheel, setWheel] = useState<'emotes' | 'interact' | 'cook' | 'games' | null>(null);
  const [menu, setMenu] = useState<MenuPage | null>(null);
  const openEmotes = useCallback((open: boolean) => setWheel(open ? 'emotes' : null), []);
  const openInteract = useCallback((open: boolean) => setWheel(open ? 'interact' : null), []);
  const openGames = useCallback((open: boolean) => setWheel(open ? 'games' : null), []);
  const openCook = useCallback((open: boolean) => setWheel(open ? 'cook' : null), []);
  const pick = useCallback((emote: PickedEmote, move?: DanceMove) => session.emote(emote, move), [session]);

  const stop = useCallback(() => session.stopEmote(), [session]);

  // The number keys are a shortcut past the wheels, unless they pick from one
  useEffect(() => {
    if (wheel) return;
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.repeat || event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        const emote = QUICK_EMOTES[Number(/^Digit(\d)$/.exec(event.code)?.[1]) - 1];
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
      <div className='relative flex items-center justify-end gap-2'>
        <div className='absolute top-full right-0 flex flex-col items-end gap-2 pt-2'>
          {/* Small phones have no room for it in the row */}
          {touch && <TalkButton session={session} kind='party' />}
          <PartyList session={session} />
        </div>
        <div className='relative'>
          <PlayerList session={session} />
          {!touch && <AskingCount className='absolute -top-1 -right-1' />}
        </div>
        {!touch && <TalkButton session={session} kind='party' />}
        <TalkButton session={session} kind='near' />
        <LightButton session={session} />
        {/* Everyone else has keys for these, and a mouse that looks around instead of clicking */}
        {touch && (
          <>
            <RoundButton label='Emotes' onClick={() => setWheel('emotes')}>
              <Smile />
            </RoundButton>
            <RoundButton label='Chat' asChild>
              <label htmlFor={CHAT_INPUT}>
                <MessageCircle />
              </label>
            </RoundButton>
            <RoundButton
              label='Menu'
              className='pointer-events-auto relative rounded-full bg-card shadow-md'
              aria-haspopup='dialog'
              onClick={() => setMenu('list')}
            >
              <MenuIcon />
              <AskingCount className='absolute -top-1 -right-1' />
            </RoundButton>
          </>
        )}
      </div>
      {touch && menu === null && !isAtTable && <JumpButton session={session} />}
      <TablePanel session={session} hidden={menu !== null || wheel !== null} onGames={() => setWheel('games')} />
      {menu === null && <SnowButton session={session} touch={touch} />}
      <SnowHint hidden={menu !== null || wheel !== null} />

      <Fps session={session} />

      {/* On phones there is chat in the corner, and thumbs at the bottom */}
      <div className='absolute inset-x-4 top-16 flex flex-col items-center gap-2'>
        {!touch && <Ghost session={session} />}
        {reconnecting ? (
          <output className='rounded-full bg-card px-4 py-2 text-sm font-bold whitespace-nowrap shadow-md'>
            Connection lost, reconnecting...
          </output>
        ) : (
          <ControlsHint hidden={menu !== null || wheel !== null} />
        )}
      </div>

      {/* Above the chat, which is at the top there */}
      {touch && <Ghost session={session} />}
      <Chat session={session} />
      <EmoteWheel
        open={wheel === 'emotes'}
        current={session.currentEmote}
        onOpenChange={openEmotes}
        onPick={pick}
        onStop={stop}
      />
      <Menu session={session} page={menu} busy={wheel !== null} onPageChange={setMenu} />
      <OfferButton session={session} onWheel={setWheel} />
      <GameWheel session={session} open={wheel === 'games'} onOpenChange={openGames} />
      <CookWheel session={session} open={wheel === 'cook'} onOpenChange={openCook} />
      <InteractWheel session={session} open={wheel === 'interact'} onOpenChange={openInteract} />
      <AskingDialog />
    </div>
  );
}
