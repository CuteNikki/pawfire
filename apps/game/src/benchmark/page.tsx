import { ArrowLeft, Check, Copy, Download, TriangleAlert } from 'lucide-react';
import { useCallback, useEffect, useRef, useState, type ReactNode } from 'react';

import { createRandom } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { watchDevice, watchLayout } from '@/device';
import { endLoading } from '@/loading';
import { useCursor } from '@/mouse';
import { Session } from '@/session';
import { isInMenu, useStore } from '@/store';
import { Hud } from '@/ui/hud';
import { MenuPages } from '@/ui/menu-pages';
import { Place } from '@/ui/place';
import { Row, Rows } from '@/ui/rows';

import { leaveBenchmark } from './address';
import { watchLoading } from './loading';
import { findingsOf, isSlow, isUneven, textOf, type Loading, type Report } from './report';
import { runBenchmark, type Progress } from './run';
import { Stage } from './stage';
import { followTrail } from './trail';

/** When the scripts began to run, in ms. */
const STARTED = performance.now();
/** Has the animals and everything else that's up to chance be the same in every run. */
const SEED = 12;
/** How long it says so after copying, in ms. */
const COPIED = 2000;
/** What players do, which would get in the way of what's played here. */
const TOUCHES = [
  ...(['keydown', 'keyup', 'pointerdown', 'pointermove', 'pointerup', 'mousedown', 'mouseup'] as const),
  ...(['click', 'dblclick', 'wheel', 'touchstart', 'touchmove', 'contextmenu'] as const),
];
/** What the browser gave for this page before it had to start it again. */
const BEFORE = followTrail();

const QUALITY_NAMES: Record<string, string> = { low: 'Low', medium: 'Medium', high: 'High' };

/** Keeps everything the player does away from the game, except on what has this. */
const ALLOWED = 'data-benchmark';
function useQuiet(on: boolean) {
  useEffect(() => {
    if (!on) return;
    const listeners = new AbortController();
    for (const type of TOUCHES) {
      window.addEventListener(
        type,
        (event) => {
          const isOurs = event.target instanceof Element && event.target.closest(`[${ALLOWED}]`);
          // Not what a scene does itself, or shortcuts of the browser
          if (!event.isTrusted || isOurs || (event instanceof KeyboardEvent && (event.ctrlKey || event.metaKey)))
            return;
          event.stopImmediatePropagation();
        },
        { capture: true, signal: listeners.signal },
      );
    }
    return () => listeners.abort();
  }, [on]);
}

function Heading({ children }: { children: string }) {
  return <h1 className='font-display text-2xl leading-normal'>{children}</h1>;
}

function BackButton() {
  return (
    <Button variant='outline' size='lg' className='px-4 font-bold' onClick={leaveBenchmark}>
      <ArrowLeft />
      Back to the game
    </Button>
  );
}

function Before({ ready, onStart }: { ready: boolean; onStart: () => void }) {
  const unsupported = useStore((state) => state.unsupported);
  return (
    <>
      <Heading>Benchmark</Heading>
      <div className='grid gap-3 text-sm'>
        <p>
          This plays the game by itself for about three minutes: by day and at night, in all kinds of weather, and with
          up to 99 other players. Then you see how well it ran, and what slowed it down.
        </p>
        <p>Keep this tab open meanwhile, and close whatever else is busy. Plug in a laptop or a phone.</p>
        <p>There will be lightning, and the picture changes a lot.</p>
        <p className='text-muted-foreground'>The result stays on your device, unless you share it.</p>
      </div>
      {unsupported && (
        <p role='alert' className='text-sm font-semibold text-destructive'>
          This browser has no WebGL, which the game needs. Is hardware acceleration on?
        </p>
      )}
      <div className='mt-auto grid gap-2'>
        <Button size='lg' className='px-4 font-bold' disabled={!ready} onClick={onStart}>
          Start
        </Button>
        <BackButton />
      </div>
    </>
  );
}

