import type { Metadata } from 'next';

import { WithContents } from '@/components/site/parts/contents';
import { Fact } from '@/components/site/parts/fact';
import { More } from '@/components/site/parts/more';
import { PageHeader } from '@/components/site/parts/page-header';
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
const TITLE = 'text-[1.75rem] leading-tight tracking-tight';

export default function Page() {
  return (
    <>
      <PageHeader title='Being kind' picture='rules'>
        Pawfire is a place to feel at ease, for everyone at the fire.
      </PageHeader>
      <WithContents parts={PARTS}>
        <div className='grid gap-14'>
          <section id='rules' className='grid gap-6'>
            <div className='grid gap-3'>
              <h2 className={TITLE}>The rules</h2>
              <p className='text-muted-foreground'>{RULES_INTRO}</p>
            </div>
            <ul className='grid gap-4 sm:grid-cols-2'>
              {RULES.map(({ id, icon, title, text }) => (
                <Fact key={id} icon={icon} title={title}>
                  {text}
                </Fact>
              ))}
            </ul>
          </section>
          <section id='what-you-can-do' className='grid max-w-2xl gap-4 text-muted-foreground'>
            <h2 className={`${TITLE} text-foreground`}>What you can do</h2>
            <p>{WHAT_YOU_CAN_DO}</p>
            <p>{SAFETY_TIP}</p>
          </section>
          <section id='moderators' className='grid max-w-2xl gap-4 text-muted-foreground'>
            <h2 className={`${TITLE} text-foreground`}>What we do</h2>
            <p>Game moderators read every report. What happens then depends on how bad it was.</p>
            <ol className='border-t'>
              {MEASURES.map(({ id, title, text }) => (
                <li key={id} className='grid gap-x-6 border-b py-4 sm:grid-cols-[14rem_1fr]'>
                  <b className='font-display text-lg leading-snug font-semibold text-foreground'>{title}</b>
                  <span>{text}</span>
                </li>
              ))}
            </ol>
            <p>{BAN_LENGTHS}</p>
            <p>{AUTOMATIC}</p>
            <p>{OBJECTION}</p>
            <More href='/terms'>All of it, in our terms</More>
          </section>
        </div>
      </WithContents>
    </>
  );
}
