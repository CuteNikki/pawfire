'use client';

import { cn } from 'cn';
import { Download } from 'lucide-react';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { useEffect, useRef, useState } from 'react';

import { Button } from '@/components/ui/button';
import { DOWNLOAD_PAGE, GAME_URL, PAGES } from '@/lib/site';
import { useSeen } from '@/lib/use-seen';

import { Logo } from './logo';
import { Menu } from './menu';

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

const LINK =
  'relative rounded-lg px-3 py-1.5 text-base font-bold opacity-80 transition-opacity duration-200 ease-out hover:opacity-100 aria-[current]:opacity-100';
/** The line under the page someone is on. */
const LINE =
  'after:absolute after:inset-x-3 after:bottom-0 after:h-0.5 after:origin-left after:scale-x-0 after:rounded-full after:bg-current after:transition-[scale] after:duration-350 after:ease-settle aria-[current]:after:scale-x-100';

/** Part of the page at first, then a bar of its own. */
export function Navbar() {
  const here = usePathname();
  const start = useRef<HTMLDivElement>(null);
  const isAtTop = useSeen(start) ?? true;
  const hasButton = useButtonNeeded(here === '/');

  return (
    <>
      {/* How far down the page still counts as its top */}
      <div ref={start} aria-hidden className='absolute top-0 h-8 w-px' />
      <header
        className={cn(
          'fixed inset-x-0 top-2 z-10 mx-auto flex h-(--header) w-[calc(100%-1rem)] max-w-308 items-center gap-2.5 px-3 transition-colors duration-400 ease-out lg:gap-5 print:hidden',
          'before:absolute before:inset-0 before:-z-10 before:rounded-full before:bg-bar before:shadow-float before:transition-opacity before:duration-350 before:ease-out',
          // Ends as far behind the button as above and below it
          'lg:before:right-[calc(--spacing(3)-(var(--header)-(--spacing(9)))/2)]',
          isAtTop && 'before:opacity-0 in-sky:text-sky',
        )}
      >
        <Link href='/' className='rounded-lg'>
          <Logo />
        </Link>
        <nav aria-label='Main' className='flex gap-0.5 max-lg:hidden'>
          {PAGES.map(({ href, title }) => (
            <Link
              key={href}
              href={href}
              aria-current={here === href ? 'page' : here.startsWith(`${href}/`) ? 'true' : undefined}
              className={cn(LINK, LINE)}
            >
              {title}
            </Link>
          ))}
        </nav>
        <div className='ml-auto flex items-center'>
          <Link
            href={DOWNLOAD_PAGE.href}
            aria-current={here === DOWNLOAD_PAGE.href ? 'page' : undefined}
            className={cn(LINK, LINE, 'flex items-center gap-2 max-lg:hidden')}
          >
            <Download aria-hidden className='size-4.5' />
            {DOWNLOAD_PAGE.title}
          </Link>
          {/* First makes room, then the whole button grows into it, and the other way around */}
          <div
            inert={!hasButton}
            className={cn(
              'grid transition-[grid-template-columns] duration-400 ease-settle',
              hasButton ? 'grid-cols-[1fr]' : 'grid-cols-[0fr] delay-150',
            )}
          >
            <div className='flex min-w-0 justify-end'>
              <div
                className={cn(
                  'shrink-0 transition-[scale,opacity] duration-350 ease-settle lg:pl-2.5',
                  hasButton ? 'delay-150' : 'scale-60 opacity-0 duration-200',
                )}
              >
                <Button size='sm' className='max-xs:px-3.5' asChild>
                  <a href={GAME_URL}>Play now</a>
                </Button>
              </div>
            </div>
          </div>
          <Menu />
        </div>
      </header>
    </>
  );
}
