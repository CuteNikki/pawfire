import { cn } from 'cn';
import Image, { type ImageProps } from 'next/image';

import { newest } from '@/lib/pictures';

/** A film's first picture, `name-day` or `name-night`: a place of the game, by day on light pages and by night on dark ones. */
export const Scene = ({
  name,
  className,
  ...props
}: { name: string } & Omit<ImageProps, 'src' | 'fill' | 'loading' | 'width' | 'height'>) =>
  // One of them is hidden, and isn't loaded then
  (['day', 'night'] as const).map((time) => (
    <Image
      key={time}
      src={newest(`/pictures/${name}-${time}.webp`)}
      width={2560}
      height={1270}
      loading='lazy'
      className={cn('object-cover', className, time === 'day' ? 'dark:hidden' : 'not-dark:hidden')}
      {...props}
    />
  ));
