import { QUESTION_GROUPS } from '@/content/help';

import { Answers } from '../parts/answers';
import { Arrives } from '../parts/arrives';
import { SectionTitle } from '../parts/section';

/** What most want to know before they play. */
const FIRST = ['account-needed', 'cost', 'devices', 'voice-chat', 'how-many', 'mean'];
const QUESTIONS = QUESTION_GROUPS.flatMap(({ questions }) => questions).filter(({ id }) => FIRST.includes(id));

export const Questions = () => (
  <section className='shell grid grid-cols-1 gap-x-[clamp(2.5rem,6vw,5.5rem)] gap-y-4 part pb-6 lg:grid-cols-[5fr_7fr]'>
    <SectionTitle lines={['Good to know']} more={{ href: '/help', title: 'All questions' }} className='mb-4' />
    <Arrives turn={1}>
      <Answers questions={QUESTIONS} name='questions' />
    </Arrives>
  </section>
);
