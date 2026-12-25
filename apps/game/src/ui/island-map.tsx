import { cn } from 'cn';
import { useEffect, useRef, useState, type ReactNode } from 'react';

import type { LandSeed } from '@campfire/shared';
import { MAP_WIDTH, mapOf } from '@/map/maps';

/** An island from above. The one from before stays until the next one is drawn. */
export function IslandMap({
  island: { kind, seed },
  className,
  children,
}: {
  island: LandSeed;
  className?: string;
  /** On top of it. */
  children?: ReactNode;
}) {
  const canvas = useRef<HTMLCanvasElement>(null);
  const [shown, setShown] = useState<string | null>(null);
  const wanted = `${kind} ${seed}`;

  useEffect(() => {
    let isWanted = true;
    void mapOf({ kind, seed }).then((picture) => {
      if (!isWanted) return;
      canvas.current?.getContext('2d')?.drawImage(picture, 0, 0);
      setShown(`${kind} ${seed}`);
    });
    return () => {
      isWanted = false;
    };
  }, [kind, seed]);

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
