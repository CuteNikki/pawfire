'use client';

import { cn } from 'cn';

import { useMedia } from '@/lib/use-media';
import { useTime } from '@/lib/use-time';

import { Film } from './film';

interface Props {
  name: string;
  /** Whether phones have one of their own. */
  hasNarrow?: boolean;
  hasSmall?: boolean;
  onlyInMiddle?: boolean;
  className?: string;
}

/** A place of the game, moving, on top of its picture. */
export function SceneFilm({ name, hasNarrow, hasSmall, onlyInMiddle, className }: Props) {
  const time = useTime();
  const isNarrow = useMedia('(max-width: 40rem)');
  // Until it's known how dark the page is, the picture is all there is
  return (
    time && (
      <Film
        key={time}
        aria-hidden
        wide={`/pictures/${name}-${time}${hasNarrow && isNarrow ? '-narrow' : ''}`}
        hasSmall={hasSmall}
        onlyInMiddle={onlyInMiddle}
        className={cn('transition-opacity duration-600 ease-out', className)}
      />
    )
  );
}
