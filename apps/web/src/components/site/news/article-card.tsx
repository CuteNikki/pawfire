import { cn } from 'cn';
import Link from 'next/link';

import type { Article } from '@/content/news';
import { rems } from '@/lib/pictures';

import { About } from './about';
import { Picture } from './picture';

/** An article in a list of them. The first one is large. */
export const ArticleCard = ({ article, isFirst }: { article: Article; isFirst?: boolean }) => (
  <Link
    href={`/news/${article.id}`}
    className={cn('group flex flex-1 flex-col overflow-hidden card-link', isFirst && 'lg:flex-row')}
  >
    <Picture
      article={article}
      sizes={`(min-width: 64rem) ${rems(isFirst ? 50 : 26)}, 100vw`}
      className={cn('aspect-1200/630 w-full shrink-0', isFirst && 'lg:w-7/12')}
    />
    <div className={cn('grid content-start gap-3 p-6', isFirst && 'lg:content-center lg:p-9')}>
      <About article={article} />
      <h2 className={cn('leading-tight', isFirst ? 'text-title tracking-tight' : 'text-[1.4rem]')}>{article.title}</h2>
      <p className={cn('text-pretty text-muted-foreground', isFirst ? 'line-clamp-6' : 'line-clamp-3 text-base')}>
        {article.text}
      </p>
    </div>
  </Link>
);
