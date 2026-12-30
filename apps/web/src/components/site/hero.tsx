import { Download } from 'lucide-react';
import Link from 'next/link';

import { Button } from '@/components/ui/button';
import type { Season } from '@/lib/seasons';
import { DOWNLOAD_PAGE, GAME_URL, SITE_ABOUT } from '@/lib/site';

import { HERO_BUTTONS } from './navbar';
import { SeasonScene } from './season-scene';

export function Hero({ season }: { season: Season }) {
  return (
    <SeasonScene initial={season}>
      {/* In the middle between the bar and the tent, or as high as it can be if there's too little room */}
      <div className='greets absolute inset-x-0 top-(--header) bottom-[calc(var(--rise)+var(--tent))] shell grid content-center-safe justify-items-center gap-5 py-11'>
        <h1 className='text-hero leading-none tracking-tight'>Come sit by the fire.</h1>
        <p className='max-w-148 text-xl leading-snug font-semibold text-balance glows max-xs:text-lg'>{SITE_ABOUT}</p>
        <div id={HERO_BUTTONS} className='mt-2 flex flex-wrap justify-center gap-3'>
          <Button className='max-xs:px-4.5' asChild>
            <a href={GAME_URL}>Play now</a>
          </Button>
          {/* There's no program for phones */}
          <Button variant='secondary' className='max-xs:px-4.5 pointer-coarse:hidden' asChild>
            <Link href={DOWNLOAD_PAGE.href}>
              <Download aria-hidden />
              Download
            </Link>
          </Button>
          <Button variant='secondary' className='not-pointer-coarse:hidden max-xs:px-4.5' asChild>
            <Link href='/game'>Look around</Link>
          </Button>
        </div>
      </div>
    </SeasonScene>
  );
}
