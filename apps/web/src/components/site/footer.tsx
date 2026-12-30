import Image from 'next/image';
import Link from 'next/link';

import { ThemeSwitch } from '@/components/theme/switch';
import { CONTACT } from '@/content/facts';
import { DOWNLOAD_PAGE, GAME_URL, LEGAL_PAGES, PAGES, REPOSITORY_URL, RULES_PAGE, SITE_NAME } from '@/lib/site';

import { Logo } from './logo';

const page = (href: string) => PAGES.filter((one) => one.href === href);
const COLUMNS = [
  {
    title: SITE_NAME,
    links: [{ href: GAME_URL, title: 'Play now' }, DOWNLOAD_PAGE, ...page('/game'), ...page('/characters')],
  },
  {
    title: 'Good to know',
    links: [...page('/guide'), ...page('/news'), ...page('/help'), RULES_PAGE],
  },
  { title: 'Legal', links: LEGAL_PAGES },
  {
    title: 'Contact',
    links: [
      { href: `mailto:${CONTACT}`, title: 'Email' },
      { href: REPOSITORY_URL, title: 'GitHub' },
    ],
  },
];

export const Footer = () => (
  <footer className='border-t bg-card text-foreground'>
    <div className='shell grid grid-cols-2 gap-x-8 gap-y-9 py-12 sm:grid-cols-4 lg:grid-cols-[1fr_repeat(4,auto)] lg:gap-x-16'>
      <div className='col-span-full grid content-start justify-items-start gap-3.5 lg:col-span-1'>
        <Link href='/' className='rounded-lg'>
          <span className='night:hidden'>
            <Logo />
          </span>
          <Image
            src='/logo-night.svg'
            alt={SITE_NAME}
            width={935}
            height={250}
            unoptimized
            className='w-38 not-night:hidden'
          />
        </Link>
        <p className='max-w-xs text-muted-foreground'>A cozy little island for you and your friends.</p>
        <ThemeSwitch />
      </div>
      {COLUMNS.map(({ title, links }) => (
        <nav key={title} aria-label={title} className='grid content-start justify-items-start'>
          <b className='mb-1.5 font-display text-lg font-semibold'>{title}</b>
          {links.map((link) => (
            <Link
              key={link.href}
              href={link.href}
              className='rounded-sm py-1.5 text-muted-foreground transition-colors duration-200 ease-out hover:text-foreground'
            >
              {link.title}
            </Link>
          ))}
        </nav>
      ))}
    </div>
  </footer>
);
