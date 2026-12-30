'use client';

import { cn } from 'cn';
import { useEffect, useRef, useState, type ComponentProps } from 'react';

import { newest } from '@/lib/pictures';
import { useCalm, useMedia } from '@/lib/use-media';
import { MIDDLE, useSeen } from '@/lib/use-seen';

interface Props extends ComponentProps<'video'> {
  /** Where it is, without the end of its name: there are two of each, `.av1.mp4` and `.mp4`. */
  wide: string;
  /** For screens that are higher than wide. */
  tall?: string;
  isPlaying?: boolean;
}

/** Whether a browser can play the smaller kind of films. */
const playsAv1 = (film: HTMLVideoElement) => film.canPlayType('video/mp4; codecs="av01.0.12M.08"') === 'probably';

/** Waits with the picture, too. React's types don't know yet that films can. */
const LAZY = { loading: 'lazy' };

/** A film without sound, which only plays in the middle of the screen, and never for those who want less motion. */
export function Film({ wide, tall, isPlaying = true, className, ...props }: Props) {
  const film = useRef<HTMLVideoElement>(null);
  const isNear = useSeen(film, '50% 0px');
  const isInMiddle = useSeen(film, MIDDLE);
  const isCalm = useCalm();
  const isTall = useMedia('(max-aspect-ratio: 4 / 5)');
  const [hasStarted, setStarted] = useState(false);
  const name = (isTall && tall) || wide;
  const isWanted = Boolean(isNear) && isPlaying && !isCalm;
  const plays = isWanted && Boolean(isInMiddle);

  useEffect(() => {
    const element = film.current;
    if (!element || !isWanted) return;
    const file = newest(`${name}${playsAv1(element) ? '.av1' : ''}.mp4`);
    // Only its beginning is loaded until it plays
    if (element.getAttribute('src') !== file) element.src = file;
    if (!plays) return;
    // It isn't allowed to while saving battery: then its picture stays
    element.play().catch(() => {});
    // Also when someone leaves the page, which would go on playing it unseen
    return () => element.pause();
  }, [isWanted, plays, name]);

  return (
    <video
      ref={film}
      muted
      loop
      playsInline
      preload='metadata'
      className={cn(!props.poster && !hasStarted && 'opacity-0', className)}
      onPlaying={() => setStarted(true)}
      {...LAZY}
      {...props}
    />
  );
}
