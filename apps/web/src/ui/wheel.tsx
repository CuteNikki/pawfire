import type { LucideIcon } from 'lucide-react';
import { useEffect, useRef, useState, type ReactNode } from 'react';

import { isForInterface } from '@/game/controls';
import { mouse } from '@/mouse';
import { pad } from '@/pad';
import { useMenuSound } from '@/sound/interface';
import { sounds } from '@/sound/sounds';
import { useStore } from '@/store';

export interface Slice<Id extends string> {
  id: Id;
  label: string;
  icon: LucideIcon;
  /** Stays where it is, but can't be picked. */
  disabled?: boolean;
}

const SIZE = 304;
const OUTER = SIZE / 2;
const INNER = 46;
/** How far from the middle the labels are, and the keys that do the same: at the edge, as on a clock. */
const LABELS = 96;
const KEYS = OUTER - 13;
/** Space between the slices. */
const GAP = 5;
/** Letting go of the key within this time, in ms, leaves the wheel open to click on. */
const TAP = 220;
/** How far a stick has to be pushed to point at a slice. */
const POINTED = 0.55;

const point = (angle: number, radius: number) => [Math.sin(angle) * radius, -Math.cos(angle) * radius] as const;

/** One slice of the wheel around the middle, the first one pointing up. */
function slicePath(index: number, angle: number) {
  const corner = (side: number, radius: number) =>
    point(index * angle + side * (angle / 2 - GAP / 2 / radius), radius).join(' ');
  return `M ${corner(-1, OUTER)} A ${OUTER} ${OUTER} 0 0 1 ${corner(1, OUTER)} L ${corner(1, INNER)} A ${INNER} ${INNER} 0 0 0 ${corner(-1, INNER)} Z`;
}

const screenMiddle = () => ({ x: window.innerWidth / 2, y: window.innerHeight / 2 });

interface Props<Id extends string> {
  label: string;
  slices: readonly Slice<Id>[];
  open: boolean;
  /** The key to hold, as in `KeyQ`. */
  holdKey: string;
  /** Whether that key opens it now. */
  available?: boolean;
  onOpenChange: (open: boolean) => void;
  onPick: (id: Id) => void;
  /** What is shown in the hole in the middle, and what a click there does while there's no cursor. */
  children?: ReactNode;
  onPickMiddle?: () => void;
}

