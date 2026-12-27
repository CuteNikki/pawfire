import { ArrowLeft, type LucideIcon } from 'lucide-react';
import { Fragment, useEffect, useLayoutEffect, useRef, useState, type ReactNode } from 'react';

import { isForInterface } from '@/game/controls';
import { codeOf, type Action } from '@/keys';
import { mouse } from '@/mouse';
import { pad } from '@/pad';
import { useMenuSound } from '@/sound/interface';
import { sounds } from '@/sound/sounds';
import { useStore } from '@/store';

import { closerFor, INNER, type Box } from './wheel-layout';

interface Look {
  label: string;
  icon: LucideIcon;
  /** Stays where it is, but can't be picked. */
  disabled?: boolean;
}
export interface Slice<Id extends string> extends Look {
  id: Id;
}
/** Similar things, which get the wheel to themselves once it's picked. */
export interface Group<Id extends string> extends Look {
  id: `group ${string}`;
  slices: readonly Slice<Id>[];
}
export type Entry<Id extends string> = Slice<Id> | Group<Id>;

/** Nobody needs a wheel for a single slice. */
export const groupOf = <Id extends string>(
  look: Look & Pick<Group<Id>, 'id'>,
  slices: readonly Slice<Id>[],
): readonly Entry<Id>[] => (slices.length > 1 ? [{ ...look, slices }] : slices);

const SIZE = 304;
const OUTER = SIZE / 2;
/** How far from the middle the labels are, and the keys that do the same: at the edge, as on a clock. */
const LABELS = 96;
const KEYS = OUTER - 13;
/** Space between the slices. */
const GAP = 5;
/** Around the outside of a group, as there's more that way. */
const RIM = { radius: OUTER + 4, width: 3 };
/** How long a mouse without a cursor is ignored after a click into a group, in ms, as the hand may still be moving. */
const SETTLE = 160;
/** Letting go of the key this soon after the wheel or a group opened, in ms, leaves it open to click on. */
const TAP = 220;
/** The buttons of a mouse. */
const LEFT = 0;
const RIGHT = 2;
/** How far a stick has to be pushed to point at a slice. */
const POINTED = 0.55;

const point = (angle: number, radius: number) => [Math.sin(angle) * radius, -Math.cos(angle) * radius] as const;

/** One slice of the wheel around the middle, the first one pointing up. */
function slicePath(index: number, angle: number) {
  const corner = (side: number, radius: number) =>
    point(index * angle + side * (angle / 2 - GAP / 2 / radius), radius).join(' ');
  return `M ${corner(-1, OUTER)} A ${OUTER} ${OUTER} 0 0 1 ${corner(1, OUTER)} L ${corner(1, INNER)} A ${INNER} ${INNER} 0 0 0 ${corner(-1, INNER)} Z`;
}

/** The line around the outside of one slice. */
function rimPath(index: number, angle: number) {
  const corner = (side: number) =>
    point(index * angle + side * (angle / 2 - (GAP / 2 + RIM.width) / RIM.radius), RIM.radius).join(' ');
  return `M ${corner(-1)} A ${RIM.radius} ${RIM.radius} 0 0 1 ${corner(1)}`;
}

const screenMiddle = () => ({ x: window.innerWidth / 2, y: window.innerHeight / 2 });

interface Props<Id extends string> {
  label: string;
  slices: readonly Entry<Id>[];
  open: boolean;
  /** What the key to hold is for. */
  holdKey: Action;
  /** Whether that key opens it now. */
  available?: boolean;
  onOpenChange: (open: boolean) => void;
  onPick: (id: Id) => void;
  /** What is shown in the hole in the middle, and what a click there does while there's no cursor. */
  children?: ReactNode;
  onPickMiddle?: () => void;
}

/**
 * Hold the key, point and let go. Or tap the key, or use a button that opens it, and click. Or press the numbers.
 * Letting go counts as a left click, so that a group stays open after it. With nothing pointed at, it closes the wheel, and
 * so does a right click.
 */
