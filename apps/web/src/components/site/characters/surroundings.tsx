'use client';

import { cn } from 'cn';
import { useState } from 'react';

import { rems } from '@/lib/pictures';
import type { Place } from '@/lib/places';

import { Scene } from '../media/scene';
import { SceneFilm } from '../media/scene-film';

/** Whoever stands there is at the bottom, however high it is. */
const FILLS = 'absolute inset-0 size-full object-cover object-bottom';

/** A place from the game behind someone. Another one fades in on top of the last one, once its picture is there. */
export function Surroundings({ place }: { place: Place }) {
  const [{ last, now, hasLoaded }, setPlaces] = useState<{ last: Place | null; now: Place; hasLoaded: boolean }>({
    last: null,
    now: place,
    hasLoaded: true,
  });
  if (now !== place) {
    const seen = hasLoaded ? now : last;
    // Back to the one that's still there
    setPlaces(
      seen === place ? { last: null, now: place, hasLoaded: true } : { last: seen, now: place, hasLoaded: false },
    );
  }

  return [last, now].map(
    (one) =>
      one && (
        <div
          key={one}
          aria-hidden
          className={cn(
            'absolute inset-0 -z-1 transition-opacity duration-500 ease-out',
            one === now && !hasLoaded && 'opacity-0',
          )}
          onTransitionEnd={({ target, currentTarget }) => {
            if (target === currentTarget) setPlaces((all) => (all.hasLoaded ? { ...all, last: null } : all));
          }}
        >
          <Scene
            name={`place-${one}`}
            alt=''
            sizes={rems(40)}
            className={FILLS}
            onLoad={() => setPlaces((all) => (all.now === one ? { ...all, hasLoaded: true } : all))}
          />
          <SceneFilm name={`place-${one}`} onlyInMiddle className={FILLS} />
        </div>
      ),
  );
}
