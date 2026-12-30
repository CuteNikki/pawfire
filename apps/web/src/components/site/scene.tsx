import { cn } from 'cn';
import Image, { type ImageProps } from 'next/image';

import { newest } from '@/lib/pictures';

/** One of the places the pages begin with, by day on light pages and by night on dark ones. */
export const Scene = ({
  name,
  className,
  ...props
}: { name: string } & Omit<ImageProps, 'src' | 'fill' | 'loading' | 'width' | 'height'>) =>
  // One of them is hidden, and isn't loaded then
  (['day', 'night'] as const).map((time) => (
    <Image
      key={time}
      src={newest(`/pictures/page-${name}-${time}.webp`)}
      width={2880}
      height={1200}
      loading='lazy'
      className={cn('object-cover', className, time === 'day' ? 'dark:hidden' : 'not-dark:hidden')}
      {...props}
    />
  ));
