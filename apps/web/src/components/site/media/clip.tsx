import { cn } from 'cn';
import Image from 'next/image';

import { BY_DAY_AND_NIGHT, FILMS, type Film as Name } from '@/content/facts';
import { newest, rems } from '@/lib/pictures';

import { Film } from './film';
import { Scene } from './scene';
import { SceneFilm } from './scene-film';

/** Where the faces are, for those that are cut to another shape. */
const FACES: Partial<Record<Name, string>> = {
  christmas: 'object-[50%_90%]',
  crowd: 'object-[50%_75%]',
  talking: 'object-[50%_40%]',
  cooking: 'object-[50%_60%]',
  swimming: 'object-[50%_90%]',
  'fishing-fight': 'object-[40%_50%]',
};

/** How wide the films get in a row, in `rem`, with what's cut off: these are wider than the others. */
const WIDTHS: Partial<Record<Name, number>> = { 'sea-weather': 76, 'fishing-fight': 76, talking: 76, dock: 68 };

/** Cut like the box around it. */
const FILLS = 'absolute inset-0 size-full [object-fit:inherit] object-[inherit]';

interface Props {
  name: Name;
  /** For one that isn't in a row with others. */
  sizes?: string;
  className?: string;
}

/**
 * One of the films in public/pictures on top of its first picture, which says what it shows for those who can't see it.
 * The picture isn't the film's own `poster`: Safari loads all of those at once, and there's only one size of each.
 */
export const Clip = ({ name, sizes = `(min-width: 64rem) ${rems(WIDTHS[name] ?? 50)}, 120vw`, className }: Props) => (
  <div className={cn('relative overflow-clip object-cover', className, FACES[name])}>
    {BY_DAY_AND_NIGHT.includes(name) ? (
      <>
        <Scene name={name} alt={FILMS[name]} sizes={sizes} className={FILLS} />
        <SceneFilm name={name} hasSmall onlyInMiddle className={FILLS} />
      </>
    ) : (
      <>
        <Image fill src={newest(`/pictures/${name}.webp`)} alt={FILMS[name]} sizes={sizes} className={FILLS} />
        <Film aria-hidden wide={`/pictures/${name}`} hasSmall onlyInMiddle className={FILLS} />
      </>
    )}
  </div>
);
