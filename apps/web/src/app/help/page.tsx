import type { Metadata } from 'next';

import { Answers } from '@/components/site/parts/answers';
import { Arrives } from '@/components/site/parts/arrives';
import { WithContents } from '@/components/site/parts/contents';
import { More } from '@/components/site/parts/more';
import { PageHeader } from '@/components/site/parts/page-header';
import { PartTitle } from '@/components/site/parts/part-title';
import { Button } from '@/components/ui/button';
import { CONTACT } from '@/content/facts';
import { QUESTION_GROUPS } from '@/content/help';

export const metadata: Metadata = {
  title: 'Help',
  description: 'Answers to what players ask: starting, friends and camps, accounts, problems and safety.',
  alternates: { canonical: '/help' },
};

const PARTS = [...QUESTION_GROUPS.map(({ id, title }) => ({ id, title })), { id: 'contact', title: 'Ask us' }];

export default function Page() {
  return (
    <>
      <PageHeader title='Help' picture='help'>
        Something isn&apos;t clear, or doesn&apos;t work? The answer may be here already.
      </PageHeader>
      <WithContents parts={PARTS}>
        <div className='grid gap-14'>
          {QUESTION_GROUPS.map(({ id, title, questions }) => (
            <section key={id} id={id} className='grid gap-2'>
              <PartTitle title={title} />
              <Arrives turn={1}>
                <Answers questions={questions} name='help' />
              </Arrives>
            </section>
          ))}
          <Arrives
            as='section'
            id='contact'
            className='grid justify-items-start gap-4 rounded-xl border bg-card p-6 md:p-8'
          >
            <h2 className='text-[1.75rem] leading-tight tracking-tight'>Still stuck?</h2>
            <p className='max-w-xl text-muted-foreground'>
              Write to us, and a person answers. Tell us what happened, and what you play on.
            </p>
            <div className='flex flex-wrap items-center gap-x-6 gap-y-2'>
              <Button asChild>
                <a href={`mailto:${CONTACT}`}>Write an email</a>
              </Button>
              <More href='/guide'>How to play</More>
            </div>
          </Arrives>
        </div>
      </WithContents>
    </>
  );
}
