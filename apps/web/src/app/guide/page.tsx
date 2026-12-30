import { cn } from 'cn';
import type { Metadata } from 'next';

import { WithContents } from '@/components/site/contents';
import { Controls } from '@/components/site/controls';
import { Icon } from '@/components/site/icon';
import { More } from '@/components/site/more';
import { PageHeader } from '@/components/site/page-header';
import { COMMAND_GROUPS, FIRST_STEPS, MARKS, SECTIONS, TIPS } from '@/content/guide';

export const metadata: Metadata = {
  title: 'How to play',
  description: 'Your first minutes on the island, all the keys and buttons, camps, parties, voice chat and commands.',
  alternates: { canonical: '/guide' },
};

const PARTS = [
  { id: 'start', title: 'First steps' },
  { id: 'controls', title: 'Controls' },
  ...SECTIONS.map(({ id, title }) => ({ id, title })),
  { id: 'marks', title: 'Marks next to names' },
  { id: 'commands', title: 'Chat commands' },
  { id: 'tips', title: 'If something is off' },
];
const TITLE = 'text-[1.75rem] leading-tight tracking-tight';
/** The same as in the game. */
const MARK_COLORS = {
  blue: 'text-mark-blue',
  ember: 'text-ember',
  green: 'text-mark-green',
  quiet: 'text-muted-foreground',
} as const;
const NUMBER =
  'grid size-8 place-items-center rounded-full bg-accent font-display text-lg leading-none font-semibold tabular-nums';

export default function Page() {
  return (
    <>
      <PageHeader title='How to play' picture='guide'>
        You can&apos;t do anything wrong here. But it helps to know which key hugs someone.
      </PageHeader>
      <WithContents parts={PARTS}>
        <div className='grid grid-cols-1 gap-16'>
          <section id='start' className='grid gap-6'>
            <h2 className={TITLE}>First steps</h2>
            <ol className='grid gap-4 sm:grid-cols-2'>
              {FIRST_STEPS.map(({ title, text }, i) => (
                <li
                  key={title}
                  className='grid grid-cols-[auto_1fr] content-start gap-x-4 rounded-xl border bg-card p-5'
                >
                  <span aria-hidden className={NUMBER}>
                    {i + 1}
                  </span>
                  <b className='self-center font-display text-lg leading-snug font-semibold'>{title}</b>
                  <span className='col-start-2 mt-0.5 text-base leading-normal text-muted-foreground'>{text}</span>
                </li>
              ))}
            </ol>
          </section>
          <section id='controls' className='grid grid-cols-1 gap-5'>
            <h2 className={TITLE}>Controls</h2>
            <Controls />
          </section>
          {SECTIONS.map(({ id, title, text, steps }) => (
            <section key={id} id={id} className='grid gap-4'>
              <h2 className={TITLE}>{title}</h2>
              <p className='max-w-2xl text-muted-foreground'>{text}</p>
              <ol className='grid max-w-2xl gap-3.5'>
                {steps.map((step, i) => (
                  <li key={step} className='grid grid-cols-[auto_1fr] gap-x-4'>
                    <span aria-hidden className={NUMBER}>
                      {i + 1}
                    </span>
                    <span className='pt-0.5'>{step}</span>
                  </li>
                ))}
              </ol>
            </section>
          ))}
          <section id='marks' className='grid gap-6'>
            <div className='grid gap-4'>
              <h2 className={TITLE}>Marks next to names</h2>
              <p className='max-w-2xl text-muted-foreground'>
                People can call themselves and their camps whatever they like. These marks come from the game, so you
                can trust them.
              </p>
            </div>
            <dl className='grid gap-x-10 gap-y-5 sm:grid-cols-2'>
              {MARKS.map(({ id, icon, color, title, text }) => (
                <div key={id} className='grid grid-cols-[auto_1fr] content-start items-center gap-x-4'>
                  <Icon name={icon} className={cn('size-7', MARK_COLORS[color])} />
                  <dt className='font-display text-lg leading-snug font-semibold'>{title}</dt>
                  <dd className='col-start-2 text-base leading-snug text-muted-foreground'>{text}</dd>
                </div>
              ))}
            </dl>
          </section>
          <section id='commands' className='grid grid-cols-1 gap-6'>
            <div className='grid gap-4'>
              <h2 className={TITLE}>Chat commands</h2>
              <p className='max-w-2xl text-muted-foreground'>
                Type these into the chat. The game suggests names and commands while you type, and /help shows all of
                them.
              </p>
            </div>
            <div className='grid gap-x-10 gap-y-8 xl:grid-cols-2'>
              {COMMAND_GROUPS.map(({ id, title, commands }) => (
                <div key={id}>
                  <h3 className='mb-1 text-xl leading-snug'>{title}</h3>
                  <dl>
                    {commands.map(({ name, usage, about }) => (
                      <div key={name} className='grid gap-x-5 border-b py-3 last:border-b-0 sm:grid-cols-[13rem_1fr]'>
                        <dt className='font-bold'>{usage}</dt>
                        <dd className='text-base leading-snug text-muted-foreground'>{about}</dd>
                      </div>
                    ))}
                  </dl>
                </div>
              ))}
            </div>
          </section>
          <section id='tips' className='grid gap-6'>
            <h2 className={TITLE}>If something is off</h2>
            <div className='grid gap-4 xl:grid-cols-3'>
              {TIPS.map(({ id, icon, title, tips }) => (
                <div key={id} className='rounded-xl border bg-card p-5.5'>
                  <h3 className='flex items-center gap-3 text-xl leading-snug'>
                    <Icon name={icon} className='size-5.5 shrink-0' />
                    {title}
                  </h3>
                  <ul className='mt-3 list-disc space-y-2.5 pl-4.5 text-base leading-snug text-muted-foreground marker:text-foreground/40'>
                    {tips.map((tip) => (
                      <li key={tip}>{tip}</li>
                    ))}
                  </ul>
                </div>
              ))}
            </div>
            <More href='/help'>More answers</More>
          </section>
        </div>
      </WithContents>
    </>
  );
}
