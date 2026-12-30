import type { Metadata } from 'next';
import { Suspense } from 'react';

import { Answers } from '@/components/site/answers';
import { Downloads } from '@/components/site/downloads';
import { PageHeader } from '@/components/site/page-header';

export const metadata: Metadata = {
  title: 'Download',
  description: 'Get Pawfire for Windows and Linux, where it runs best, or play it in your browser.',
  alternates: { canonical: '/download' },
};

const QUESTIONS = [
  {
    id: 'which',
    question: 'Which one should I take?',
    answer:
      "The program, if there's one for your computer. It talks to your graphics card directly, with Vulkan, which no browser can. So it runs more smoothly and is ready sooner. The browser is best for a quick look, or on a computer that isn't yours. Everyone meets on the same islands either way.",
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
      <PageHeader title='Download' picture='download'>
        Pawfire runs best as a program on your computer. Or play right here in your browser. It&apos;s free either way.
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
