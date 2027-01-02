import { cn } from 'cn';

import { Clip } from '../media/clip';
import { SectionTitle } from '../parts/section';
import { Card, PICTURE } from './card';

/** For what needs all of its width, and nearly all of its height. */
const WIDE = 'aspect-video w-full md:aspect-2/1';

/** The sea and the river: what the weather does to them, and what there is to do in them. */
export const Outside = () => (
  <section className='shell part'>
    <SectionTitle lines={['Jump in.', "The water's lovely."]} />
    <div className='grid grid-cols-1 gap-4 lg:grid-cols-12'>
      <Card
        width='full'
        turn={1}
        title='Watch the weather change'
        about='Sun, clouds, rain, thunderstorms, fog, and snow in winter. The sea looks different in all of them.'
      >
        <Clip name='sea-weather' className={WIDE} />
      </Card>
      <Card
        width='wide'
        turn={1}
        title='Go for a swim'
        about='Float on your back, or jump in as a cannonball while your friends hold up signs.'
      >
        <Clip name='swimming' className={cn(PICTURE, 'aspect-video')} />
      </Card>
      <Card turn={2} title='Float down the river' about='Grab a floatie and hold on to whoever is in front of you.'>
        <Clip name='river' className={PICTURE} />
      </Card>
      <Card
        width='full'
        turn={1}
        title='Pull in something big'
        about="Wait for the shadow, and for the bite. Let go when it swims off, and pull when it's tired."
      >
        <Clip name='fishing-fight' className={WIDE} />
      </Card>
    </div>
  </section>
);
