import Image from 'next/image';

import { Button } from '@/components/ui/button';
import { GAME_URL } from '@/lib/site';

import { Arrives } from './arrives';

/** How far below the first one each layer of the sunset lies. */
const LAYERS = [0, 22, 48, 68, 88, 114, 138, 158, 176];

/** The day ends: the page turns into the night sky along a soft curve. */
function Sunset() {
  const curve = (down: number) =>
    `M-120-90H1560V${24 + down}C1290 ${90 + down} 1010 ${94 + down} 720 ${50 + down}S170 ${down}-120 ${68 + down}Z`;
  return (
    <svg
      viewBox='0 0 1440 275'
      preserveAspectRatio='none'
      aria-hidden
      className='block h-[clamp(11rem,16vw,16rem)] w-full bg-night'
    >
      <filter id='soft' x='-10%' y='-40%' width='120%' height='180%' colorInterpolationFilters='sRGB'>
        <feGaussianBlur stdDeviation='13' />
      </filter>
      <g filter='url(#soft)'>
        {LAYERS.map((down, i) => (
          <path key={down} fill={i ? `var(--dusk-${i})` : 'var(--background)'} d={curve(down)} />
        )).toReversed()}
      </g>
    </svg>
  );
}

export const Ending = () => (
  <>
    <Sunset />
    <section className='relative grid bg-linear-to-b from-night from-60% to-night-deep text-center text-night-foreground'>
      <Image
        src='/pictures/dock.webp'
        alt='A cat with a lantern and a fox sitting at the end of the dock, looking at the stars'
        width={3200}
        height={1600}
        // On phones it's as high as it has to be, with much of it cut off
        sizes='max(100vw, 54rem)'
        className='h-[clamp(27rem,40vw,50rem)] w-full mask-[linear-gradient(transparent,#000_30%,#000_86%,transparent)] object-cover object-bottom'
      />
      <Arrives className='absolute inset-x-0 top-[clamp(1.25rem,5vw,4.5rem)] shell grid justify-items-center gap-5'>
        <h2 className='text-title leading-[1.1] tracking-tight'>There&apos;s a spot left for you.</h2>
        <Button asChild>
          <a href={GAME_URL}>Play now</a>
        </Button>
      </Arrives>
    </section>
  </>
);
