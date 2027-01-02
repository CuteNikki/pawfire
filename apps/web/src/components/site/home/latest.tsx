import Link from 'next/link';

import { NEWS } from '@/content/news';

import { Arrives } from '../parts/arrives';
import { DateOf } from '../parts/date';
import { SectionTitle } from '../parts/section';

/** The newest things players got. */
export const Latest = () => (
  <section className='shell part'>
    <SectionTitle lines={["What's new?"]} more={{ href: '/news', title: 'All news' }} />
    <ul className='grid gap-4 lg:grid-cols-3'>
      {NEWS.slice(0, 3).map(({ id, date, title, text }, i) => (
        <Arrives as='li' key={id} turn={i + 1} className='flex'>
          <Link href={`/news/${id}`} className='grid flex-1 content-start gap-2 card-link p-6'>
            <DateOf day={date} />
            <h3 className='text-[1.4rem] leading-tight'>{title}</h3>
            <p className='line-clamp-4 text-base text-muted-foreground'>{text}</p>
          </Link>
        </Arrives>
      ))}
    </ul>
  </section>
);
