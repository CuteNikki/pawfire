import type { Metadata } from 'next';

import { Downloads } from '@/components/site/download/downloads';
import { Answers } from '@/components/site/parts/answers';
import { Arrives } from '@/components/site/parts/arrives';
import { PageHeader } from '@/components/site/parts/page-header';
import { PartTitle } from '@/components/site/parts/part-title';

export const metadata: Metadata = {
  title: 'Download',
  description: 'Get Pawfire for your computer, where it runs best, or play it in your browser.',
  alternates: { canonical: '/download' },
};

/** All of it at once, for those without scripts as well: only the server knows which program is theirs. */
export const instant = false;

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
      'You just start the game. The browser always has the newest version. The program looks for a new one when it starts, and gets it by itself. Once in a while, it asks you to download it again.',
  },
  {
    id: 'remove',
    question: 'How do I get rid of the program?',
    answer:
      "Delete the folder you unpacked, or on a Mac, Pawfire in your Applications. The game keeps your settings, your characters and its updates in another folder called Pawfire. On Windows, that's in %APPDATA%\\Godot\\app_userdata, on a Mac in ~/Library/Application Support/Godot/app_userdata, and on Linux in ~/.local/share/godot/app_userdata. Delete that one, too, if you don't want to keep anything.",
  },
];

export default function Page() {
  return (
    <>
      <PageHeader title='Download' picture='download'>
        Pawfire runs best as a program on your computer. Or play right here in your browser. It&apos;s free either way.
      </PageHeader>
      <div className='shell grid gap-16 pt-10 pb-24'>
        <Downloads />
        <section className='grid gap-2'>
          <PartTitle title='Good to know' />
          <Arrives turn={1}>
            <Answers questions={QUESTIONS} name='downloads' />
          </Arrives>
        </section>
      </div>
    </>
  );
}
