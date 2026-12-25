import { useEffect } from 'react';
import { createPortal } from 'react-dom';

import { GAME_NAMES } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { isForInterface } from '@/game/controls';
import type { Offer } from '@/game/game';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { ActionKey } from './key';

const LABELS: Record<Exclude<Offer['kind'], 'play'>, string> = {
  takeFloatie: 'Take a floatie',
  returnFloatie: 'Hang it back up',
  cast: 'Fish here',
  reel: 'Reel in',
  hooked: 'Reel in!',
  letGo: 'Let it go',
  throwBack: 'Throw it back',
  kindle: 'Light the fire',
  cook: 'Cook something',
  cookCatch: 'Cook it',
  takeOff: 'Take it off',
  takeOffDone: 'Just right!',
  takeOffBurning: 'It burns!',
  eat: 'Eat it',
};

/** Which game it is, and who's waiting there. Nobody yet means that any of them can be played. */
function playLabel(seat: Offer['seat'], other: string | undefined) {
  if (!seat?.other) return 'Play a game';
  const game = GAME_NAMES[seat.game].toLowerCase();
  return other ? `Play ${game} with ${other}` : `Play ${game}`;
}

/** What there is to do right here, shown where it is. */
export function OfferButton({ session, onWheel }: { session: Session; onWheel: (wheel: 'cook' | 'games') => void }) {
  const offer = useStore((state) => state.offer);
  const other = useStore(({ players }) => players[offer?.seat?.other ?? '']?.name);
  /** Its wheel takes care of the key itself. */
  const wheel = offer?.kind === 'cook' ? 'cook' : offer?.kind === 'play' && !offer.seat?.other ? 'games' : null;

  useEffect(() => {
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.repeat || event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        if (event.code === 'KeyF' && !wheel) session.takeOffer();
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  }, [wheel, session]);

  if (!offer) return null;
  return createPortal(
    <Button
      key={offer.kind}
      variant='secondary'
      className='pointer-events-auto animate-pop rounded-full bg-card shadow-md'
      onClick={() => (wheel ? onWheel(wheel) : session.takeOffer())}
    >
      <ActionKey name='F' button='west' />
      {offer.kind === 'play' ? playLabel(offer.seat, other) : LABELS[offer.kind]}
    </Button>,
    offer.slot,
  );
}
