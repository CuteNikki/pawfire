import { Hand, Heart, type LucideIcon } from 'lucide-react';
import { useEffect } from 'react';
import { createPortal } from 'react-dom';

import type { Touch } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { isForInterface } from '@/game/controls';
import { useStore } from '@/store';

import { Key } from './key';

const BUTTONS: { touch: Touch; label: string; code: string; icon: LucideIcon }[] = [
  { touch: 'pat', label: 'Pat', code: 'KeyE', icon: Hand },
  { touch: 'hug', label: 'Hug', code: 'KeyR', icon: Heart },
];

/** Above the name of whoever is close enough to pat or hug. */
export function TouchButtons({ onTouch }: { onTouch: (touch: Touch) => void }) {
  const neighbor = useStore((state) => state.neighbor);
  const name = useStore(({ players }) => (neighbor ? players[neighbor.id]?.name : undefined));

  useEffect(() => {
    if (!name) return;
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.repeat || event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        const button = BUTTONS.find(({ code }) => code === event.code);
        if (button) onTouch(button.touch);
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  }, [name, onTouch]);

  if (!neighbor || !name) return null;

  return createPortal(
    <div className='pointer-events-auto flex animate-pop gap-1'>
      {BUTTONS.map(({ touch, label, code, icon: Icon }) => {
        // Someone is waiting for it
        const wanted = touch === 'hug' && neighbor.open;
        return (
          <Button
            key={touch}
            variant={wanted ? 'default' : 'secondary'}
            className={`rounded-full shadow-md ${wanted ? '' : 'bg-card'}`}
            aria-label={`${label} ${name}`}
            onClick={() => onTouch(touch)}
          >
            <span className='text-foreground pointer-coarse:hidden'>
              <Key>{code.slice(-1)}</Key>
            </span>
            <Icon className='hidden pointer-coarse:block' aria-hidden />
            {label}
          </Button>
        );
      })}
    </div>,
    neighbor.slot,
  );
}
