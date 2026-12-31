import { cn } from 'cn';
import type { Metadata } from 'next';

import { Clip } from '@/components/site/media/clip';
import { Scene } from '@/components/site/media/scene';
import { Arrives } from '@/components/site/parts/arrives';
import { Ending } from '@/components/site/parts/ending';
import { More } from '@/components/site/parts/more';
import { PageHeader } from '@/components/site/parts/page-header';
import { CHAPTERS, type Chapter } from '@/content/features';
import { rems } from '@/lib/pictures';
import { RULES_PAGE } from '@/lib/site';

export const metadata: Metadata = {
  title: 'The game',
  description:
    'What there is to do on the islands: talking by the fire, fishing, cooking, dancing, hugs, camps of your own, and nothing at all.',
  alternates: { canonical: '/game' },
};

/** Where to read on. */
const MORE: Record<string, { href: string; title: string }> = {
  character: { href: '/characters', title: 'Try some on' },
  camp: { href: '/guide#camp', title: 'How to make a camp' },
  talking: { href: '/guide#voice', title: 'How to talk' },
  safe: { href: RULES_PAGE.href, title: 'Being kind' },
};

/** A part of the game: a film with a few words beside it, and what's worth knowing below. */
function Part({ chapter: { id, title, text, points, film }, isTurned }: { chapter: Chapter; isTurned: boolean }) {
  const more = MORE[id];
  const picture = film ? (
    <Clip name={film} className='aspect-16/10 w-full rounded-xl object-cover' />
  ) : (
    id === 'character' && (
      <Scene
        name='page-characters'
        alt='A cat, a raccoon and a dog in clothes, in front of the campfire'
        sizes={`(min-width: 64rem) ${rems(54)}, 115vw`}
        className='aspect-16/10 w-full rounded-xl object-[78%_100%]'
      />
    )
  );
  return (
    <section id={id} className='shell py-[clamp(2.5rem,5vw,4.5rem)]'>
      <Arrives className={cn('grid items-center gap-x-[clamp(2rem,5vw,4.5rem)] gap-y-7', picture && 'lg:grid-cols-12')}>
        <div className={cn('grid gap-4', picture && 'lg:col-span-5', isTurned && 'lg:order-1')}>
          <h2 className='text-title leading-[1.1] tracking-tight'>{title}</h2>
          <p className='max-w-xl text-[1.1875rem] text-pretty text-muted-foreground'>{text}</p>
          {more && <More href={more.href}>{more.title}</More>}
        </div>
        {picture && <div className='lg:col-span-7'>{picture}</div>}
      </Arrives>
      <Arrives
        as='ul'
        turn={1}
        className={cn(
          'mt-9 grid gap-x-8 gap-y-6 border-t pt-7 sm:grid-cols-2',
          points.length === 6 ? 'lg:grid-cols-3' : points.length === 5 ? 'lg:grid-cols-5' : 'lg:grid-cols-4',
        )}
      >
        {points.map((point) => (
          <li key={point.title}>
            <b className='font-display text-lg leading-snug font-semibold'>{point.title}</b>
            <p className='mt-0.5 text-base leading-normal text-muted-foreground'>{point.text}</p>
          </li>
        ))}
      </Arrives>
    </section>
  );
}

export default function Page() {
  return (
    <>
      <PageHeader title='The game' picture='game' isCloser>
        No quests, no levels, nothing to win. An island, a campfire, and whoever sits down next to you.
      </PageHeader>
      {CHAPTERS.map((chapter, i) => (
        <Part key={chapter.id} chapter={chapter} isTurned={i % 2 === 1} />
      ))}
      <Ending />
    </>
  );
}
