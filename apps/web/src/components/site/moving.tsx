'use client';

import { cn } from 'cn';
import Image from 'next/image';
import { useRef, useState } from 'react';

import { ANIMALS, filmOf, pictureOf, type Animal } from '@/lib/animals';
import { useCalm, useMedia } from '@/lib/use-media';
import { MIDDLE, useSeen } from '@/lib/use-seen';

export interface Who {
  animal: Animal;
  outfit: number;
}

interface Props extends Who {
  sizes: string;
  loading?: 'eager' | 'lazy';
  isStill?: boolean;
}

/** Someone who stands there, and moves a little while they're seen. */
export function Moving({ animal, outfit, sizes, loading = 'eager', isStill = false }: Props) {
  const picture = useRef<HTMLImageElement>(null);
  const isSeen = useSeen(picture);
  const isCalm = useCalm();
  const [hasLoaded, setLoaded] = useState(false);
  // Each picture of it is worked out by the processor, which is why it's gone when nobody sees it
  const moves = Boolean(isSeen) && !isCalm && !isStill;
  if (hasLoaded && !moves) setLoaded(false);

  return (
    <>
      <Image
        ref={picture}
        {...pictureOf(animal, outfit)}
        sizes={sizes}
        alt={ANIMALS[animal]}
        loading={loading}
        className={cn(hasLoaded && 'invisible')}
      />
      {moves && (
        <img
          src={filmOf(animal, outfit)}
          alt=''
          decoding='async'
          className={cn('absolute inset-0 size-full', !hasLoaded && 'invisible')}
          onLoad={() => setLoaded(true)}
        />
      )}
    </>
  );
}

/** One of many, who only moves while the mouse is there, or in the middle of the screen where there's no mouse. */
export function MovingInTurn(props: Omit<Props, 'isStill'>) {
  const box = useRef<HTMLDivElement>(null);
  const [isPointedAt, setPointedAt] = useState(false);
  const hasMouse = useMedia('(hover: hover)');
  const isInMiddle = useSeen(box, MIDDLE);

  return (
    <div
      ref={box}
      className='relative'
      onPointerEnter={() => setPointedAt(true)}
      onPointerLeave={() => setPointedAt(false)}
    >
      <Moving {...props} isStill={!(hasMouse ? isPointedAt : isInMiddle)} />
    </div>
  );
}