/** What it's doing, on top of everything. */
function Running({ progress, onStop }: { progress: Progress | null; onStop: () => void }) {
  const { name, step, steps } = progress ?? { name: 'Getting ready', step: 0, steps: 1 };
  return (
    <div
      {...{ [ALLOWED]: '' }}
      className='pointer-events-auto fixed inset-x-3 bottom-3 z-60 mx-auto grid max-w-sm gap-2 rounded-xl border bg-card p-3 text-card-foreground shadow-xl'
    >
      <div className='flex items-center gap-3'>
        <div className='min-w-0 flex-1 text-sm'>
          <p className='truncate font-bold'>{name}</p>
          <p className='text-muted-foreground tabular-nums'>
            {step} of {steps}
          </p>
        </div>
        <Button variant='outline' size='sm' className='w-18 font-bold' onClick={onStop}>
          Stop
        </Button>
      </div>
      <progress
        aria-label='Benchmark'
        value={step}
        max={steps}
        className='h-1.5 w-full appearance-none overflow-hidden rounded-full bg-muted [&::-moz-progress-bar]:bg-primary [&::-webkit-progress-bar]:bg-muted [&::-webkit-progress-value]:bg-primary'
      />
    </div>
  );
}

function Frames({ fps, low, slow = false }: { fps: number; low: number; slow?: boolean }) {
  return (
    <span className='flex shrink-0 items-center gap-2 text-right tabular-nums'>
      {slow && <TriangleAlert aria-label='Not smooth' className='size-4 text-destructive' />}
      <span>
        <span className='block'>{Math.round(fps)} FPS</span>
        <span className='block text-xs text-muted-foreground'>1% low {Math.round(low)}</span>
      </span>
    </span>
  );
}

function CopyButton({ text }: { text: string }) {
  const [copied, setCopied] = useState(false);
  useEffect(() => {
    if (!copied) return;
    const timer = setTimeout(() => setCopied(false), COPIED);
    return () => clearTimeout(timer);
  }, [copied]);
  return (
    <Button
      size='lg'
      className='px-4 font-bold'
      onClick={() => {
        // Browsers only have it with https, and there's still the file
        void navigator.clipboard?.writeText(text).then(
          () => setCopied(true),
          () => {},
        );
      }}
    >
      {copied ? <Check /> : <Copy />}
      <span aria-live='polite'>{copied ? 'Copied' : 'Copy report'}</span>
    </Button>
  );
}

function save(text: string) {
  const address = URL.createObjectURL(new Blob([text], { type: 'text/plain' }));
  const link = document.createElement('a');
  Object.assign(link, { href: address, download: 'pawfire-benchmark.txt' });
  link.click();
  URL.revokeObjectURL(address);
}

function Section({ title, children }: { title: string; children: ReactNode }) {
  return <Rows title={title}>{children}</Rows>;
}

