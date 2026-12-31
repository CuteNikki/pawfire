import { Plus } from 'lucide-react';

import type { Question } from '@/content/help';

/** Questions which open to show their answer. */
export const Answers = ({ questions, name }: { questions: readonly Question[]; name: string }) =>
  questions.map(({ id, question, answer }) => (
    <details key={id} name={name} className='answer group border-b'>
      <summary className='flex cursor-pointer items-center justify-between gap-4 rounded-lg py-4.5 font-display text-[1.1875rem] leading-snug font-semibold [&::-webkit-details-marker]:hidden'>
        {question}
        <Plus
          aria-hidden
          className='size-5 shrink-0 text-ember transition-[rotate] duration-350 ease-settle group-open:rotate-45'
        />
      </summary>
      <p className='max-w-2xl pb-5.5 text-muted-foreground'>{answer}</p>
    </details>
  ));
