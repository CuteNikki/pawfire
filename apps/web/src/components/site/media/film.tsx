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
  /** Whether there's a smaller one of `wide`, with `-small` in its name. */
  hasSmall?: boolean;
  isPlaying?: boolean;
  /** Whether it starts anywhere in between, and not only at its beginning. */
  jumps?: boolean;
  /** For one of several on a page. Others play while anything of them is seen. */
  onlyInMiddle?: boolean;
}

/** How wide the smaller ones are. */
const SMALL = 1280;
/** Nobody sees more than two points to a pixel in something that moves, or a film that's this little too small. */
const [SHARPEST, STRETCH] = [2, 1.1];
/** Whether the smaller one fills its place, which cuts off what sticks out of it. */
function fitsSmall({ clientWidth, clientHeight }: HTMLVideoElement) {
  const across = Math.max(clientWidth, (clientHeight * 16) / 9);
  return across * Math.min(devicePixelRatio, SHARPEST) <= SMALL * STRETCH;
}
/** Whether a browser can play the kind of films that takes half as much to load. */
const playsAv1 = (film: HTMLVideoElement) => film.canPlayType('video/mp4; codecs="av01.0.12M.08"') === 'probably';
/**
 * In those, Safari shows nothing new after a jump until the next picture that doesn't build on others, which can take five seconds. Its
 * `currentTime` goes on meanwhile. All browsers on iPhones do that.
 */
const freezesAfterJumps = () => navigator.vendor.startsWith('Apple');

/** Waits with the picture, too. React's types don't know yet that films can. */
const LAZY = { loading: 'lazy' };

/** A film without sound, which only plays while it's seen, and never for those who want less motion. */
export function Film({ wide, tall, hasSmall, jumps, isPlaying = true, onlyInMiddle, className, ...props }: Props) {
  const film = useRef<HTMLVideoElement>(null);
  const isNear = useSeen(film, '50% 0px');
  const isSeen = useSeen(film, onlyInMiddle ? MIDDLE : '0px');
  const isCalm = useCalm();
  const isTall = useMedia('(max-aspect-ratio: 4 / 5)');
  const [hasStarted, setStarted] = useState(false);
  const name = (isTall && tall) || wide;
  const isWanted = Boolean(isNear) && isPlaying && !isCalm;
  const plays = isWanted && Boolean(isSeen);

  useEffect(() => {
    const element = film.current;
    if (!element || !isWanted) return;
    const size = hasSmall && fitsSmall(element) ? '-small' : '';
    const isSmallest = playsAv1(element) && !(jumps && freezesAfterJumps());
    const file = newest(`${name}${size}${isSmallest ? '.av1' : ''}.mp4`);
    // Only its beginning is loaded until it plays
    if (element.getAttribute('src') !== file) element.src = file;
    if (!plays) return;
    // It isn't allowed to while saving battery: then its picture stays
    element.play().catch(() => {});
    // Also when someone leaves the page, which would go on playing it unseen
    return () => element.pause();
  }, [isWanted, plays, name, hasSmall, jumps]);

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
