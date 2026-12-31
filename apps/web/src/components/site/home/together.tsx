import { cn } from 'cn';
import type { ReactNode } from 'react';

import { Clip } from '../media/clip';
import { Arrives } from '../parts/arrives';
import { SectionTitle } from '../parts/section';

const PICTURE = 'aspect-4/3 w-full object-cover md:aspect-auto md:h-88';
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

export const Together = () => (
  <section className='shell part'>
    <SectionTitle
      lines={['Do something together.', 'Or nothing at all.']}
      more={{ href: '/game', title: 'See what else there is' }}
    />
    <div className='grid grid-cols-1 gap-4 lg:grid-cols-12'>
      <Card
        width='full'
        turn={1}
        title='Talk by the fire'
        about='Hold a key and talk with your voice. Whoever sits next to you hears you best, just like outside.'
      >
        {/* As wide as it is on phones, for nobody to be cut off */}
        <Clip name='talking' className={cn(PICTURE, 'aspect-video lg:h-112')} />
      </Card>
      <Card
        width='wide'
        turn={1}
        title='Dance in step'
        about='Join whoever is dancing next to you, and you all move together.'
      >
        <Clip name='dancing' className={PICTURE} />
      </Card>
      <Card turn={2} title='Hug your friends' about="Or give them a pat on the head. They'll like it.">
        <Clip name='hug' className={PICTURE} />
      </Card>
      <Card turn={1} title='An island of your own' about='Pick one for your camp, from small to huge.'>
        <Clip name='islands' className={PICTURE} />
      </Card>
      <Card
        width='wide'
        turn={2}
        title='Go fishing'
        about='Cast your line off the dock and carry your catch around with you.'
      >
        <Clip name='fishing' className={PICTURE} />
      </Card>
      <Card
        width='wide'
        turn={1}
        title='Cook over the fire'
        about='Roast marshmallows or the fish you just caught, and share them before they burn.'
      >
        <Clip name='cooking' className={PICTURE} />
      </Card>
      <Card turn={2} title='Stay for the holidays' about="In December, there's a tree, lights and a snowman.">
        <Clip name='christmas' className={PICTURE} />
      </Card>
      <Card
        width='full'
        turn={1}
        title='Meet everyone'
        about='The big island has room for 100 players, and someone to say hello to.'
      >
        <Clip name='crowd' className={cn(PICTURE, 'lg:h-112')} />
      </Card>
    </div>
  </section>
);
