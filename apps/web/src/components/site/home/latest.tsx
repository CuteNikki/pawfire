import Link from 'next/link';

import { NEWS } from '@/content/news';

import { Arrives } from '../parts/arrives';
import { DateOf } from '../parts/date';
import { SectionTitle } from '../parts/section';

/** The newest things players got. */
export const Latest = () => (
  <section className='shell part'>
    <SectionTitle lines={["What's new?"]} more={{ href: '/news', title: 'All news' }} />
    <Arrives as='ul' turn={1} className='grid gap-4 lg:grid-cols-3'>
      {NEWS.slice(0, 3).map(({ id, date, title, text }) => (
        <li key={id} className='flex'>
          <Link
            href={`/news#${id}`}
            className='grid flex-1 content-start gap-2 rounded-xl border bg-card p-6 transition-colors duration-200 ease-out hover:bg-accent'
          >
            <DateOf day={date} />
            <h3 className='text-[1.4rem] leading-tight'>{title}</h3>
            <p className='line-clamp-4 text-base text-muted-foreground'>{text}</p>
          </Link>
        </li>
      ))}
    </Arrives>
  </section>
);
