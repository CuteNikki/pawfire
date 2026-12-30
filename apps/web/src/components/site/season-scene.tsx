'use client';

import { cn } from 'cn';
import { useEffect, useRef, useState, type ComponentProps, type CSSProperties, type ReactNode } from 'react';

import { fallInStep } from '@/lib/in-step';
import { newest } from '@/lib/pictures';
import { SEASON_NAMES, SEASONS, type Season } from '@/lib/seasons';
import { useTime, type Time } from '@/lib/use-time';

import { Film } from './film';
import { Hills } from './hills';

const file = (season: Season, time: Time, shape: 'wide' | 'tall') => `/pictures/hero-${season}-${time}-${shape}`;

const FILLS = 'absolute inset-0 size-full object-cover object-bottom';

/** Two crops of one place, which next/image has no way to choose between. */
function Picture({ season, time, className, ...props }: ComponentProps<'img'> & { season: Season; time: Time }) {
  return (
    <picture className={className}>
      <source media='(max-aspect-ratio: 4 / 5)' srcSet={newest(`${file(season, time, 'tall')}.webp`)} />
      <img
        src={newest(`${file(season, time, 'wide')}.webp`)}
        alt=''
        fetchPriority='high'
        className={FILLS}
        {...props}
      />
    </picture>
  );
}

/** The camp in one season, by day or by night. */
function Place({
  season,
  time,
  isFirst,
  onCovered,
}: {
  season: Season;
  /** Null for whichever the page is, which its styles know before anything else does. */
  time: Time | null;
  isFirst: boolean;
  onCovered: () => void;
}) {
  const [isReady, setReady] = useState(isFirst);
  const box = useRef<HTMLDivElement>(null);
  const picture = useRef<HTMLImageElement>(null);

  // Everyone does the same in all of the films, so this one goes on where the one below it is
  useEffect(() => {
    const stop = new AbortController();
    const film = box.current?.querySelector('video');
    const films = box.current?.parentElement?.querySelectorAll('video') ?? [];
    const lead = [...films].find((one) => one !== film && !one.paused);
    const waits = [picture.current?.decode(), film && lead && fallInStep(film, lead, stop)];
    void Promise.allSettled(waits).then(() => !stop.signal.aborted && setReady(true));
    return () => stop.abort();
  }, []);

  return (
    <div
      ref={box}
      className={cn('absolute inset-0', isReady ? !isFirst && 'animate-[appear_0.9s_ease-in-out]' : 'invisible')}
      onAnimationEnd={({ target, currentTarget }) => target === currentTarget && onCovered()}
    >
      {time ? (
        <Picture ref={picture} season={season} time={time} />
      ) : (
        // One of them is hidden, and isn't loaded then
        <>
          <Picture season={season} time='day' loading='lazy' className='dark:hidden' />
          <Picture season={season} time='night' loading='lazy' className='not-dark:hidden' />
        </>
      )}
      {time && (
        <Film
          wide={file(season, time, 'wide')}
          tall={file(season, time, 'tall')}
          className={cn(FILLS, isFirst && 'transition-opacity duration-600 ease-out')}
        />
      )}
      {/* Northern lights are bright: a bit of night right behind the words, and nowhere else */}
      {season === 'winter' && time !== 'day' && (
        <div
          className={cn(
            'absolute inset-0 bg-radial-[36rem_17rem_at_50%_27%] from-night-deep/60 via-night-deep/42 via-55% to-transparent tall:from-night-deep/42 tall:via-night-deep/30',
            !time && 'not-dark:hidden',
          )}
        />
      )}
    </div>
  );
}

/** Which season it is, with a mark that slides to it. */
function SeasonPicker({ season, onChange }: { season: Season; onChange: (season: Season) => void }) {
  const box = useRef<HTMLFieldSetElement>(null);
  const [mark, setMark] = useState<CSSProperties>();

  useEffect(() => {
    if (!box.current) return;
    const fields = box.current;
    const observer = new ResizeObserver(() => {
      const label = fields.querySelector<HTMLElement>(`[data-value='${season}']`);
      if (label) setMark({ width: label.offsetWidth, translate: `${label.offsetLeft}px 0` });
    });
    observer.observe(fields);
    return () => observer.disconnect();
  }, [season]);

  return (
    <fieldset
      ref={box}
      className='absolute bottom-2.5 left-1/2 z-10 flex -translate-x-1/2 rounded-full bg-background p-1.25 text-foreground shadow-float tall:bottom-[calc(var(--hills)+0.75rem)]'
    >
      <legend className='sr-only'>Season</legend>
      {mark && (
        <span
          aria-hidden
          style={mark}
          className='absolute inset-y-1.25 left-0 rounded-full bg-foreground transition-[translate,width] duration-450 ease-settle'
        />
      )}
      {SEASONS.map((one) => (
        <label key={one} data-value={one} className='relative cursor-pointer rounded-full'>
          <input
            type='radio'
            name='season'
            value={one}
            checked={one === season}
            onChange={() => onChange(one)}
            className='peer sr-only'
          />
          <span
            className={cn(
              'block rounded-full px-4.5 py-2 font-bold transition-[color] duration-300 ease-out peer-checked:text-background max-xs:px-2.5',
              // Before it's known where the mark goes
              !mark && 'peer-checked:bg-foreground',
            )}
          >
            {SEASON_NAMES[one]}
          </span>
        </label>
      ))}
    </fieldset>
  );
}

/** The camp behind the words, in the season someone picks, and as dark as the page. */
export function SeasonScene({ initial, children }: { initial: Season; children: ReactNode }) {
  const [season, setSeason] = useState(initial);
  const time = useTime();
  const [shownTime, setShownTime] = useState(time);
  /** From the bottom up: a new one fades in on top of the last one, so nothing shines through. */
  const [places, setPlaces] = useState([{ season: initial, time, key: 0 }]);

  const show = (next: Season, at: Time | null) =>
    setPlaces((before) => [...before, { season: next, time: at, key: (before.at(-1)?.key ?? 0) + 1 }]);
  const pick = (next: Season) => {
    setSeason(next);
    show(next, time);
  };
  if (time !== shownTime) {
    setShownTime(time);
    // The first one is there already, and only learns what it is
    if (shownTime) show(season, time);
    else setPlaces((before) => before.map((place) => ({ ...place, time })));
  }

  return (
    <section
      data-sky
      className='relative z-1 h-svh max-h-[62.5vw] min-h-160 bg-(--sky-behind) text-center text-sky transition-colors duration-900 ease-in-out tall:max-h-[200vw]'
    >
      {/* The camp falls behind while scrolling, but never out of here */}
      <div aria-hidden className='absolute inset-0 -z-1 overflow-clip'>
        <div className='falls-behind absolute inset-x-0 top-[min(0rem,-1*var(--rise))] bottom-(--rise) overflow-clip'>
          {places.map(({ season: one, time: at, key }) => (
            <Place
              key={key}
              season={one}
              time={at}
              isFirst={key === 0}
              onCovered={() => setPlaces((now) => now.filter((place) => place.key >= key))}
            />
          ))}
        </div>
      </div>
      {children}
      <SeasonPicker season={season} onChange={pick} />
      <Hills className='h-(--hills)' />
    </section>
  );
}