/** Hold the key, point and let go. Or tap the key, or use a button that opens it, and click. */
export function Wheel<Id extends string>(props: Props<Id>) {
  const { label, slices, open, holdKey, available = true, onOpenChange, onPick, onPickMiddle, children } = props;
  const [pointed, setPointed] = useState<Id | null>(null);
  const [middle, setMiddle] = useState(screenMiddle);
  const pointer = useRef(middle);
  /** How far a mouse without a cursor went from the middle. */
  const aim = useRef({ x: 0, y: 0 });
  const pressedAt = useRef<number | null>(null);
  const angle = (Math.PI * 2) / slices.length;
  const hasKeys = useStore((state) => state.device === 'keys');

  /** The slice in a direction from the middle, if it can be picked. */
  const sliceAt = (dx: number, dy: number) => {
    const slice = slices[Math.round(Math.atan2(dx, -dy) / angle + slices.length) % slices.length];
    return !slice || slice.disabled ? null : slice.id;
  };

  const close = () => {
    pressedAt.current = null;
    setPointed(null);
    // For the next time, unless it's opened by the key
    setMiddle(screenMiddle());
    onOpenChange(false);
  };

  useMenuSound(open);

  // The mouse points at the slices instead of looking around
  useEffect(() => {
    if (!open) return;
    mouse.pointing = true;
    aim.current = { x: 0, y: 0 };
    return () => {
      mouse.pointing = false;
    };
  }, [open]);

  useEffect(() => {
    if (pointed) sounds.play('tick');
  }, [pointed]);

  useEffect(() => {
    const listeners = new AbortController();
    const { signal } = listeners;

    window.addEventListener(
      'pointermove',
      ({ clientX, clientY, movementX, movementY }) => {
        pointer.current = { x: clientX, y: clientY };
        if (!open) return;
        let [dx, dy] = [clientX - middle.x, clientY - middle.y];
        if (mouse.held) {
          // Never further than the edge, so it's a small move back from there
          [dx, dy] = [aim.current.x + movementX, aim.current.y + movementY];
          const part = Math.min(1, OUTER / Math.hypot(dx, dy));
          aim.current = { x: dx * part, y: dy * part };
        }
        setPointed(Math.hypot(dx, dy) < INNER ? null : sliceAt(dx, dy));
      },
      { signal },
    );
    window.addEventListener(
      'pointerdown',
      () => {
        // With a cursor, the buttons take care of it
        if (!open || !mouse.held) return;
        if (pointed) onPick(pointed);
        else onPickMiddle?.();
        close();
      },
      { signal },
    );
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.repeat || event.ctrlKey || event.metaKey || event.altKey) return;
        if (event.code === 'Escape' && open) {
          // It doesn't open the menu as well
          event.preventDefault();
          close();
        }
        if (event.code !== holdKey || isForInterface(event)) return;
        if (open) {
          close();
          return;
        }
        if (!available) return;
        // Around the cursor, or in the middle without one, so every slice is the same small move away
        const keepIn = (value: number, size: number) =>
          Math.min(Math.max(value, OUTER + 8), Math.max(OUTER + 8, size - OUTER - 8));
        const { x, y } = event.isTrusted && !mouse.held ? pointer.current : screenMiddle();
        setMiddle({ x: keepIn(x, window.innerWidth), y: keepIn(y, window.innerHeight) });
        pressedAt.current = event.timeStamp;
        onOpenChange(true);
      },
      { signal },
    );
    window.addEventListener(
      'keyup',
      (event) => {
        if (event.code !== holdKey || pressedAt.current === null) return;
        const tapped = event.timeStamp - pressedAt.current < TAP;
        pressedAt.current = null;
        if (pointed) onPick(pointed);
        if (pointed || !tapped) close();
      },
      { signal },
    );
    window.addEventListener('blur', close, { signal });
    return () => listeners.abort();
  });

  // With a controller, either stick points. What it pointed at last stays, as the stick springs back first.
  useEffect(() => {
    if (!open) return;
    let frame = 0;
    const point = () => {
      frame = requestAnimationFrame(point);
      const { left, right } = pad;
      const { x, y } = Math.hypot(left.x, left.y) > Math.hypot(right.x, right.y) ? left : right;
      if (Math.hypot(x, y) > POINTED) setPointed(sliceAt(x, y));
    };
    frame = requestAnimationFrame(point);
    const stop = pad.listen((button, down) => {
      if (!down) return;
      if (button === 'south' && pointed) onPick(pointed);
      if ((button === 'south' && pointed) || button === 'east' || button === 'menu') close();
    });
    return () => {
      cancelAnimationFrame(frame);
      stop();
    };
  });

  if (!open) return null;

  return (
    <div
      data-pad='wheel'
      className='pointer-events-auto absolute inset-0 touch-none'
      onPointerDown={(event) => {
        if (event.target === event.currentTarget) close();
      }}
    >
      <fieldset
        aria-label={label}
        className='absolute -translate-1/2 animate-pop'
        style={{ left: middle.x, top: middle.y, width: SIZE, height: SIZE }}
      >
        <svg viewBox={`${-OUTER} ${-OUTER} ${SIZE} ${SIZE}`} className='absolute inset-0 drop-shadow-lg' aria-hidden>
          {slices.map(({ id }, i) => (
            <path
              key={id}
              d={slicePath(i, angle)}
              className={`transition-[fill] duration-100 ${id === pointed ? 'fill-primary' : 'fill-card/95'}`}
            />
          ))}
        </svg>
        {slices.map(({ id, label, icon: Icon, disabled }, i) => {
          const [x, y] = point(i * angle, LABELS);
          const [keyX, keyY] = point(i * angle, KEYS - LABELS);
          return (
            <button
              key={id}
              type='button'
              disabled={disabled}
              aria-keyshortcuts={String(i + 1)}
              className={`absolute flex size-16 -translate-1/2 cursor-pointer flex-col items-center justify-center gap-1 rounded-full text-sm leading-tight font-bold outline-none focus-visible:ring-3 focus-visible:ring-ring disabled:pointer-events-none disabled:opacity-40 ${id === pointed ? 'text-primary-foreground' : ''}`}
              style={{ left: OUTER + x, top: OUTER + y }}
              onClick={() => {
                onPick(id);
                close();
              }}
            >
              <Icon className='size-6 shrink-0' aria-hidden />
              {label}
              {hasKeys && (
                <kbd
                  aria-hidden
                  className={`absolute top-1/2 left-1/2 rounded-sm border px-1 font-sans text-xs ${id === pointed ? 'border-primary-foreground/50' : 'border-input bg-muted text-muted-foreground'}`}
                  style={{ transform: `translate(-50%, -50%) translate(${keyX}px, ${keyY}px)` }}
                >
                  {i + 1}
                </kbd>
              )}
            </button>
          );
        })}
        {children && (
          <div
            // Without a cursor there's nothing to hover over it
            data-aimed={(mouse.held && pointed === null) || undefined}
            className='group pointer-events-none absolute inset-0 flex items-center justify-center'
          >
            {children}
          </div>
        )}
      </fieldset>
    </div>
  );
}
