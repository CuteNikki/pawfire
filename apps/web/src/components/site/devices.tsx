import { Download, Gamepad2, Monitor, Smartphone } from 'lucide-react';
import Image from 'next/image';

import { Button } from '@/components/ui/button';
import { rems } from '@/lib/pictures';
import { DOWNLOADS } from '@/lib/site';

import { Arrives } from './arrives';
import { SectionTitle } from './section';

const DEVICES = [
  { icon: Monitor, title: 'Computer', about: 'Any up-to-date browser will do' },
  { icon: Smartphone, title: 'Phone', about: 'Walk with your left thumb, look with your right' },
  { icon: Gamepad2, title: 'Controller', about: 'Plug it in and lean back' },
];

export const Devices = () => (
  <section
    id='download'
    className='shell grid grid-cols-1 items-center gap-[clamp(2.5rem,6vw,5.5rem)] part lg:grid-cols-[5fr_7fr]'
  >
    <div>
      <SectionTitle lines={['Open a tab,', "and you're there."]} />
      <Arrives as='ul' turn={1} className='grid gap-5.5'>
        {DEVICES.map(({ icon: Icon, title, about }) => (
          <li key={title} className='grid grid-cols-[auto_1fr] gap-x-4'>
            <Icon aria-hidden className='row-span-2 size-6.5' />
            <b className='font-display text-lg leading-snug font-semibold'>{title}</b>
            <span className='col-start-2 text-base leading-snug text-muted-foreground'>{about}</span>
          </li>
        ))}
      </Arrives>
      <Arrives turn={2} className='mt-9 grid gap-3.5 border-t pt-7'>
        <h3 className='text-[1.4rem] leading-tight'>Or have it on your computer</h3>
        <p className='text-base leading-snug text-muted-foreground'>
          The same game with the same friends, in a window of its own.
        </p>
        <div className='flex flex-wrap gap-3'>
          {DOWNLOADS.map(({ system, href }) => (
            <Button key={system} variant='outline' size='sm' asChild>
              <a href={href}>
                <Download aria-hidden />
                <span>
                  <span className='sr-only'>Download for </span>
                  {system}
                </span>
              </a>
            </Button>
          ))}
        </div>
      </Arrives>
    </div>
    <Arrives
      turn={2}
      className='rounded-3xl bg-[#2b2030] p-1.5 shadow-[0_2rem_3.5rem_-1.5rem_rgb(43_32_48/0.35)] md:rounded-[2.2rem] md:p-2.5 dark:ring-1 dark:ring-border'
    >
      <Image
        src='/pictures/phone.webp'
        alt='Pawfire on a phone, with a stick for walking and a button for jumping'
        width={2220}
        height={1080}
        sizes={`(min-width: 64rem) ${rems(44)}, 100vw`}
        className='rounded-[1.15rem] md:rounded-[1.6rem]'
      />
    </Arrives>
  </section>
);
