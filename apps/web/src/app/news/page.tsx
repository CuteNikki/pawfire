import type { Metadata } from 'next';

import { Clip } from '@/components/site/media/clip';
import { Arrives } from '@/components/site/parts/arrives';
import { DateOf } from '@/components/site/parts/date';
import { PageHeader } from '@/components/site/parts/page-header';
import { NEWS } from '@/content/news';

export const metadata: Metadata = {
  title: 'News',
  description: "What's new in Pawfire: every update, with films of it.",
  alternates: { canonical: '/news' },
};

export default function Page() {
  return (
    <>
      <PageHeader title='News' picture='news'>
        What has changed on the islands, the newest first.
      </PageHeader>
      <div className='shell pt-6 pb-24'>
        {NEWS.map(({ id, date, title, text, film }) => (
          <Arrives
            key={id}
            as='article'
            className='grid gap-x-10 gap-y-2 border-b py-10 last:border-b-0 lg:grid-cols-[13rem_1fr]'
          >
            <DateOf day={date} />
            <div id={id} className='grid max-w-3xl gap-3'>
              <h2 className='text-[1.75rem] leading-tight tracking-tight'>{title}</h2>
              <p className='text-pretty text-muted-foreground'>{text}</p>
              {film && <Clip name={film} className='mt-3 aspect-video w-full rounded-xl object-cover' />}
            </div>
          </Arrives>
        ))}
      </div>
    </>
  );
}
