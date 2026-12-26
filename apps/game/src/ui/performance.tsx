import { cn } from 'cn';
import { useEffect, useRef, useState, type ReactNode } from 'react';

import { cardName } from '@/game/card-clock';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { CORNER } from './key';

/** How often the numbers, the line of frames and the way to the server are looked at, in ms. */
const EVERY = { numbers: 500, graph: 100, delay: 2000 };
/** How far back the line of frames goes, in ms. */
const SPAN = 5000;
/** How high a frame is that takes as long as they do on average, and from when on one stands out, in parts of the whole height. */
const USUAL = 0.25;
const SLOW = 2;
/** How wide a bar is, in pixels of the screen. */
const BAR = 2;

const short = new Intl.NumberFormat('en', { notation: 'compact', maximumFractionDigits: 1 });
const MEGABYTE = 1024 ** 2;
/** Tenths only matter for short ones, and long ones have no room for them. */
const inMs = (time: number) => `${time.toFixed(time < 100 ? 1 : 0)} ms`;

function useEvery(ms: number, on: boolean, run: () => void) {
  const latest = useRef(run);
  useEffect(() => {
    latest.current = run;
  });
  useEffect(() => {
    if (!on) return;
    latest.current();
    const timer = setInterval(() => latest.current(), ms);
    return () => clearInterval(timer);
  }, [ms, on]);
}

function useFps(session: Session, on: boolean) {
  const [fps, setFps] = useState(0);
  useEvery(EVERY.numbers, on, () => setFps(session.performance.frames.fps(performance.now())));
  return fps;
}

/** How many frames there are in a second, in the corner of the button for the menu: phones have no other room for it. */
export function CornerFps({ session }: { session: Session }) {
  const isShown = useStore(({ settings, device }) => settings.performance === 'fps' && device === 'touch');
  const fps = useFps(session, isShown);
  return isShown && <span className={CORNER}>{fps} FPS</span>;
}

/** How long each of the last frames took. Those that stand out are what stutters. */
function Graph({ session }: { session: Session }) {
  const canvas = useRef<HTMLCanvasElement>(null);

  useEvery(EVERY.graph, true, () => {
    const context = canvas.current?.getContext('2d');
    if (!canvas.current || !context) return;
    const { clientWidth, clientHeight } = canvas.current;
    const [width, height] = [clientWidth, clientHeight].map((size) => Math.round(size * devicePixelRatio)) as [
      number,
      number,
    ];
    // That clears it as well
    Object.assign(canvas.current, { width, height });
    const { frames } = session.performance;
    const now = performance.now();
    const bars = frames.worst(now, SPAN, Math.floor(clientWidth / BAR));
    const usual = 1000 / Math.max(1, frames.fps(now));
    const styles = getComputedStyle(canvas.current);
    const colors = { usual: styles.getPropertyValue('--input'), slow: styles.getPropertyValue('--primary') };
    const bar = width / bars.length;
    bars.forEach((time, i) => {
      const high = Math.min(1, (time / usual) * USUAL) * height;
      context.fillStyle = time > usual * SLOW ? colors.slow : colors.usual;
      context.fillRect(i * bar, height - high, bar, high);
    });
  });

  return <canvas ref={canvas} className='h-8 w-full rounded-sm bg-muted' />;
}

const Row = ({ label, children }: { label: string; children: ReactNode }) => (
  <div className='flex justify-between gap-2 whitespace-nowrap'>
    <dt className='text-muted-foreground'>{label}</dt>
    <dd className='font-bold tabular-nums'>{children}</dd>
  </div>
);

function Details({ session }: { session: Session }) {
  const read = () => {
    const { frames, card, drawn } = session.performance;
    return { ...frames.read(performance.now()), ...drawn, cardTime: card.time, delay: session.delay };
  };
  const [now, setNow] = useState(read);
  const [{ canTell, name }] = useState(() => {
    const { card } = session.performance;
    return { canTell: card.canTell, name: cardName(card.gl) };
  });
  useEvery(EVERY.numbers, true, () => setNow(read()));
  useEvery(EVERY.delay, true, () => session.measureDelay());
  useEffect(() => {
    session.performance.card.setOn(true);
    return () => session.performance.card.setOn(false);
  }, [session]);

  return (
    <>
      <p className='flex items-baseline justify-between gap-2 font-bold tabular-nums'>
        <span className='text-sm'>{now.fps} FPS</span>
        <span className='text-muted-foreground'>1% low: {now.low || '-'}</span>
      </p>
      <Graph session={session} />
      <dl className='grid gap-x-4 small:grid-cols-2'>
        <Row label='Slowest'>{now.slowest ? inMs(now.slowest) : '-'}</Row>
        <Row label='Game'>{inMs(now.work)}</Row>
        <Row label='Drawing'>{inMs(now.drawing)}</Row>
        {canTell && <Row label='GPU'>{now.cardTime === null ? '-' : inMs(now.cardTime)}</Row>}
        <Row label='Ping'>{now.delay === null ? '-' : `${Math.round(now.delay)} ms`}</Row>
        <Row label='Triangles'>{short.format(now.triangles)}</Row>
        <Row label='Draw calls'>{now.calls}</Row>
        <Row label='VRAM'>~{Math.round(now.memory / MEGABYTE)} MB</Row>
        <Row label='Pixels'>
          {now.width}x{now.height}
        </Row>
      </dl>
      <p className='truncate text-muted-foreground'>{name}</p>
    </>
  );
}

/** How well the game runs, for those who want to know. On phones it has a place between the buttons and the chat. */
export function Performance({ session }: { session: Session }) {
  const shown = useStore((state) => state.settings.performance);
  const touch = useStore((state) => state.device === 'touch');
  const hasParty = useStore((state) => state.party !== null);
  const fps = useFps(session, shown === 'fps' && !touch);

  if (shown === 'off' || (shown === 'fps' && touch)) return null;
  const place = 'absolute top-16 left-3 sm:top-4 sm:left-4';
  if (shown === 'fps') {
    return (
      <p
        className={cn(
          place,
          'flex h-9 items-center rounded-full bg-card px-3 text-sm font-bold tabular-nums shadow-md',
        )}
      >
        {fps} FPS
      </p>
    );
  }
  return (
    <section
      aria-label='Performance'
      className={cn(
        'grid w-52 gap-1.5 rounded-xl bg-card/90 px-3.5 py-2.5 text-xs text-card-foreground shadow-md small:w-64',
        // Sideways, there's room next to the buttons
        touch ? 'shrink-0 group-has-[#chat-input:focus]/hud:hidden small:landscape:-mt-13' : place,
        touch && hasParty && 'max-sm:mr-16 max-sm:w-auto max-sm:max-w-64',
      )}
    >
      <Details session={session} />
    </section>
  );
}
