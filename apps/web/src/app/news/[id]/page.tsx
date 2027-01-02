import { ArrowLeft } from 'lucide-react';
import type { Metadata } from 'next';
import Link from 'next/link';
import { notFound } from 'next/navigation';

import { Clip } from '@/components/site/media/clip';
import { About } from '@/components/site/news/about';
import { ArticleCard } from '@/components/site/news/article-card';
import { Changes } from '@/components/site/news/changes';
import { Picture } from '@/components/site/news/picture';
import { Arrives } from '@/components/site/parts/arrives';
import { SectionTitle } from '@/components/site/parts/section';
import { NEWS } from '@/content/news';
import { newest, rems } from '@/lib/pictures';
import { SITE_NAME } from '@/lib/site';

export const generateStaticParams = () => NEWS.map(({ id }) => ({ id }));

async function find(params: PageProps<'/news/[id]'>['params']) {
  const { id } = await params;
  return NEWS.find((article) => article.id === id) ?? notFound();
}

export async function generateMetadata({ params }: PageProps<'/news/[id]'>): Promise<Metadata> {
  const { id, title, text, date } = await find(params);
  return {
    title,
    description: text,
    alternates: { canonical: `/news/${id}` },
    openGraph: {
      type: 'article',
      siteName: SITE_NAME,
      locale: 'en_US',
      publishedTime: date,
      images: [{ url: newest(`/pictures/news/${id}.jpg`), width: 1200, height: 630, alt: title }],
    },
  };
}

/** What its films and pictures take, for `sizes`. */
const WIDTH = `(min-width: 48rem) ${rems(58)}, 110vw`;
/** How many others are below an article. */
const OTHERS = 3;

export default async function Page({ params }: PageProps<'/news/[id]'>) {
  const article = await find(params);
  const { title, text, film, parts = [], changes } = article;
  const others = NEWS.filter((one) => one !== article).slice(0, OTHERS);
  return (
    <div className='pt-(--header)'>
      <article className='shell grid grid-cols-[minmax(0,48rem)] justify-center gap-12 pt-8 pb-16'>
        <header className='greets grid gap-4'>
          <Link
            href='/news'
            className='inline-flex items-center gap-1.5 justify-self-start rounded-lg py-2 font-bold text-ember'
          >
            <ArrowLeft aria-hidden className='size-4.5 shrink-0' />
            All news
          </Link>
          <About article={article} />
          <h1 className='text-page leading-[1.05] tracking-tight'>{title}</h1>
          <p className='text-[1.1875rem] text-pretty text-muted-foreground'>{text}</p>
          {film ? (
            <Clip name={film} sizes={WIDTH} className='mt-4 aspect-video w-full rounded-xl object-cover' />
          ) : (
            <Picture article={article} sizes={WIDTH} className='mt-4 w-full rounded-xl' />
          )}
        </header>
        {parts.map((part) => (
          <Arrives as='section' key={part.title} className='grid gap-3'>
            <h2 className='text-[1.75rem] leading-tight tracking-tight'>{part.title}</h2>
            {[part.text].flat().map((text) => (
              <p key={text} className='text-pretty text-foreground/85'>
                {text}
              </p>
            ))}
            {part.film && (
              <Clip name={part.film} sizes={WIDTH} className='mt-3 aspect-video w-full rounded-xl object-cover' />
            )}
          </Arrives>
        ))}
        {changes && <Changes changes={changes} />}
      </article>
      <section className='shell border-t part'>
        <SectionTitle lines={['More news']} />
        <ul className='grid gap-4 sm:grid-cols-2 lg:grid-cols-3'>
          {others.map((one, i) => (
            <Arrives as='li' key={one.id} turn={i + 1} className='flex max-lg:last:hidden max-sm:last:flex'>
              <ArticleCard article={one} />
            </Arrives>
          ))}
        </ul>
      </section>
    </div>
  );
}
