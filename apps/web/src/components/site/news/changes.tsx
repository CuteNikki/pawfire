import { ArrowUp, Sparkles, Wrench, type LucideIcon } from 'lucide-react';

import { CHANGES, type Article, type Change } from '@/content/news';

import { Arrives } from '../parts/arrives';

const LOOKS: Record<Change, { title: string; Icon: LucideIcon }> = {
  new: { title: 'New', Icon: Sparkles },
  better: { title: 'Better', Icon: ArrowUp },
  fixed: { title: 'Fixed', Icon: Wrench },
};

/** Everything that changed with a version. */
export const Changes = ({ changes }: { changes: NonNullable<Article['changes']> }) => (
  <Arrives as='section' className='grid gap-8 rounded-xl border bg-card p-6 md:p-9'>
    <h2 className='text-[1.75rem] leading-tight tracking-tight'>All changes</h2>
    {CHANGES.map((change) => {
      const { title, Icon } = LOOKS[change];
      const list = changes[change];
      return (
        list && (
          <div key={change} className='grid gap-3'>
            <h3 className='flex items-center gap-2 text-xl leading-tight'>
              <Icon aria-hidden className='size-5 shrink-0' />
              {title}
            </h3>
            <ul className='list-disc space-y-2 pl-5 text-pretty text-foreground/85 marker:text-muted-foreground'>
              {list.map((text) => (
                <li key={text}>{text}</li>
              ))}
            </ul>
          </div>
        )
      );
    })}
  </Arrives>
);
