'use client';

import { Download, Menu as Lines, X } from 'lucide-react';
import Link from 'next/link';
import { usePathname } from 'next/navigation';

import { Button } from '@/components/ui/button';
import { Sheet, SheetClose, SheetContent, SheetTitle, SheetTrigger } from '@/components/ui/sheet';
import { DOWNLOAD_PAGE, GAME_URL, PAGES, RULES_PAGE } from '@/lib/site';

/** All pages, for screens that are too narrow for the links in the bar. */
export function Menu() {
  const here = usePathname();
  return (
    <Sheet>
      <SheetTrigger asChild>
        <Button variant='ghost' size='icon' aria-label='Menu' className='-mr-1 ml-1 size-10 lg:hidden'>
          <Lines aria-hidden className='size-6' />
        </Button>
      </SheetTrigger>
      <SheetContent>
        <div className='flex shrink-0 items-center justify-between px-5 pt-3'>
          <SheetTitle className='text-xl'>Menu</SheetTitle>
          <SheetClose asChild>
            <Button variant='ghost' size='icon' aria-label='Close' className='-mr-2'>
              <X aria-hidden className='size-6' />
            </Button>
          </SheetClose>
        </div>
        <nav aria-label='Main' className='grid px-2.5 py-2'>
          {[{ href: '/', title: 'Start' }, ...PAGES, RULES_PAGE].map(({ href, title }) => (
            <SheetClose key={href} asChild>
              <Link
                href={href}
                aria-current={here === href ? 'page' : undefined}
                className='rounded-lg px-3 py-3 font-display text-xl leading-snug font-semibold hover:bg-accent aria-[current]:bg-accent'
              >
                {title}
              </Link>
            </SheetClose>
          ))}
        </nav>
        <div className='mt-auto grid gap-2.5 p-5'>
          <SheetClose asChild>
            <Button variant='outline' asChild>
              <Link href={DOWNLOAD_PAGE.href}>
                <Download aria-hidden />
                {DOWNLOAD_PAGE.title}
              </Link>
            </Button>
          </SheetClose>
          <Button asChild>
            <a href={GAME_URL}>Play now</a>
          </Button>
        </div>
      </SheetContent>
    </Sheet>
  );
}
