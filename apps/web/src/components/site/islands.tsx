'use client';

import { cn } from 'cn';
import { Dices } from 'lucide-react';
import Image from 'next/image';
import { useState } from 'react';

import { Button } from '@/components/ui/button';

/** Maps of a few islands, drawn by the game from these numbers. */
const SEEDS = [4, 11, 16, 3, 21, 12];
const mapOf = (seed: number) => ({ src: `/pictures/islands/${seed}.webp`, width: 1600, height: 1600 });

/** Goes through a few of the islands a camp can get. */
export function Islands({ className, sizes }: { className?: string; sizes: string }) {
  const [at, setAt] = useState(0);
  const [hasStarted, setStarted] = useState(false);

  return (
    <div className='relative overflow-hidden'>
      {SEEDS.map((seed, i) => {
        // The next one is loaded before anyone asks for it
        if (i > at + 1 && !hasStarted) return null;
        return (
          <Image
            key={seed}
            {...mapOf(seed)}
            sizes={sizes}
            alt={i === at ? 'An island from above, with a river, a bridge and a dock' : ''}
            className={cn(
              className,
              'transition-opacity duration-500 ease-out',
              i > 0 && 'absolute inset-0 h-full',
              i !== at && 'opacity-0',
            )}
          />
        );
      })}
      <Button
        variant='secondary'
        size='sm'
        className='absolute right-3 bottom-3 shadow-float'
        onClick={() => {
          setStarted(true);
          setAt((at + 1) % SEEDS.length);
        }}
      >
        <Dices />
        Another one
      </Button>
    </div>
  );
}
