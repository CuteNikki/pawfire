import type { Metadata } from 'next';

import { Arrives } from '@/components/site/arrives';
import { Dresser } from '@/components/site/dresser';
import { Fact } from '@/components/site/fact';
import { Moving } from '@/components/site/moving';
import { PageHeader } from '@/components/site/page-header';
import { SectionTitle } from '@/components/site/section';
import { Button } from '@/components/ui/button';
import { CHAPTERS } from '@/content/features';
import { ANIMALS, nameOf, type Animal } from '@/lib/animals';
import { rems } from '@/lib/pictures';
import { GAME_URL } from '@/lib/site';

export const metadata: Metadata = {
  title: 'Characters',
  description: 'Thirteen animals to play as, from cat to axolotl, and some of what they can wear.',
  alternates: { canonical: '/characters' },
};

/** What each of them wears in the picture of everyone. */
const DRESSED: Record<Animal, number> = {
  cat: 9,
  dog: 10,
  fox: 6,
  bunny: 11,
  bear: 5,
  redPanda: 6,
  raccoon: 10,
  monkey: 11,
  mouse: 11,
  otter: 1,
  deer: 9,
  sheep: 3,
  axolotl: 9,
};
const EVERYONE = Object.entries(DRESSED) as [Animal, number][];
const POINTS = CHAPTERS.find(({ id }) => id === 'character')!.points;

export default function Page() {
  return (
    <>
      <PageHeader title='Characters' host={{ animal: 'dog', outfit: 11 }}>
        Thirteen animals, and hardly two that look the same. Pick one, dress it up, and change your mind as often as you
        like.
      </PageHeader>
      <section className='shell part'>
        <Arrives className='grid overflow-hidden rounded-xl border bg-card lg:grid-cols-[1fr_1.1fr]'>
          <Dresser />
        </Arrives>
        <Arrives as='ul' turn={1} className='mt-4 grid gap-4 sm:grid-cols-2 lg:grid-cols-4'>
          {POINTS.map(({ title, text }) => (
            <Fact key={title} title={title}>
              {text}
            </Fact>
          ))}
        </Arrives>
      </section>
      <section className='shell part pt-0'>
        <SectionTitle lines={['Meet everyone']} />
        <ul className='grid grid-cols-2 gap-4 sm:grid-cols-3 lg:grid-cols-5'>
          {EVERYONE.map(([animal, outfit], i) => (
            <Arrives
              key={animal}
              as='li'
              turn={i % 5}
              className='overflow-hidden rounded-xl border bg-card pb-4 text-center'
            >
              <div className='relative'>
                <Moving animal={animal} outfit={outfit} sizes={`(min-width: 64rem) ${rems(14)}, 45vw`} />
              </div>
              <b className='block font-display text-lg leading-snug font-semibold'>{ANIMALS[animal]}</b>
              <span className='text-base text-muted-foreground'>{nameOf(animal, outfit)}</span>
            </Arrives>
          ))}
          <Arrives
            as='li'
            turn={3}
            className='col-span-full grid content-center justify-items-center gap-4 rounded-xl bg-accent p-6 text-center sm:col-span-2'
          >
            <b className='font-display text-[1.4rem] leading-tight font-semibold'>And yours?</b>
            <Button asChild>
              <a href={GAME_URL}>Make one</a>
            </Button>
          </Arrives>
        </ul>
      </section>
    </>
  );
}
