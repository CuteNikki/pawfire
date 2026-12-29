import { Plus } from 'lucide-react';

import { Arrives } from './arrives';
import { SectionTitle } from './section';

const QUESTIONS = [
  {
    question: 'Do I need an account?',
    answer:
      "No. Pick a name and an animal, and you're in. If you sign in with Discord, you keep your characters and your catches on every device, and you can add friends, make a camp of your own and talk with your voice.",
  },
  {
    question: 'Do I have to download something?',
    answer:
      "No, it runs in your browser. The version for Windows and Linux is there if you like it better: unpack it anywhere and start Pawfire. It's new, so Windows may say that it doesn't know it yet. Then click More info, and Run anyway.",
  },
  {
    question: 'How many friends can I bring?',
    answer: 'Your own camp has room for 12, you included. The big island, where everyone meets, has room for 100.',
  },
  {
    question: 'Can we talk to each other?',
    answer:
      'Yes, in the chat and with your voice. Hold a key, and whoever is close by hears you, quieter the further away they are. In a party you hear each other everywhere.',
  },
  {
    question: 'What if someone is mean?',
    answer:
      "Mute them, or block them: then you don't hear or read them anymore, and they can't get into your camp. You can also make a camp that is only for your friends.",
  },
  {
    question: "What's coming next?",
    answer: 'More to find on the islands, and more to do together.',
  },
];

export const Questions = () => (
  <section
    id='questions'
    className='shell grid grid-cols-1 gap-x-[clamp(2.5rem,6vw,5.5rem)] gap-y-4 part pb-6 lg:grid-cols-[5fr_7fr]'
  >
    <SectionTitle lines={['Good to know']} className='mb-4' />
    <Arrives turn={1}>
      {QUESTIONS.map(({ question, answer }) => (
        <details key={question} name='questions' className='answer group border-b'>
          <summary className='flex cursor-pointer items-center justify-between gap-4 rounded-lg py-4.5 font-display text-[1.1875rem] leading-snug font-semibold [&::-webkit-details-marker]:hidden'>
            {question}
            <Plus
              aria-hidden
              className='size-5 shrink-0 text-ember transition-[rotate] duration-350 ease-settle group-open:rotate-45'
            />
          </summary>
          <p className='max-w-xl pb-5.5 text-muted-foreground'>{answer}</p>
        </details>
      ))}
    </Arrives>
  </section>
);
