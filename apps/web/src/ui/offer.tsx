import { useEffect } from 'react';
import { createPortal } from 'react-dom';

import { Button } from '@/components/ui/button';
import { isForInterface } from '@/game/controls';
import type { Offer } from '@/game/game';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { Key } from './key';

const LABELS: Record<Offer['kind'], string> = {
  takeFloatie: 'Take a floatie',
  returnFloatie: 'Hang it back up',
  cast: 'Fish here',
  reel: 'Reel in',
  hooked: 'Reel in!',
  letGo: 'Let it go',
  throwBack: 'Throw it back',
};

/** What there is to do right here, shown where it is. */
export function OfferButton({ session }: { session: Session }) {
  const offer = useStore((state) => state.offer);

  useEffect(() => {
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.repeat || event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        if (event.code === 'KeyF') session.takeOffer();
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  }, [session]);

  if (!offer) return null;
  return createPortal(
    <Button
      key={offer.kind}
      variant='secondary'
      className='pointer-events-auto animate-pop rounded-full bg-card shadow-md'
      onClick={() => session.takeOffer()}
    >
      <span className='pointer-coarse:hidden'>
        <Key>F</Key>
      </span>
      {LABELS[offer.kind]}
    </Button>,
    offer.slot,
  );
}