export function Wheel<Id extends string>(props: Props<Id>) {
  const { label, open, holdKey, available = true, onOpenChange, onPick, onPickMiddle, children } = props;
  const [groupId, setGroupId] = useState<string | null>(null);
  const group = props.slices.find((entry): entry is Group<Id> => entry.id === groupId && 'slices' in entry);
  const slices: readonly Entry<Id>[] = group?.slices ?? props.slices;
  const [pointed, setPointed] = useState<string | null>(null);
  const [middle, setMiddle] = useState(screenMiddle);
  const pointer = useRef(middle);
  /** How far a mouse without a cursor went from the middle. */
  const aim = useRef({ x: 0, y: 0 });
  const pressedAt = useRef<number | null>(null);
  const settledAt = useRef(0);
  const angle = (Math.PI * 2) / slices.length;
  const holdCode = useStore((state) => state.settings.keys[holdKey]);

  /** The slice in a direction from the middle, if it can be picked. */
  const sliceAt = (dx: number, dy: number) => {
    const slice = slices[Math.round(Math.atan2(dx, -dy) / angle + slices.length) % slices.length];
    return !slice || slice.disabled ? null : slice;
  };

  /** Into a group, or back out of it. */
  const show = (id: string | null) => {
    setGroupId(id);
    setPointed(null);
    aim.current = { x: 0, y: 0 };
    settledAt.current = performance.now() + SETTLE;
    if (pressedAt.current !== null) pressedAt.current = performance.now();
  };

  const close = () => {
    pressedAt.current = null;
    show(null);
    // For the next time, unless it's opened by the key
    setMiddle(screenMiddle());
    onOpenChange(false);
  };

  const pick = (entry: Entry<Id> | undefined) => {
    if (!entry || entry.disabled) return;
    if ('slices' in entry) {
      show(entry.id);
      return;
    }
    onPick(entry.id);
    close();
  };
  const pickPointed = () => pick(slices.find(({ id }) => id === pointed));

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
      (event) => {
        const { clientX, clientY, movementX, movementY } = event;
        pointer.current = { x: clientX, y: clientY };
        if (!open) return;
        let [dx, dy] = [clientX - middle.x, clientY - middle.y];
        if (mouse.held) {
          // Never further than the edge, so it's a small move back from there
          [dx, dy] = [aim.current.x + movementX, aim.current.y + movementY];
          const part = Math.min(1, OUTER / Math.hypot(dx, dy));
          aim.current = { x: dx * part, y: dy * part };
        }
        if (mouse.held && event.timeStamp < settledAt.current) {
          aim.current = { x: 0, y: 0 };
          return;
        }
        setPointed(Math.hypot(dx, dy) < INNER ? null : (sliceAt(dx, dy)?.id ?? null));
      },
      { signal },
    );
    window.addEventListener(
      'pointerdown',
      (event) => {
        if (!open) return;
        if (event.button === RIGHT) {
          close();
          return;
        }
        // With a cursor, the buttons take care of it
        if (event.button !== LEFT || !mouse.held) return;
        if (pointed) pickPointed();
        else if (group) show(null);
        else {
          onPickMiddle?.();
          close();
        }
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
          if (group) show(null);
          else close();
        }
        if (isForInterface(event)) return;
        const slice = open ? slices[Number(/^Digit(\d)$/.exec(event.code)?.[1]) - 1] : undefined;
        if (slice) {
          // Or the number would end up in what opens next, such as a whisper
          event.preventDefault();
          // The key can go now, and it stays open for the next number
          pressedAt.current = null;
          pick(slice);
        }
        if (codeOf(event) !== holdCode) return;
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
        if (codeOf(event) !== holdCode || pressedAt.current === null) return;
        const tapped = event.timeStamp - pressedAt.current < TAP;
        pressedAt.current = null;
        if (pointed) pickPointed();
        else if (!tapped) close();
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
      const { walk, look } = pad;
      const { x, y } = Math.hypot(walk.x, walk.y) > Math.hypot(look.x, look.y) ? walk : look;
      if (Math.hypot(x, y) > POINTED) setPointed(sliceAt(x, y)?.id ?? null);
    };
    frame = requestAnimationFrame(point);
    const stop = pad.listen((button, down) => {
      if (!down) return;
      if (button === 'south') pickPointed();
      else if (button === 'east' && group) show(null);
      else if (button === 'east' || button === 'menu') close();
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
        if (event.button === LEFT && event.target === event.currentTarget) close();
      }}
      onContextMenu={(event) => event.preventDefault()}
    >
      <fieldset
        // Every wheel pops up by itself
        key={group?.id}
        aria-label={group?.label ?? label}
        className='absolute -translate-1/2 animate-pop'
        style={{ left: middle.x, top: middle.y, width: SIZE, height: SIZE }}
      >
        <svg
          viewBox={`${-OUTER} ${-OUTER} ${SIZE} ${SIZE}`}
          className='absolute inset-0 overflow-visible drop-shadow-lg'
          aria-hidden
        >
          {slices.map((slice, i) => (
            <Fragment key={slice.id}>
              <path
                d={slicePath(i, angle)}
                className={`transition-[fill] duration-100 ${slice.id === pointed ? 'fill-primary' : 'fill-card/95'}`}
              />
              {'slices' in slice && (
                <path
                  d={rimPath(i, angle)}
                  strokeWidth={RIM.width}
                  strokeLinecap='round'
                  className={`fill-none transition-[stroke] duration-100 ${slice.id === pointed ? 'stroke-primary' : 'stroke-card/95'}`}
                />
              )}
            </Fragment>
          ))}
        </svg>
        {slices.map((slice, i) => (
          <SliceButton
            key={slice.id}
            slice={slice}
            index={i}
            angle={i * angle}
            isPointed={slice.id === pointed}
            onPick={() => pick(slice)}
          />
        ))}
        {(group || children) && (
          <div
            // Without a cursor there's nothing to hover over it
            data-aimed={(mouse.held && pointed === null) || undefined}
            className='group pointer-events-none absolute inset-0 flex items-center justify-center'
          >
            {group ? <WheelButton label='Back' icon={ArrowLeft} onClick={() => show(null)} /> : children}
          </div>
        )}
      </fieldset>
    </div>
  );
}

