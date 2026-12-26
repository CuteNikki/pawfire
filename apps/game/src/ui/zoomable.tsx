import { cn } from 'cn';
import { Minus, Plus } from 'lucide-react';
import { useEffect, useEffectEvent, useRef, useState, type ReactNode } from 'react';

import { Button } from '@/components/ui/button';
import { between, centered, moved, WHOLE, ZOOM, zoomed, type View } from '@/map/view';

/** How much closer a button brings it, and how much a step of the wheel does for each pixel it would scroll. */
const STEP = 2;
const WHEEL = { most: 120, each: 0.003 };
/** A line that a wheel scrolls, in pixels. */
const LINE = 40;
/** How far an arrow key moves it, in parts of the window. */
const ARROW = 0.25;
const ARROWS: Partial<Record<string, readonly [x: number, y: number]>> = {
  ArrowLeft: [1, 0],
  ArrowRight: [-1, 0],
  ArrowUp: [0, 1],
  ArrowDown: [0, -1],
};
/** How fast it gets to where it's going: the larger, the faster. */
const PACE = 14;
/** What's too little to see, for it to arrive. */
const CLOSE = 0.0005;
/** From here on a more detailed picture is worth it. */
const DETAILED = 1.3;

const wantsCalm = matchMedia('(prefers-reduced-motion: reduce)');
const isAt = (a: View, b: View) =>
  Math.abs(a.zoom - b.zoom) < CLOSE && Math.abs(a.x - b.x) < CLOSE && Math.abs(a.y - b.y) < CLOSE;

interface Props {
  className?: string;
  /** What the buttons get closer to from far away, in parts of the map. */
  focus: () => { x: number; y: number };
  /** The map, as large as what it's in. `detailed` while someone is closer. */
  children: (detailed: boolean) => ReactNode;
}

/** A map to look at more closely: with the wheel and the mouse, two fingers and one, buttons, or keys. */
export function Zoomable({ className, focus, children }: Props) {
  const frame = useRef<HTMLDivElement>(null);
  const map = useRef<HTMLDivElement>(null);
  const shown = useRef(WHOLE);
  const wanted = useRef(WHOLE);
  const pointers = useRef(new Map<number, { x: number; y: number }>());
  const [zoom, setZoom] = useState(WHOLE.zoom);
  const [detailed, setDetailed] = useState(false);

  const show = (view: View) => {
    shown.current = view;
    // Larger instead of scaled, for the names on it to keep their size
    if (map.current) {
      const { style } = map.current;
      style.width = style.height = `${view.zoom * 100}%`;
      style.left = `${view.x * 100}%`;
      style.top = `${view.y * 100}%`;
    }
  };
  /** Right away for what's under a finger, or on the way there. */
  const go = (view: View, now = false) => {
    wanted.current = view;
    if (now || wantsCalm.matches) show(view);
    setZoom(view.zoom);
    setDetailed(view.zoom > DETAILED);
  };
  const step = (times: number) => {
    const { current: view } = wanted;
    const isWhole = view.zoom === ZOOM.least;
    go(isWhole && times > 1 ? centered(view.zoom * times, focus()) : zoomed(view, times, { x: 0.5, y: 0.5 }));
  };

  const animate = useEffectEvent((seconds: number) => {
    const { current: to } = wanted;
    if (shown.current === to) return;
    const next = between(shown.current, to, 1 - Math.exp(-PACE * seconds));
    show(isAt(next, to) ? to : next);
  });
  useEffect(() => {
    let before = performance.now();
    let request = requestAnimationFrame(function next(now) {
      request = requestAnimationFrame(next);
      animate((now - before) / 1000);
      before = now;
    });
    return () => cancelAnimationFrame(request);
  }, []);

  const turnWheel = useEffectEvent((event: WheelEvent) => {
    event.preventDefault();
    const { left, top, width, height } = (event.currentTarget as HTMLElement).getBoundingClientRect();
    const pixels = event.deltaY * (event.deltaMode === WheelEvent.DOM_DELTA_LINE ? LINE : 1);
    const times = Math.exp(-Math.max(-WHEEL.most, Math.min(WHEEL.most, pixels)) * WHEEL.each);
    go(zoomed(wanted.current, times, { x: (event.clientX - left) / width, y: (event.clientY - top) / height }));
  });
  const press = useEffectEvent((event: KeyboardEvent) => {
    if (event.ctrlKey || event.metaKey || event.altKey) return;
    const way = ARROWS[event.key];
    if (way) go(moved(wanted.current, { x: way[0] * ARROW, y: way[1] * ARROW }));
    else if (event.key === '+' || event.key === '=') step(STEP);
    else if (event.key === '-') step(1 / STEP);
    else return;
    event.preventDefault();
  });
  useEffect(() => {
    const listeners = new AbortController();
    const { signal } = listeners;
    // React's own can't keep the page from scrolling
    frame.current?.addEventListener('wheel', (event) => turnWheel(event), { signal, passive: false });
    window.addEventListener('keydown', (event) => press(event), { signal });
    return () => listeners.abort();
  }, []);

  /** Where the fingers are together, and how far apart, in parts of the window. */
  const grip = () => {
    const { width = 1, height = 1, left = 0, top = 0 } = frame.current?.getBoundingClientRect() ?? {};
    const spots = [...pointers.current.values()].map(({ x, y }) => ({ x: (x - left) / width, y: (y - top) / height }));
    const [a = { x: 0, y: 0 }, b = a] = spots;
    return { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2, apart: Math.hypot(a.x - b.x, a.y - b.y) };
  };
  const lift = ({ pointerId }: { pointerId: number }) => pointers.current.delete(pointerId);

  return (
    <div className={cn('relative overflow-hidden rounded-lg', className)}>
      <div
        ref={frame}
        className={cn('size-full touch-none select-none', zoom > ZOOM.least && 'cursor-grab active:cursor-grabbing')}
        onPointerDown={({ pointerId, clientX, clientY, currentTarget, button }) => {
          if (button !== 0 || pointers.current.size === 2) return;
          currentTarget.setPointerCapture(pointerId);
          pointers.current.set(pointerId, { x: clientX, y: clientY });
          // It stops where it's held
          wanted.current = shown.current;
        }}
        onPointerMove={({ pointerId, clientX, clientY }) => {
          if (!pointers.current.has(pointerId)) return;
          const before = grip();
          pointers.current.set(pointerId, { x: clientX, y: clientY });
          const after = grip();
          const grown = before.apart && after.apart ? after.apart / before.apart : 1;
          go(moved(zoomed(shown.current, grown, before), { x: after.x - before.x, y: after.y - before.y }), true);
        }}
        onPointerUp={lift}
        onPointerCancel={lift}
        onLostPointerCapture={lift}
      >
        <div ref={map} className='absolute top-0 left-0 size-full'>
          {children(detailed)}
        </div>
      </div>
      <div className='absolute right-2 bottom-2 z-30 grid gap-1.5'>
        <Button
          variant='secondary'
          size='icon'
          className='rounded-full bg-card shadow-md disabled:opacity-100 disabled:[&_svg]:opacity-40'
          aria-label='Closer'
          title='Closer'
          disabled={zoom >= ZOOM.most}
          onClick={() => step(STEP)}
        >
          <Plus />
        </Button>
        <Button
          variant='secondary'
          size='icon'
          className='rounded-full bg-card shadow-md disabled:opacity-100 disabled:[&_svg]:opacity-40'
          aria-label='Further away'
          title='Further away'
          disabled={zoom <= ZOOM.least}
          onClick={() => step(1 / STEP)}
        >
          <Minus />
        </Button>
      </div>
    </div>
  );
}
