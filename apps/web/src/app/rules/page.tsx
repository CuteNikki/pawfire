import type { Metadata } from 'next';

import { Arrives } from '@/components/site/parts/arrives';
import { WithContents } from '@/components/site/parts/contents';
import { Fact } from '@/components/site/parts/fact';
import { More } from '@/components/site/parts/more';
import { PageHeader } from '@/components/site/parts/page-header';
import { PartTitle } from '@/components/site/parts/part-title';
import {
  AUTOMATIC,
  BAN_LENGTHS,
  MEASURES,
  OBJECTION,
  RULES,
  RULES_INTRO,
  SAFETY_TIP,
  WHAT_YOU_CAN_DO,
} from '@/content/rules';

export const metadata: Metadata = {
  title: 'Being kind',
  description: 'How we treat each other at the fire, and what happens when someone is mean.',
  alternates: { canonical: '/rules' },
};

const PARTS = [
  { id: 'rules', title: 'The rules' },
  { id: 'what-you-can-do', title: 'What you can do' },
  { id: 'moderators', title: 'What we do' },
];

export default function Page() {
  return (
    <>
      <PageHeader title='Being kind' picture='rules'>
        Pawfire is a place to feel at ease, for everyone at the fire.
      </PageHeader>
      <WithContents parts={PARTS}>
        <div className='grid gap-14'>
          <section id='rules' className='grid gap-6'>
            <PartTitle title='The rules'>{RULES_INTRO}</PartTitle>
            <ul className='grid gap-4 sm:grid-cols-2'>
              {RULES.map(({ id, icon, title, text }, i) => (
                <Fact key={id} icon={icon} title={title} turn={(i % 2) + 1}>
                  {text}
                </Fact>
              ))}
            </ul>
          </section>
          <section id='what-you-can-do' className='grid max-w-2xl gap-4 text-muted-foreground'>
            <PartTitle title='What you can do'>{WHAT_YOU_CAN_DO}</PartTitle>
            <Arrives turn={1}>{SAFETY_TIP}</Arrives>
          </section>
          <section id='moderators' className='grid max-w-2xl gap-4 text-muted-foreground'>
            <PartTitle title='What we do'>
              Game moderators read every report. What happens then depends on how bad it was.
            </PartTitle>
            <Arrives turn={1}>
              <ol className='border-t'>
                {MEASURES.map(({ id, title, text }) => (
                  <li key={id} className='grid gap-x-6 border-b py-4 sm:grid-cols-[14rem_1fr]'>
                    <b className='font-display text-lg leading-snug font-semibold text-foreground'>{title}</b>
                    <span>{text}</span>
                  </li>
                ))}
              </ol>
            </Arrives>
            <Arrives className='grid gap-4'>
              <p>{BAN_LENGTHS}</p>
              <p>{AUTOMATIC}</p>
              <p>{OBJECTION}</p>
              <More href='/terms'>All of it, in our terms</More>
            </Arrives>
          </section>
        </div>
      </WithContents>
    </>
  );
}
