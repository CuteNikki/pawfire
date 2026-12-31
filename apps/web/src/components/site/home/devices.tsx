import { Gamepad2, Monitor, Smartphone } from 'lucide-react';

import { DOWNLOAD_PAGE } from '@/lib/site';

import { Clip } from '../media/clip';
import { Arrives } from '../parts/arrives';
import { More } from '../parts/more';
import { SectionTitle } from '../parts/section';

const DEVICES = [
  { icon: Monitor, title: 'Computer', about: 'Runs best as a program of its own, or right in your browser' },
  { icon: Smartphone, title: 'Phone', about: 'Walk with your left thumb, look with your right' },
  { icon: Gamepad2, title: 'Controller', about: 'Plug it in and lean back' },
];

export const Devices = () => (
  <section className='shell grid grid-cols-1 items-center gap-[clamp(2.5rem,6vw,5.5rem)] part lg:grid-cols-[5fr_7fr]'>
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
      <Arrives turn={2} className='mt-7'>
        <More href={DOWNLOAD_PAGE.href}>All the ways to play</More>
      </Arrives>
    </div>
    <Arrives turn={2}>
      <Phone />
    </Arrives>
  </section>
);

const Phone = () => (
  <div className='rounded-3xl bg-[#2b2030] p-1.5 shadow-[0_2rem_3.5rem_-1.5rem_rgb(43_32_48/0.35)] md:rounded-[2.2rem] md:p-2.5 dark:ring-1 dark:ring-border'>
    <Clip name='phone' className='aspect-37/18 w-full rounded-[1.15rem] md:rounded-[1.6rem]' />
  </div>
);
