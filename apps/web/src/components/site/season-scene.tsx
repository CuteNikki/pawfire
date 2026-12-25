'use client';

import { cn } from 'cn';
import { useEffect, useRef, useState, type CSSProperties, type ReactNode } from 'react';

import { SEASON_NAMES, SEASONS, type Season } from '@/lib/seasons';

import { Film } from './film';

const file = (season: Season, shape: 'wide' | 'tall', kind: 'webp' | 'mp4') =>
  `/pictures/hero-${season}-${shape}.${kind}`;

const FILLS = 'absolute inset-0 size-full object-cover object-bottom';

/** The camp in one season. */
function Place({
  season,
  isFirst,
  isOnTop,
  onCovered,
}: {
  season: Season;
  isFirst: boolean;
  isOnTop: boolean;
  onCovered: () => void;
}) {
  const [isReady, setReady] = useState(isFirst);
  const picture = useRef<HTMLImageElement>(null);

  useEffect(() => {
    let isThere = true;
    const show = () => isThere && setReady(true);
    picture.current?.decode().then(show, show);
    return () => {
      isThere = false;
    };
  }, []);

  return (
    <div
      className={cn('absolute inset-0', isReady ? !isFirst && 'animate-[appear_0.9s_ease-in-out]' : 'invisible')}
      onAnimationEnd={({ target, currentTarget }) => target === currentTarget && onCovered()}
    >
      <picture>
        <source media='(max-aspect-ratio: 4 / 5)' srcSet={file(season, 'tall', 'webp')} />
        {/* Two crops of one place, which next/image has no way to choose between */}
        <img ref={picture} src={file(season, 'wide', 'webp')} alt='' fetchPriority='high' className={FILLS} />
      </picture>
      <Film
        wide={file(season, 'wide', 'mp4')}
        tall={file(season, 'tall', 'mp4')}
        isPlaying={isReady && isOnTop}
        className={cn(FILLS, 'transition-opacity duration-600 ease-out')}
      />
      {/* Northern lights are bright: a bit of night behind the words */}
      {season === 'fall' && (
        <div className='absolute inset-0 bg-linear-to-b from-night-deep/62 from-38% to-transparent to-62%' />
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
      <span
        aria-hidden
        style={mark}
        className={cn(
          'absolute inset-y-1.25 left-0 rounded-full bg-foreground',
          mark && 'transition-[translate,width] duration-450 ease-settle',
        )}
      />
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
              'block px-4.5 py-2 font-bold transition-colors duration-300 ease-out peer-checked:text-background max-xs:px-2.5',
              // Before it's known where the mark goes
              !mark && 'rounded-full peer-checked:bg-foreground',
            )}
          >
            {SEASON_NAMES[one]}
          </span>
        </label>
      ))}
    </fieldset>
  );
}

/** The camp behind the words, in the season someone picks. */
export function SeasonScene({ initial, children }: { initial: Season; children: ReactNode }) {
  const [season, setSeason] = useState(initial);
  /** From the bottom up: a new one fades in on top of the last one, so nothing shines through. */
  const [places, setPlaces] = useState([{ season: initial, key: 0 }]);

  const pick = (next: Season) => {
    setSeason(next);
    setPlaces((before) => [...before, { season: next, key: (before.at(-1)?.key ?? 0) + 1 }]);
  };

  return (
    <section
      id='top'
      data-season={season}
      className='relative z-1 h-svh max-h-[62.5vw] min-h-160 bg-[#dcb9a4] text-center text-sky transition-colors duration-900 ease-in-out tall:max-h-[200vw]'
    >
      {/* The camp falls behind while scrolling, but never out of here */}
      <div aria-hidden className='absolute inset-0 -z-1 overflow-clip'>
        <div className='falls-behind absolute inset-x-0 top-[min(0rem,-1*var(--rise))] bottom-(--rise) overflow-clip'>
          {places.map(({ season: one, key }, index) => (
            <Place
              key={key}
              season={one}
              isFirst={key === 0}
              isOnTop={index === places.length - 1}
              onCovered={() => setPlaces((now) => now.filter((place) => place.key >= key))}
            />
          ))}
        </div>
      </div>
      {children}
      <SeasonPicker season={season} onChange={pick} />
      <svg
        viewBox='0 0 1440 150'
        preserveAspectRatio='none'
        aria-hidden
        className='absolute inset-x-0 -bottom-px h-(--hills) w-full fill-background'
      >
        <path d='M0 62C210 14 420 20 690 62s520 44 750-14v102H0Z' opacity='0.45' />
        <path d='M0 92c260-44 500-34 760-4s470 22 680-18v80H0Z' />
      </svg>
    </section>
  );
}
