import { cn } from 'cn';
import { useEffect, useRef, useState, type ReactNode } from 'react';

import type { LandSeed } from '@campfire/shared';
import { mapOf, nameOf } from '@/map/maps';

/** An island from above. The one from before stays until the next one is drawn, or the same one with more detail. */
export function IslandMap({
  island: { size, seed },
  compares = false,
  detailed = false,
  className,
  children,
}: {
  island: LandSeed;
  /** Drawn in the same scale as those of other sizes. */
  compares?: boolean;
  /** Sharp enough to get closer to. */
  detailed?: boolean;
  className?: string;
  /** On top of it. */
  children?: ReactNode;
}) {
  const canvas = useRef<HTMLCanvasElement>(null);
  const [shown, setShown] = useState<string | null>(null);
  const wanted = nameOf({ island: { size, seed }, compares });

  useEffect(() => {
    let isWanted = true;
    const mapped = { island: { size, seed }, compares, detailed };
    void mapOf(mapped).then((picture) => {
      if (!isWanted) return;
      if (canvas.current) {
        canvas.current.width = canvas.current.height = picture.width;
        canvas.current.getContext('2d')?.drawImage(picture, 0, 0);
      }
      setShown(nameOf({ ...mapped, detailed: false }));
    });
    return () => {
      isWanted = false;
    };
  }, [size, seed, compares, detailed]);

  return (
    <figure
      aria-label='The island from above'
      className={cn('relative aspect-square overflow-hidden rounded-lg bg-muted', className)}
    >
      <canvas
        ref={canvas}
        className={cn('size-full transition-opacity', shown !== wanted && 'animate-pulse opacity-60')}
      />
      {children}
    </figure>
  );
}
