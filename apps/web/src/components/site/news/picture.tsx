import { cn } from 'cn';
import Image from 'next/image';

import type { Article } from '@/content/news';
import { newest } from '@/lib/pictures';

/** The picture of an article, which says the same as its title. */
export const Picture = ({
  article: { id },
  sizes,
  className,
}: {
  article: Article;
  sizes: string;
  className?: string;
}) => (
  <Image
    src={newest(`/pictures/news/${id}-plain.jpg`)}
    alt=''
    width={1200}
    height={630}
    sizes={sizes}
    className={cn('object-cover', className)}
  />
);
