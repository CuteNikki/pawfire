'use client';

import { cn } from 'cn';
import { ArrowRight } from 'lucide-react';
import Image from 'next/image';
import { useState, type ReactNode } from 'react';

import { ANIMALS, nameOf, OUTFITS, pictureOf, type Animal } from '@/lib/animals';
import { rems } from '@/lib/pictures';
import { placeOf } from '@/lib/places';
import { GAME_URL } from '@/lib/site';

import { Moving, type Who } from './moving';
import { Surroundings } from './surroundings';

const NAMES = Object.entries(ANIMALS) as [Animal, string][];

function Choice({
  name,
  label,
  checked,
  onPick,
  className,
  children,
}: {
  name: string;
  label: string;
  checked: boolean;
  onPick: () => void;
  className?: string;
  children: ReactNode;
}) {
  return (
    <label
      title={label}
      className={cn(
        'relative cursor-pointer overflow-hidden rounded-2xl border bg-background transition-[background-color,box-shadow] duration-200 ease-out hover:bg-accent has-checked:bg-accent has-checked:ring-2 has-checked:ring-ember',
        className,
      )}
    >
      <input type='radio' name={name} aria-label={label} checked={checked} onChange={onPick} className='sr-only' />
      {children}
    </label>
  );
}

const SIZES = `(min-width: 48rem) ${rems(23)}, 18rem`;
/** For the pictures to pick from, which are the widest on tablets. */
const OUTFIT_SIZES = `(min-width: 64rem) ${rems(6.5)}, (min-width: 48rem) ${rems(8.25)}, ${rems(6.5)}`;

/** Someone who's dressed. The next one steps in where the last one stood, once the picture is there. */
function Friend({ animal, outfit }: Who) {
  const [shown, setShown] = useState({ animal, outfit });
  const [hasChanged, setChanged] = useState(false);
  const isNext = shown.animal !== animal || shown.outfit !== outfit;

  return (
    <div className='relative mb-3.5 w-[min(78%,18rem)] md:mb-6.5 md:w-[min(84%,23rem)] dark:brightness-90'>
      {/* The shadow below their feet */}
      <div className='absolute inset-x-[22%] bottom-[1.5%] h-[7%] rounded-[50%] bg-black/35 blur-[0.4rem]' />
      <div
        key={`${shown.animal}-${shown.outfit}`}
        className={cn('relative', hasChanged && 'motion-safe:animate-[arrive_0.5s_var(--ease-settle)]')}
      >
        {/* The first one is further down the page: what's at the top of it goes first */}
        <Moving {...shown} sizes={SIZES} loading={hasChanged ? 'eager' : 'lazy'} />
      </div>
      {isNext && (
        <Image
          key={`${animal}-${outfit}-next`}
          {...pictureOf(animal, outfit)}
          sizes={SIZES}
          alt=''
          loading='eager'
          className='invisible absolute inset-0'
          onLoad={() => {
            setChanged(true);
            setShown({ animal, outfit });
          }}
        />
      )}
    </div>
  );
}

/** Tries on a few of the game's characters. */
export function Dresser() {
  const [animal, setAnimal] = useState<Animal>('redPanda');
  const [outfit, setOutfit] = useState(7);

  return (
    <>
      <div className='relative isolate grid min-h-92 items-end justify-items-center overflow-clip bg-(--sky-behind) md:min-h-116'>
        <Surroundings place={placeOf(animal, outfit)} />
        <Friend animal={animal} outfit={outfit} />
      </div>
      <div className='grid content-center gap-7 p-[clamp(1.25rem,3vw,2.75rem)]'>
        <fieldset className='min-w-0'>
          <legend className='mb-3 font-extrabold'>
            Animal <output className='ml-1 font-medium text-muted-foreground'>{ANIMALS[animal]}</output>
          </legend>
          <div className='grid grid-cols-[repeat(auto-fill,minmax(3.25rem,1fr))] gap-2.5 md:grid-cols-[repeat(auto-fill,minmax(3.75rem,1fr))]'>
            {NAMES.map(([one, name]) => (
              <Choice
                key={one}
                name='animal'
                label={name}
                checked={one === animal}
                onPick={() => setAnimal(one)}
                className='aspect-square'
              >
                {/* Only the head */}
                <Image
                  {...pictureOf(one, 0)}
                  alt=''
                  sizes={rems(5.25)}
                  className='mt-[-19%] ml-[-11%] w-[122%] max-w-none'
                />
              </Choice>
            ))}
          </div>
        </fieldset>
        <fieldset className='min-w-0'>
          <legend className='mb-3 font-extrabold'>
            Outfit <output className='ml-1 font-medium text-muted-foreground'>{nameOf(animal, outfit)}</output>
          </legend>
          <div className='grid grid-cols-4 gap-2.5 sm:grid-cols-6'>
            {OUTFITS.map((one) => (
              <Choice
                key={one}
                name='outfit'
                label={nameOf(animal, one)}
                checked={one === outfit}
                onPick={() => setOutfit(one)}
              >
                {/* Without the room that's left for moving */}
                <Image
                  {...pictureOf(animal, one)}
                  alt=''
                  sizes={OUTFIT_SIZES}
                  className='mt-[-4%] ml-[-13.5%] w-[125%] max-w-none'
                />
              </Choice>
            ))}
          </div>
        </fieldset>
        <a
          href={GAME_URL}
          className='group inline-flex items-center gap-1.5 justify-self-start rounded-lg py-2.5 font-bold text-ember'
        >
          Make your own in the game
          <ArrowRight className='size-4.5 transition-[translate] duration-250 ease-settle group-hover:translate-x-1' />
        </a>
      </div>
    </>
  );
}