function Result({ report }: { report: Report }) {
  const { scenes, qualities, refresh, stopped } = report;
  const found = findingsOf(report);
  const text = textOf(report);
  const isWhole = !stopped && !found.length;
  return (
    <>
      <Heading>{stopped ? 'Benchmark, not finished' : 'Benchmark'}</Heading>
      {/* Scrolls, for the buttons to stay in sight */}
      <div className='@container -mr-3 grid min-h-0 flex-1 scrollbar-thin auto-rows-max gap-5 overflow-y-auto pr-3 text-sm select-text'>
        {isWhole && <p>The game runs smoothly on your device, everywhere and all the time.</p>}
        {!!found.length && (
          <ul className='grid list-disc gap-2 pl-4'>
            {found.map((one) => (
              <li key={one}>{one}</li>
            ))}
          </ul>
        )}
        {!!scenes.length && (
          <Section title='Scenes'>
            {scenes.map((scene) => (
              <Row key={scene.name} label={scene.name}>
                <Frames {...scene.played} slow={isSlow(scene, refresh) || isUneven(scene)} />
              </Row>
            ))}
          </Section>
        )}
        {!!qualities.length && (
          <Section title='Each quality, at Christmas'>
            {qualities.map(({ name, fps, low }) => (
              <Row key={name} label={QUALITY_NAMES[name] ?? name}>
                <Frames fps={fps} low={low} />
              </Row>
            ))}
          </Section>
        )}
        <p className='text-muted-foreground'>
          The report has a lot more in it, for finding out what to make faster: every slow moment, what caused it, your
          browser, your graphics card and your graphics settings.
        </p>
      </div>
      <div className='grid grid-cols-2 gap-2'>
        <CopyButton text={text} />
        <Button variant='outline' size='lg' className='px-4 font-bold' onClick={() => save(text)}>
          <Download />
          Save report
        </Button>
        <Button variant='outline' size='lg' className='px-4 font-bold' onClick={() => location.reload()}>
          Run again
        </Button>
        <Button variant='outline' size='lg' className='px-4 font-bold' onClick={leaveBenchmark}>
          Back
        </Button>
      </div>
    </>
  );
}

/** Plays the game by itself, and says how well that went. */
export function BenchmarkPage() {
  const container = useRef<HTMLDivElement>(null);
  const session = useStore((state) => state.session);
  const isPlaying = !useStore(isInMenu);
  const [ready, setReady] = useState(false);
  const [run, setRun] = useState<AbortController | null>(null);
  const [progress, setProgress] = useState<Progress | null>(null);
  const [report, setReport] = useState(BEFORE);
  const [menu, setMenu] = useState(false);
  const stage = useRef<Stage>(null);
  const loading = useRef<Promise<Loading>>(null);

  useEffect(() => {
    if (!container.current) return;
    // Nobody else is there, so nobody has to know about it
    useStore.setState({ account: null });
    Math.random = createRandom(SEED);
    const start = performance.now();
    const pretend = new Stage(useStore.getState().look);
    let created: Session;
    try {
      created = new Session(container.current, pretend.open);
    } catch (error) {
      console.error(error);
      useStore.setState({ unsupported: true });
      void endLoading();
      return;
    }
    stage.current = pretend;
    loading.current = watchLoading(STARTED, performance.now() - start, created.ready);
    useStore.setState({ session: created });
    void created.ready.finally(() => {
      if (useStore.getState().session !== created) return;
      setReady(true);
      void endLoading();
    });
    return () => {
      pretend.end();
      created.dispose();
      useStore.setState({ session: null });
    };
  }, []);

  useEffect(() => {
    const listeners = new AbortController();
    watchDevice(listeners.signal);
    watchLayout(listeners.signal);
    return () => listeners.abort();
  }, []);

  const isRunning = run !== null;
  useQuiet(isRunning);
  useCursor(true);

  const start = useCallback(() => {
    if (!session || !stage.current || !loading.current) return;
    const stop = new AbortController();
    setRun(stop);
    void runBenchmark({
      session,
      stage: stage.current,
      loading: loading.current,
      signal: stop.signal,
      onProgress: setProgress,
      onMenu: setMenu,
    }).then((done) => {
      setReport(done);
      setRun(null);
    });
  }, [session]);

  return (
    <main className='relative h-dvh touch-manipulation overflow-hidden select-none'>
      <div ref={container} className='absolute inset-0' />
      {session && isPlaying && <Hud session={session} />}
      {isRunning ? (
        <Running progress={progress} onStop={() => run.abort()} />
      ) : (
        <Place session={session}>
          {report ? <Result report={report} /> : <Before ready={ready} onStart={start} />}
        </Place>
      )}
      <MenuPages session={session} page={menu ? 'settings' : null} onPageChange={() => {}} onJoin={() => {}} />
    </main>
  );
}
