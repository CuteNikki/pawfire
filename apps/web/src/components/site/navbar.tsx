'use client';

import { cn } from 'cn';
import { Download } from 'lucide-react';
import Link from 'next/link';
import { usePathname } from 'next/navigation';

import { Button } from '@/components/ui/button';
import { DOWNLOAD_PAGE, GAME_URL, PAGES } from '@/lib/site';

import { Logo } from './logo';
import { Menu } from './menu';

const LINK =
  'relative flex h-full items-center font-bold text-muted-foreground transition-colors duration-200 ease-out hover:text-foreground aria-[current]:text-foreground';
/** The line under the page someone is on. */
const LINE =
  'after:absolute after:inset-x-0 after:bottom-0 after:h-1 after:origin-bottom after:scale-y-0 after:rounded-t-full after:bg-ember after:transition-[scale] after:duration-250 after:ease-settle aria-[current]:after:scale-y-100';

export function Navbar() {
  const here = usePathname();
  return (
    <header className='sticky top-0 z-10 border-b bg-background'>
      <div className='shell flex h-(--header) items-center gap-9'>
        <Link href='/' className='rounded-lg'>
          <Logo />
        </Link>
        <nav aria-label='Main' className='flex h-full gap-7 max-lg:hidden'>
          {PAGES.map(({ href, title }) => (
            <Link key={href} href={href} aria-current={here === href ? 'page' : undefined} className={cn(LINK, LINE)}>
              {title}
            </Link>
          ))}
        </nav>
        <div className='ml-auto flex items-center gap-2.5'>
          <Button variant='ghost' size='sm' className='max-lg:hidden' asChild>
            <Link href={DOWNLOAD_PAGE.href} aria-current={here === DOWNLOAD_PAGE.href ? 'page' : undefined}>
              <Download aria-hidden />
              {DOWNLOAD_PAGE.title}
            </Link>
          </Button>
          <Button size='sm' asChild>
            <a href={GAME_URL}>Play now</a>
          </Button>
          <Menu />
        </div>
      </div>
    </header>
  );
}
