'use client';

import { cn } from 'cn';

import { useMedia } from '@/lib/use-media';
import { useTime } from '@/lib/use-time';

import { Film } from './film';

/** One of the places the pages begin with, moving, on top of its picture. */
export function SceneFilm({ name, className }: { name: string; className?: string }) {
  const time = useTime();
  const isNarrow = useMedia('(max-width: 40rem)');
  // Until it's known how dark the page is, the picture is all there is
  return (
    time && (
      <Film
        key={time}
        aria-hidden
        wide={`/pictures/page-${name}-${time}${isNarrow ? '-narrow' : ''}`}
        className={cn('transition-opacity duration-600 ease-out', className)}
      />
    )
  );
}