interface SliceProps {
  slice: Entry<string>;
  index: number;
  angle: number;
  isPointed: boolean;
  onPick: () => void;
}

/** What's on a slice, and the key that does the same. */
function SliceButton({ slice, index, angle, isPointed, onPick }: SliceProps) {
  const { label, icon: Icon, disabled } = slice;
  const hasKeys = useStore((state) => state.device === 'keys');
  const words = useRef<HTMLSpanElement>(null);
  const key = useRef<HTMLElement>(null);
  /** How far a long name is towards the middle, away from the key. */
  const [closer, setCloser] = useState(0);

  useLayoutEffect(() => {
    const wheel = words.current?.closest('fieldset')?.getBoundingClientRect();
    if (!words.current || !key.current || !wheel) return;
    // It may still be popping up
    const scale = wheel.width / SIZE;
    const way = point(angle, 1);
    const boxOf = ({ left, top, right, bottom }: DOMRect, moved = 0): Box => ({
      left: (left - wheel.left) / scale - OUTER + way[0] * moved,
      top: (top - wheel.top) / scale - OUTER + way[1] * moved,
      right: (right - wheel.left) / scale - OUTER + way[0] * moved,
      bottom: (bottom - wheel.top) / scale - OUTER + way[1] * moved,
    });
    const lines = [...words.current.getClientRects()].map((line) => boxOf(line, closer));
    setCloser(closerFor(lines, boxOf(key.current.getBoundingClientRect()), way));
  }, [label, angle, hasKeys, closer]);

  const [x, y] = point(angle, LABELS - closer);
  const [keyX, keyY] = point(angle, KEYS - LABELS + closer);
  return (
    <button
      type='button'
      disabled={disabled}
      aria-keyshortcuts={String(index + 1)}
      aria-haspopup={'slices' in slice || undefined}
      className={`absolute flex size-16 -translate-1/2 cursor-pointer flex-col items-center justify-center gap-1 rounded-full text-sm leading-tight font-bold outline-none focus-visible:ring-3 focus-visible:ring-ring disabled:pointer-events-none disabled:opacity-40 ${isPointed ? 'text-primary-foreground' : ''}`}
      style={{ left: OUTER + x, top: OUTER + y }}
      onClick={onPick}
    >
      <Icon className='size-6 shrink-0' aria-hidden />
      <span>
        <span ref={words}>{label}</span>
      </span>
      {hasKeys && (
        <kbd
          ref={key}
          aria-hidden
          className={`absolute top-1/2 left-1/2 rounded-sm border px-1 font-sans text-xs ${isPointed ? 'border-primary-foreground/50' : 'border-input bg-muted text-muted-foreground'}`}
          style={{ transform: `translate(-50%, -50%) translate(${keyX}px, ${keyY}px)` }}
        >
          {index + 1}
        </kbd>
      )}
    </button>
  );
}

/** A button in the hole in the middle. */
export function WheelButton({ label, icon: Icon, onClick }: Omit<Look, 'disabled'> & { onClick: () => void }) {
  return (
    <button
      type='button'
      aria-label={label}
      className='pointer-events-auto flex size-14 cursor-pointer items-center justify-center rounded-full bg-card shadow-lg outline-none group-data-aimed:bg-primary group-data-aimed:text-primary-foreground hover:bg-primary hover:text-primary-foreground focus-visible:ring-3 focus-visible:ring-ring'
      onClick={onClick}
    >
      <Icon className='size-6' aria-hidden />
    </button>
  );
}
