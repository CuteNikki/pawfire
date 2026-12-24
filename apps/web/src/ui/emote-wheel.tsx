import { Armchair, BedSingle, Hand, Laugh, Music, PartyPopper, X, type LucideIcon } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';

import { EMOTES, isLasting, isLying, type Emote, type PickedEmote } from '@campfire/shared';
import { isForInterface } from '@/game/controls';

const LOOKS: Record<PickedEmote, { label: string; icon: LucideIcon }> = {
  wave: { label: 'Wave', icon: Hand },
  cheer: { label: 'Cheer', icon: PartyPopper },
  laugh: { label: 'Laugh', icon: Laugh },
  dance: { label: 'Dance', icon: Music },
  sit: { label: 'Sit', icon: Armchair },
  lie: { label: 'Lie down', icon: BedSingle },
};

/** What picking an emote does instead, for someone who's sitting, lying or dancing. */
function labelNow(emote: PickedEmote, current: Emote | null) {
  if (emote === 'lie' && isLying(current)) return 'Roll over';
  if (emote === 'sit' && isLying(current)) return 'Sit up';
  if (emote === 'sit' && current === 'sit') return 'Stand up';
  return null;
}

const SIZE = 288;
const OUTER = SIZE / 2;
const INNER = 46;
/** Space between the slices. */
const GAP = 5;
const SLICE = (Math.PI * 2) / EMOTES.length;
/** Letting go of the key within this time, in ms, leaves the wheel open to click on. */
const TAP = 220;

const point = (angle: number, radius: number) => [Math.sin(angle) * radius, -Math.cos(angle) * radius] as const;

/** One slice of the wheel around the middle, the first one pointing up. */
function slicePath(index: number) {
  const corner = (side: number, radius: number) =>
    point(index * SLICE + side * (SLICE / 2 - GAP / 2 / radius), radius).join(' ');
  return `M ${corner(-1, OUTER)} A ${OUTER} ${OUTER} 0 0 1 ${corner(1, OUTER)} L ${corner(1, INNER)} A ${INNER} ${INNER} 0 0 0 ${corner(-1, INNER)} Z`;
}

const screenMiddle = () => ({ x: window.innerWidth / 2, y: window.innerHeight / 2 });

interface Props {
  open: boolean;
  /** What the player is doing already, which can be ended here. */
  current: Emote | null;
  onOpenChange: (open: boolean) => void;
  onPick: (emote: PickedEmote) => void;
  onStop: () => void;
}

/** Hold Q, point and let go. Or tap Q, or use the button, and click. */
export function EmoteWheel({ open, current, onOpenChange, onPick, onStop }: Props) {
  const [pointed, setPointed] = useState<PickedEmote | null>(null);
  const [middle, setMiddle] = useState(screenMiddle);
  const pointer = useRef(middle);
  const pressedAt = useRef<number | null>(null);

  useEffect(() => {
    const listeners = new AbortController();
    const { signal } = listeners;
    const close = () => {
      pressedAt.current = null;
      setPointed(null);
      onOpenChange(false);
    };

    window.addEventListener(
      'pointermove',
      ({ clientX, clientY }) => {
        pointer.current = { x: clientX, y: clientY };
        if (!open) return;
        const [dx, dy] = [clientX - middle.x, clientY - middle.y];
        const slice = Math.round(Math.atan2(dx, -dy) / SLICE + EMOTES.length) % EMOTES.length;
        setPointed(Math.hypot(dx, dy) < INNER ? null : (EMOTES[slice] ?? null));
      },
      { signal },
    );
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.repeat || event.ctrlKey || event.metaKey || event.altKey) return;
        if (event.code === 'Escape' && open) close();
        if (event.code !== 'KeyQ' || isForInterface(event)) return;
        if (open) {
          close();
          return;
        }
        // Around the pointer, so every emote is the same small move away
        const keepIn = (value: number, size: number) =>
          Math.min(Math.max(value, OUTER + 8), Math.max(OUTER + 8, size - OUTER - 8));
        setMiddle({
          x: keepIn(pointer.current.x, window.innerWidth),
          y: keepIn(pointer.current.y, window.innerHeight),
        });
        pressedAt.current = event.timeStamp;
        onOpenChange(true);
      },
      { signal },
    );
    window.addEventListener(
      'keyup',
      (event) => {
        if (event.code !== 'KeyQ' || pressedAt.current === null) return;
        const tapped = event.timeStamp - pressedAt.current < TAP;
        pressedAt.current = null;
        if (pointed) onPick(pointed);
        if (pointed || !tapped) close();
      },
      { signal },
    );
    window.addEventListener('blur', close, { signal });
    return () => listeners.abort();
  }, [open, pointed, middle, onOpenChange, onPick]);

  if (!open) return null;

  return (
    <div
      className='pointer-events-auto absolute inset-0 touch-none'
      onPointerDown={(event) => {
        if (event.target === event.currentTarget) onOpenChange(false);
      }}
    >
      <fieldset
        aria-label='Emotes'
        className='absolute -translate-1/2 animate-pop'
        style={{ left: middle.x, top: middle.y, width: SIZE, height: SIZE }}
      >
        <svg viewBox={`${-OUTER} ${-OUTER} ${SIZE} ${SIZE}`} className='absolute inset-0 drop-shadow-lg' aria-hidden>
          {EMOTES.map((emote, i) => (
            <path
              key={emote}
              d={slicePath(i)}
              className={`transition-[fill] duration-100 ${emote === pointed ? 'fill-primary' : 'fill-card/95'}`}
            />
          ))}
        </svg>
        {EMOTES.map((emote, i) => {
          const { label, icon: Icon } = LOOKS[emote];
          const [x, y] = point(i * SLICE, (OUTER + INNER) / 2);
          return (
            <button
              key={emote}
              type='button'
              aria-keyshortcuts={String(i + 1)}
              className={`absolute flex size-18 -translate-1/2 cursor-pointer flex-col items-center justify-center gap-1 rounded-full text-sm font-bold outline-none focus-visible:ring-3 focus-visible:ring-ring ${emote === pointed ? 'text-primary-foreground' : ''}`}
              style={{ left: OUTER + x, top: OUTER + y }}
              onClick={() => {
                onPick(emote);
                setPointed(null);
                onOpenChange(false);
              }}
            >
              <span className='relative' aria-hidden>
                <Icon className='size-6' />
                {/* The key that does the same without the wheel */}
                <kbd
                  className={`absolute -top-1 left-full ml-1 rounded-sm border px-1 font-sans text-xs pointer-coarse:hidden ${emote === pointed ? 'border-primary-foreground/50' : 'border-input bg-muted text-muted-foreground'}`}
                >
                  {i + 1}
                </kbd>
              </span>
              {labelNow(emote, current) ?? label}
            </button>
          );
        })}
        {isLasting(current) && (
          <button
            type='button'
            aria-label='Stop'
            className='absolute top-1/2 left-1/2 flex size-14 -translate-1/2 cursor-pointer items-center justify-center rounded-full bg-card shadow-lg outline-none hover:bg-primary hover:text-primary-foreground focus-visible:ring-3 focus-visible:ring-ring'
            onClick={() => {
              onStop();
              onOpenChange(false);
            }}
          >
            <X className='size-6' aria-hidden />
          </button>
        )}
      </fieldset>
    </div>
  );
}
