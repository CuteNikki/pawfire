import type { Article, Kind } from '@/content/news';

import { DateOf } from '../parts/date';

export const KINDS: Record<Kind, string> = { update: 'Update', news: 'News' };

/** What kind of article it is, and when it came. */
export const About = ({ article: { kind, date, build } }: { article: Article }) => (
  <p className='flex flex-wrap items-center gap-x-3 gap-y-1 text-base font-bold text-muted-foreground'>
    {/* A card that's pointed at gets the color this has, so the two swap */}
    <span className='rounded-full bg-accent px-3 py-0.5 text-foreground transition-colors duration-200 ease-out group-hover:bg-card'>
      {KINDS[kind]}
    </span>
    <DateOf day={date} />
    {build && <span>Build {build}</span>}
  </p>
);
