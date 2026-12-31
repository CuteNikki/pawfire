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

interface Seen {
  sizes: string;
  loading?: 'eager' | 'lazy';
  isStill?: boolean;
}
type Props = Who & Seen;

interface CutOutProps extends Seen {
  picture: ReturnType<typeof pictureOf>;
  /** The same, but moving, over and over. */
  film: string;
  alt: string;
}

/** Someone who moves a little while they're seen. */
export function CutOut({ picture, film, alt, sizes, loading = 'eager', isStill = false }: CutOutProps) {
  const image = useRef<HTMLImageElement>(null);
  const isSeen = useSeen(image);
  const isCalm = useCalm();
  const [hasLoaded, setLoaded] = useState(false);
  // Each picture of it is worked out by the processor, which is why it's gone when nobody sees it
  const moves = Boolean(isSeen) && !isCalm && !isStill;
  if (hasLoaded && !moves) setLoaded(false);

  return (
    <>
      <Image
        ref={image}
        {...picture}
        sizes={sizes}
        alt={alt}
        loading={loading}
        className={cn(hasLoaded && 'invisible')}
      />
      {/* Only one of them is there at a time, also for those who have it read out */}
      {moves && (
        <img
          src={film}
          alt={alt}
          decoding='async'
          className={cn('absolute inset-0 size-full', !hasLoaded && 'invisible')}
          onLoad={() => setLoaded(true)}
        />
      )}
    </>
  );
}

/** Someone who stands there in one of the outfits. */
export const Moving = ({ animal, outfit, ...seen }: Props) => (
  <CutOut picture={pictureOf(animal, outfit)} film={filmOf(animal, outfit)} alt={ANIMALS[animal]} {...seen} />
);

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
