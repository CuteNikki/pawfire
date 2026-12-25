import { cn } from 'cn';
import { Bird, CloudRain, Flame, Headset, MessageCircle, SunMoon, Tent, Waves, type LucideIcon } from 'lucide-react';
import Image from 'next/image';
import type { ReactNode } from 'react';

import { newest, rems } from '@/lib/pictures';

import { Arrives } from './arrives';
import { Film } from './film';
import { Islands } from './islands';
import { SectionTitle } from './section';

const PICTURE = 'aspect-4/3 w-full object-cover md:aspect-auto md:h-88';
/** They fill their cards, so what's cut off at the sides counts too: on phones, that's a third more. */
const sizes = (width: number) => `(min-width: 64rem) ${rems(width)}, (min-width: 48rem) 100vw, 134vw`;
/** How wide pictures are drawn in each kind of card. */
const SIZES = { narrow: sizes(39), wide: sizes(45), full: sizes(76) };
/** How much of a row a card takes, out of 12 columns. */
const WIDTHS = { narrow: 'lg:col-span-5', wide: 'lg:col-span-7', full: 'lg:col-span-12' };

function Card({
  title,
  about,
  width = 'narrow',
  turn,
  children,
}: {
  title: string;
  about: string;
  width?: keyof typeof WIDTHS;
  turn: number;
  children: ReactNode;
}) {
  return (
    <Arrives
      as='article'
      turn={turn}
      className={cn('flex flex-col overflow-hidden rounded-xl border bg-card', WIDTHS[width])}
    >
      <h3 className='px-5.5 pt-5.5 text-[1.4rem] leading-tight md:px-7 md:pt-7'>{title}</h3>
      <p className='px-5.5 pt-1.5 pb-5 text-muted-foreground md:px-7 md:pt-2 md:pb-6'>{about}</p>
      <div className='mt-auto'>{children}</div>
    </Arrives>
  );
}

const EXTRAS: { icon: LucideIcon; title: string; about: string }[] = [
  { icon: Waves, title: 'Swimming', about: 'With a floatie, you get out a bit further' },
  { icon: Flame, title: 'Lanterns and torches', about: 'They light up whoever is around you' },
  { icon: CloudRain, title: 'Weather', about: 'Rain, snow, fog and sometimes northern lights' },
  { icon: SunMoon, title: 'Day and night', about: 'Sunsets, stars and fireflies' },
  { icon: Tent, title: 'Tents', about: 'Walk in and lie down for a while' },
  { icon: Bird, title: 'Wildlife', about: 'Sit still, and a butterfly may land on you' },
  { icon: MessageCircle, title: 'Chat and voice', about: 'The closer someone is, the better you hear them' },
  { icon: Headset, title: 'Parties', about: 'Keep talking, whichever camp each of you is at' },
];

export const Together = () => (
  <section id='together' className='shell part'>
    <SectionTitle lines={['Do something together.', 'Or nothing at all.']} />
    <div className='grid grid-cols-1 gap-4 lg:grid-cols-12'>
      <Card
        width='wide'
        turn={1}
        title='Dance in step'
        about='Join whoever is dancing next to you, and you all move together.'
      >
        <Film
          wide='/pictures/dancing'
          poster={newest('/pictures/dancing.webp')}
          aria-label='A fox, a sheep, a monkey, a panda and a deer dancing side by side'
          className={PICTURE}
        />
      </Card>
      <Card turn={2} title='Hug your friends' about="Or give them a pat on the head. They'll like it.">
        <Film
          wide='/pictures/hug'
          poster={newest('/pictures/hug.webp')}
          aria-label='A bunny and a bear hugging by the campfire'
          className={PICTURE}
        />
      </Card>
      <Card turn={1} title='An island of your own' about='Every camp gets one that no other camp has.'>
        <Islands className={PICTURE} sizes={SIZES.narrow} />
      </Card>
      <Card
        width='wide'
        turn={2}
        title='Go fishing'
        about='Cast your line off the dock and carry your catch around with you.'
      >
        <Image
          src='/pictures/fishing.webp'
          alt='An axolotl, a cat and a mouse on the dock at sunset, two of them fishing'
          width={2400}
          height={1350}
          sizes={SIZES.wide}
          className={PICTURE}
        />
      </Card>
      <Card
        width='wide'
        turn={1}
        title='Cook over the fire'
        about='Roast marshmallows or the fish you just caught, and share them before they burn.'
      >
        <Image
          src='/pictures/cooking.webp'
          alt='A raccoon, two cats and a bunny sitting around the campfire, each holding food over it on a stick'
          width={2400}
          height={1350}
          sizes={SIZES.wide}
          className={cn(PICTURE, 'object-[50%_60%]')}
        />
      </Card>
      <Card turn={2} title='Stay for the holidays' about="In December, there's a tree, lights and a snowman.">
        <Image
          src='/pictures/christmas.webp'
          alt='Three friends in winter clothes in front of the Christmas tree'
          width={1800}
          height={1800}
          sizes={SIZES.narrow}
          className={cn(PICTURE, 'object-[50%_88%]')}
        />
      </Card>
      <Card
        width='full'
        turn={1}
        title='Meet everyone'
        about='The big island has room for 100 players, and someone to say hello to.'
      >
        <Image
          src='/pictures/crowd.webp'
          alt='Many animals sitting and dancing around a big campfire'
          width={3200}
          height={1600}
          sizes={SIZES.full}
          className={cn(PICTURE, 'lg:h-112')}
        />
      </Card>
    </div>
    <Arrives as='ul' turn={1} className='mt-4 grid grid-cols-1 gap-2.5 sm:grid-cols-2 sm:gap-4 lg:grid-cols-4'>
      {EXTRAS.map(({ icon: Icon, title, about }) => (
        <li
          key={title}
          className='grid grid-cols-[auto_1fr] content-start gap-x-3 rounded-xl border bg-card px-5 py-4.5'
        >
          <Icon aria-hidden className='mt-0.5 size-5' />
          <b className='font-display text-lg leading-snug font-semibold'>{title}</b>
          <span className='col-start-2 text-base leading-snug text-muted-foreground'>{about}</span>
        </li>
      ))}
    </Arrives>
  </section>
);
