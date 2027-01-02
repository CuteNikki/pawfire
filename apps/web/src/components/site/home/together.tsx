import { cn } from 'cn';

import { Clip } from '../media/clip';
import { SectionTitle } from '../parts/section';
import { Card, PICTURE } from './card';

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
        title='Keep the fire going'
        about='Blow on the embers until it burns again. Then roast marshmallows, and hold something warm.'
      >
        <Clip name='campfire-evening' className={cn(PICTURE, 'aspect-video')} />
      </Card>
      <Card
        width='wide'
        turn={1}
        title='Meet everyone'
        about='The big island has room for 100 players, and someone to say hello to.'
      >
        <Clip name='crowd' className={PICTURE} />
      </Card>
      <Card turn={2} title='Stay for the holidays' about="In December, there's a tree, lights and a snowman.">
        <Clip name='christmas' className={PICTURE} />
      </Card>
    </div>
  </section>
);
