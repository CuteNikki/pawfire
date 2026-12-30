import Link from 'next/link';

import { Button } from '@/components/ui/button';
import type { Season } from '@/lib/seasons';
import { GAME_URL, SITE_ABOUT } from '@/lib/site';

import { HERO_BUTTONS } from './navbar';
import { SeasonScene } from './season-scene';

export function Hero({ season }: { season: Season }) {
  return (
    <SeasonScene initial={season}>
      <div className='greets shell grid justify-items-center gap-5 pt-[calc(var(--header)+clamp(2.75rem,8svh,6.5rem))]'>
        <h1 className='text-hero leading-none tracking-tight'>Come sit by the fire.</h1>
        <p className='max-w-148 text-xl leading-snug font-semibold text-balance max-xs:text-lg'>{SITE_ABOUT}</p>
        <div id={HERO_BUTTONS} className='mt-2 flex flex-wrap justify-center gap-3'>
          <Button className='max-xs:px-4.5' asChild>
            <a href={GAME_URL}>Play now</a>
          </Button>
          <Button variant='secondary' className='max-xs:px-4.5' asChild>
            <Link href='/game'>Look around</Link>
          </Button>
        </div>
      </div>
    </SeasonScene>
  );
}
