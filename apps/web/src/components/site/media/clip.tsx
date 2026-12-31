import { cn } from 'cn';
import type { ComponentProps } from 'react';

import { FILMS, type Film as Name } from '@/content/facts';
import { newest } from '@/lib/pictures';

import { Film } from './film';

/** Where the faces are, for those that are cut to another shape. */
const FACES: Partial<Record<Name, string>> = {
  christmas: 'object-[50%_90%]',
  crowd: 'object-[50%_75%]',
  cooking: 'object-[50%_60%]',
};

/** One of the films in public/pictures, with what it shows for those who can't see it. */
export const Clip = ({
  name,
  className,
  ...props
}: { name: Name } & Omit<ComponentProps<typeof Film>, 'wide' | 'poster'>) => (
  <Film
    wide={`/pictures/${name}`}
    hasSmall
    onlyInMiddle
    poster={newest(`/pictures/${name}.webp`)}
    aria-label={FILMS[name]}
    className={cn(className, FACES[name])}
    {...props}
  />
);
