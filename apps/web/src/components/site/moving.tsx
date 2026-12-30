'use client';

import { cn } from 'cn';
import Image from 'next/image';
import { useState } from 'react';

import { ANIMALS, filmOf, pictureOf, type Animal } from '@/lib/animals';
import { useCalm } from '@/lib/use-media';

export interface Who {
  animal: Animal;
  outfit: number;
}

/** Someone who stands there, and moves a little as soon as that's loaded. */
export function Moving({ animal, outfit, sizes }: Who & { sizes: string }) {
  const isCalm = useCalm();
  const [hasLoaded, setLoaded] = useState(false);
  const moves = hasLoaded && !isCalm;
  return (
    <>
      <Image
        {...pictureOf(animal, outfit)}
        sizes={sizes}
        alt={ANIMALS[animal]}
        loading='eager'
        className={cn(moves && 'invisible')}
      />
      {!isCalm && (
        <img
          // It may be there before anyone listens
          ref={(film) => {
            if (film?.complete && film.naturalWidth) setLoaded(true);
          }}
          src={filmOf(animal, outfit)}
          alt=''
          loading='lazy'
          decoding='async'
          className={cn('absolute inset-0 size-full', !moves && 'invisible')}
          onLoad={() => setLoaded(true)}
        />
      )}
    </>
  );
}
