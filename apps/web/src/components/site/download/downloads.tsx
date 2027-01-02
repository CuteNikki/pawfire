import { Download, Globe, Smartphone } from 'lucide-react';
import { headers } from 'next/headers';
import type { ComponentProps, ReactNode } from 'react';

import { Button } from '@/components/ui/button';
import { GAME_URL } from '@/lib/site';
import { PROGRAMS, systemOf, type System } from '@/lib/systems';

import { Arrives } from '../parts/arrives';
import { PartTitle } from '../parts/part-title';
import { SystemIcon } from './system-icon';

type Way = 'browser' | System;

type Look = ComponentProps<typeof Button>['variant'];
const Get = ({ href, system, variant }: { href: string; system: string; variant: Look }) => (
  <Button variant={variant} asChild>
    {/* There are several of them, which a list of all links doesn't tell apart otherwise */}
    <a href={href} aria-label={`Download for ${system}`}>
      <Download aria-hidden />
      Download
    </a>
  </Button>
);
const Play = ({ variant }: { variant: Look }) => (
  <Button variant={variant} asChild>
    <a href={GAME_URL}>Play now</a>
  </Button>
);

interface About {
  title: string;
  /** What it's called for those who have it. */
  mine?: string;
  about: string;
  icon: ReactNode;
  steps?: string[];
  file?: string;
}
const WAYS: Record<Way, About> = {
  browser: {
    title: 'In your browser',
    mine: 'In your browser',
    about: 'Nothing to install. Any up-to-date browser will do, on every system.',
    icon: <Globe aria-hidden />,
  },
  windows: {
    title: 'Windows',
    about: 'The smoothest way to play, on Windows 10 and newer. It keeps itself up to date.',
    icon: <SystemIcon system='windows' />,
    steps: [
      'Open the zip file and drag the folder out of it, to wherever you like.',
      'Start Pawfire in that folder.',
      "Windows doesn't know Pawfire yet, and may say so. Click More info, then Run anyway.",
    ],
    file: PROGRAMS.windows,
  },
  linux: {
    title: 'Linux',
    about: 'The smoothest way to play, on 64-bit computers. It keeps itself up to date.',
    icon: <SystemIcon system='linux' />,
    steps: ['Unpack the file wherever you like.', 'Start pawfire in that folder.'],
    file: PROGRAMS.linux,
  },
  mac: {
    title: 'Mac',
    about: "Brand new, for macOS 13 and newer, on Macs with Apple's chips or Intel's. It keeps itself up to date.",
    icon: <SystemIcon system='mac' />,
    steps: [
      'Open the zip file, and drag Pawfire out of its folder into Applications.',
      "Start it. Your Mac says that it couldn't check it, as Pawfire isn't registered with Apple. Click Done.",
      'Open System Settings > Privacy & Security, scroll down and click Open Anyway. You only do this once.',
    ],
    file: PROGRAMS.mac,
  },
  phone: {
    title: 'Phone and tablet',
    mine: 'Pawfire on your phone',
    about:
      'Open it in your browser, and turn your phone sideways. Add it to your home screen, and it fills the screen.',
    icon: <Smartphone aria-hidden />,
  },
};
const ORDER: Way[] = ['browser', 'windows', 'mac', 'linux', 'phone'];

/** The way for the visitor's own system. */
function Best({ way }: { way: Way }) {
  const { title, mine = `Pawfire for ${title}`, about, icon, steps, file } = WAYS[way];
  const isProgram = Boolean(steps);
  return (
    <Arrives
      as='section'
      aria-label='For you'
      className='grid gap-x-12 gap-y-7 rounded-xl border bg-card p-6 md:p-9 lg:min-h-72 lg:grid-cols-2 lg:items-center'
    >
      <div className='grid justify-items-start gap-4'>
        <span className='[&>svg]:size-11'>{icon}</span>
        <h2 className='text-title leading-tight tracking-tight'>{mine}</h2>
        <p className='max-w-md text-muted-foreground'>{about}</p>
        {file ? <Get href={file} system={title} variant='default' /> : <Play variant='default' />}
      </div>
      {isProgram && (
        <ol className='grid gap-3.5 max-lg:border-t max-lg:pt-6'>
          {steps?.map((step, i) => (
            <li key={step} className='grid grid-cols-[auto_1fr] gap-x-4'>
              <span
                aria-hidden
                className='grid size-8 place-items-center rounded-full bg-accent font-display text-lg leading-none font-semibold tabular-nums'
              >
                {i + 1}
              </span>
              <span className='pt-0.5'>{step}</span>
            </li>
          ))}
        </ol>
      )}
    </Arrives>
  );
}

/** Every way to play, with the one for the visitor's own system first. */
export async function Downloads() {
  const system = systemOf((await headers()).get('user-agent') ?? '');
  const best = system ?? 'browser';
  return (
    <div className='grid gap-12'>
      <Best way={best} />
      <section className='grid gap-5'>
        <PartTitle title='Other ways to play' />
        <ul className='grid gap-4 sm:grid-cols-2 lg:grid-cols-4'>
          {ORDER.filter((way) => way !== best).map((way, i) => (
            <Arrives
              as='li'
              key={way}
              turn={i + 1}
              className='grid grid-rows-[auto_auto_1fr_auto] justify-items-start gap-2 rounded-xl border bg-card p-6'
            >
              <span className='mb-1 [&>svg]:size-8'>{WAYS[way].icon}</span>
              <h3 className='text-[1.4rem] leading-tight'>{WAYS[way].title}</h3>
              <p className='text-base leading-normal text-muted-foreground'>{WAYS[way].about}</p>
              <div className='mt-3'>
                {WAYS[way].file ? (
                  <Get href={WAYS[way].file} system={WAYS[way].title} variant='outline' />
                ) : (
                  <Play variant='outline' />
                )}
              </div>
            </Arrives>
          ))}
        </ul>
      </section>
    </div>
  );
}
