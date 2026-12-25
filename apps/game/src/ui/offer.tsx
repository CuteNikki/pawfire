import { useEffect } from 'react';
import { createPortal } from 'react-dom';

import { Button } from '@/components/ui/button';
import { isForInterface } from '@/game/controls';
import type { Offer } from '@/game/game';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { ActionKey } from './key';

const LABELS: Record<Offer['kind'], string> = {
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

/** What there is to do right here, shown where it is. */
export function OfferButton({ session, onCook }: { session: Session; onCook: () => void }) {
  const offer = useStore((state) => state.offer);
  /** Its wheel takes care of the key itself. */
  const hasWheel = offer?.kind === 'cook';

  useEffect(() => {
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.repeat || event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        if (event.code === 'KeyF' && !hasWheel) session.takeOffer();
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  }, [hasWheel, session]);

  if (!offer) return null;
  return createPortal(
    <Button
      key={offer.kind}
      variant='secondary'
      className='pointer-events-auto animate-pop rounded-full bg-card shadow-md'
      onClick={() => (hasWheel ? onCook() : session.takeOffer())}
    >
      <ActionKey name='F' button='west' />
      {LABELS[offer.kind]}
    </Button>,
    offer.slot,
  );
}
