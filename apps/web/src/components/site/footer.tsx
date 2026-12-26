import Image from 'next/image';
import Link from 'next/link';

import { ThemeSwitch } from '@/components/theme/switch';
import { GAME_URL, PARTS, REPOSITORY_URL, SITE_NAME } from '@/lib/site';

import { Logo } from './logo';

const COLUMNS = [
  {
    title: SITE_NAME,
    links: [
      { href: GAME_URL, label: 'Play now' },
      ...PARTS.map(({ id, title }) => ({ href: `/#${id}`, label: title })),
      { href: REPOSITORY_URL, label: 'GitHub' },
    ],
  },
  {
    title: 'Legal',
    links: [
      { href: '/terms', label: 'Terms' },
      { href: '/privacy', label: 'Privacy' },
      { href: '/imprint', label: 'Legal notice' },
      { href: '/credits', label: 'Credits' },
    ],
  },
];

export const Footer = () => (
  <footer className='border-t bg-card text-foreground'>
    <div className='shell grid grid-cols-2 gap-8 py-10 md:grid-cols-[1fr_repeat(2,minmax(9rem,auto))] md:gap-x-16'>
      <div className='grid content-start gap-3.5 max-md:col-span-2'>
        <div className='night:hidden'>
          <Logo />
        </div>
        <Image
          src='/logo-night.svg'
          alt={SITE_NAME}
          width={935}
          height={250}
          unoptimized
          className='w-38 not-night:hidden'
        />
        <p className='text-muted-foreground'>A cozy little island for you and your friends.</p>
        <ThemeSwitch />
      </div>
      {COLUMNS.map(({ title, links }) => (
        <nav key={title} aria-label={title} className='grid content-start justify-items-start'>
          <b className='mb-1.5'>{title}</b>
          {links.map(({ href, label }) => (
            <Link
              key={href}
              href={href}
              className='rounded-sm py-1.5 text-muted-foreground transition-colors duration-200 ease-out hover:text-foreground'
            >
              {label}
            </Link>
          ))}
        </nav>
      ))}
    </div>
  </footer>
);
