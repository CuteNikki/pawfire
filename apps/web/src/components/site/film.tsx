'use client';

import { cn } from 'cn';
import { useEffect, useRef, useState, type ComponentProps } from 'react';

import { useCalm, useMedia } from '@/lib/use-media';
import { useSeen } from '@/lib/use-seen';

interface Props extends ComponentProps<'video'> {
  wide: string;
  /** For screens that are higher than wide. */
  tall?: string;
  isPlaying?: boolean;
}

/** A film without sound, which only plays while it's seen, and never for those who want less motion. */
export function Film({ wide, tall, isPlaying = true, className, ...props }: Props) {
  const film = useRef<HTMLVideoElement>(null);
  const isSeen = useSeen(film);
  const isCalm = useCalm();
  const isTall = useMedia('(max-aspect-ratio: 4 / 5)');
  const [hasStarted, setStarted] = useState(false);
  const file = (isTall && tall) || wide;
  const plays = Boolean(isSeen) && isPlaying && !isCalm;

  useEffect(() => {
    const element = film.current;
    if (!element) return;
    if (!plays) {
      element.pause();
      return;
    }
    // Only loaded once it's needed
    if (element.getAttribute('src') !== file) element.src = file;
    // It isn't allowed to while saving battery: then its picture stays
    element.play().catch(() => {});
  }, [plays, file]);

  return (
    <video
      ref={film}
      muted
      loop
      playsInline
      preload='none'
      className={cn(!props.poster && !hasStarted && 'opacity-0', className)}
      onPlaying={() => setStarted(true)}
      {...props}
    />
  );
}
