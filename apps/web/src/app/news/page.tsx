import type { Metadata } from 'next';

import { ArticleCard } from '@/components/site/news/article-card';
import { Arrives } from '@/components/site/parts/arrives';
import { PageHeader } from '@/components/site/parts/page-header';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { NEWS } from '@/content/news';

export const metadata: Metadata = {
  title: 'News',
  description: "What's new in Pawfire: every update with all that changed, and other news.",
  alternates: { canonical: '/news' },
};

const ALL = 'all';
const LISTS = [
  { id: ALL, title: 'All', articles: NEWS },
  { id: 'updates', title: 'Updates', articles: NEWS.filter(({ kind }) => kind === 'update') },
  { id: 'news', title: 'News', articles: NEWS.filter(({ kind }) => kind === 'news') },
];

/** On wide screens, below the first one, which is as wide as all of them. */
const COLUMNS = 3;
const LIST = 'grid gap-4 sm:grid-cols-2 lg:grid-cols-3';
const ITEM = 'flex first:col-span-full';

export default function Page() {
  return (
    <>
      <PageHeader title='News' picture='news'>
        What has changed on the islands, and what else there is to tell.
      </PageHeader>
      <Tabs defaultValue='all' className='shell grid gap-6 pt-10 pb-24'>
        <TabsList aria-label='Which ones to show'>
          {LISTS.map(({ id, title }) => (
            <TabsTrigger key={id} value={id}>
              {title}
            </TabsTrigger>
          ))}
        </TabsList>
        {LISTS.map(({ id: list, articles }) => (
          // The first list stays in the page, for its cards to arrive only once. The others are there right away, as with all tabs
          <TabsContent
            key={list}
            value={list}
            forceMount={list === ALL || undefined}
            className='data-[state=inactive]:hidden'
          >
            <ul className={LIST}>
              {articles.map((article, i) =>
                list === ALL ? (
                  // Links to a place on this page are from before each one had a page
                  <Arrives
                    as='li'
                    key={article.id}
                    id={article.id}
                    turn={i && ((i - 1) % COLUMNS) + 1}
                    className={ITEM}
                  >
                    <ArticleCard article={article} isFirst={i === 0} />
                  </Arrives>
                ) : (
                  <li key={article.id} className={ITEM}>
                    <ArticleCard article={article} isFirst={i === 0} />
                  </li>
                ),
              )}
            </ul>
          </TabsContent>
        ))}
      </Tabs>
    </>
  );
}
