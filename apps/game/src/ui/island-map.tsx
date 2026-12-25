import { cn } from 'cn';
import { useEffect, useRef, useState, type ReactNode } from 'react';

import type { LandSeed } from '@campfire/shared';
import { MAP_WIDTH, mapOf, nameOf } from '@/map/maps';

/** An island from above. The one from before stays until the next one is drawn. */
export function IslandMap({
  island: { size, seed },
  compares = false,
  className,
  children,
}: {
  island: LandSeed;
  /** Drawn in the same scale as those of other sizes. */
  compares?: boolean;
  className?: string;
  /** On top of it. */
  children?: ReactNode;
}) {
  const canvas = useRef<HTMLCanvasElement>(null);
  const [shown, setShown] = useState<string | null>(null);
  const wanted = nameOf({ island: { size, seed }, compares });

  useEffect(() => {
    let isWanted = true;
    const mapped = { island: { size, seed }, compares };
    void mapOf(mapped).then((picture) => {
      if (!isWanted) return;
      canvas.current?.getContext('2d')?.drawImage(picture, 0, 0);
      setShown(nameOf(mapped));
    });
    return () => {
      isWanted = false;
    };
  }, [size, seed, compares]);

  return (
    <figure
      aria-label='The island from above'
      className={cn('relative aspect-square overflow-hidden rounded-lg bg-muted', className)}
    >
      <canvas
        ref={canvas}
        width={MAP_WIDTH}
        height={MAP_WIDTH}
        className={cn('size-full transition-opacity', shown !== wanted && 'animate-pulse opacity-60')}
      />
      {children}
    </figure>
  );
}
