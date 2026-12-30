import type { Metadata } from 'next';
import { Suspense } from 'react';

import { Answers } from '@/components/site/answers';
import { Downloads } from '@/components/site/downloads';
import { PageHeader } from '@/components/site/page-header';

export const metadata: Metadata = {
  title: 'Download',
  description: 'Play Pawfire in your browser, or get it as a program for Windows and Linux.',
  alternates: { canonical: '/download' },
};

const QUESTIONS = [
  {
    id: 'which',
    question: 'Which one should I take?',
    answer:
      "Whichever you like. It's the same game, and everyone meets on the same islands. The program often runs a bit more smoothly, the browser is quicker to open.",
  },
  {
    id: 'same-characters',
    question: 'Do I keep my characters?',
    answer:
      'Yes, if you sign in with Discord: then your characters, catches, friends and camp are the same everywhere. Without an account, each browser and each program only knows its own.',
  },
  {
    id: 'updates',
    question: 'How do I get updates?',
    answer:
      'You just start the game. The browser always has the newest version. The program looks for a new one when it starts, and gets it by itself.',
  },
  {
    id: 'remove',
    question: 'How do I get rid of the program?',
    answer: "Delete its folder. It doesn't install anything elsewhere, and only keeps your settings.",
  },
];

export default function Page() {
  return (
    <>
      <PageHeader title='Download' host={{ animal: 'raccoon', outfit: 3 }}>
        Play right here in your browser, or have Pawfire on your computer. It&apos;s free either way.
      </PageHeader>
      <div className='shell grid gap-16 pt-10 pb-24'>
        {/* As high as what comes, which only the server can know for each visitor */}
        <Suspense fallback={<div className='min-h-svh' />}>
          <Downloads />
        </Suspense>
        <section>
          <h2 className='mb-2 text-[1.75rem] leading-tight tracking-tight'>Good to know</h2>
          <Answers questions={QUESTIONS} name='downloads' />
        </section>
      </div>
    </>
  );
}
