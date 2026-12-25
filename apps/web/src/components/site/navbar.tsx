'use client';

import { cn } from 'cn';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { useEffect, useRef, useState } from 'react';

import { Button } from '@/components/ui/button';
import { GAME_URL, PARTS } from '@/lib/site';
import { useSeen } from '@/lib/use-seen';

import { Logo } from './logo';

/** What the button in the bar waits for: the big one in the hero, while that is on the screen. */
export const HERO_BUTTONS = 'hero-buttons';

/** Whether the hero's own buttons are out of sight, so that the bar has to have one. */
function useButtonNeeded(isHome: boolean) {
  const [isNeeded, setNeeded] = useState(false);
  useEffect(() => {
    const buttons = isHome && document.getElementById(HERO_BUTTONS);
    if (!buttons) return;
    const observer = new IntersectionObserver(([entry]) => setNeeded(!entry?.isIntersecting));
    observer.observe(buttons);
    return () => observer.disconnect();
  }, [isHome]);
  return isNeeded || !isHome;
}

/** Part of the sky at first, then a bar of its own. */
export function Navbar() {
  const isHome = usePathname() === '/';
  const start = useRef<HTMLDivElement>(null);
  const isAtTop = useSeen(start) ?? true;
  const hasButton = useButtonNeeded(isHome);
  const floats = !isAtTop || !isHome;

  return (
    <>
      {/* How far down the page still counts as its top */}
      <div ref={start} aria-hidden className='absolute top-0 h-8 w-px' />
      <header
        className={cn(
          'fixed inset-x-0 top-3 z-10 mx-auto flex h-(--header) w-[calc(100%-1.5rem)] max-w-304 items-center gap-3 pr-2.5 pl-4.5 transition-colors duration-400 ease-out',
          'before:absolute before:inset-0 before:-z-10 before:rounded-[1.4rem] before:bg-background/92 before:shadow-float before:backdrop-blur-lg before:transition-opacity before:duration-350 before:ease-out',
          floats ? 'text-foreground' : 'text-sky before:opacity-0',
        )}
      >
        <Link href='/#top' className='rounded-lg'>
          <Logo />
        </Link>
        {/* Up to the edge, until the button needs the room */}
        <div className='ml-auto grid grid-flow-col items-center justify-end'>
          <nav aria-label='Main' className='flex gap-1 max-md:hidden'>
            {PARTS.map(({ id, title }) => (
              <Button key={id} variant='ghost' size='sm' className='px-3.5' asChild>
                <Link href={`/#${id}`}>{title}</Link>
              </Button>
            ))}
          </nav>
          <div
            inert={!hasButton}
            className={cn(
              'grid transition-[grid-template-columns,opacity] duration-500 ease-settle',
              hasButton ? 'grid-cols-[1fr]' : 'grid-cols-[0fr] opacity-0',
            )}
          >
            <div className='-my-1.5 min-w-0 overflow-clip py-1.5'>
              <Button size='sm' className='md:ml-6' asChild>
                <a href={GAME_URL}>Play now</a>
              </Button>
            </div>
          </div>
        </div>
      </header>
    </>
  );
}
