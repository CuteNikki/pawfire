import { cn } from 'cn';

import type { Mark as About } from '@/content/guide';

import { Icon } from './icon';

/** What the game shows next to a name, in its colors: whoever looks after all of it has a filled circle. */
const LOOKS = {
  ring: { back: 'rounded-full bg-mark-blue p-[0.2em] text-background', icon: '' },
  filled: { back: 'text-background', icon: 'scale-110 fill-mark-blue' },
  ember: { back: 'text-ember', icon: '' },
  green: { back: 'text-mark-green', icon: '' },
  quiet: { back: 'text-muted-foreground', icon: '' },
} as const;

export function Mark({ icon, look }: Pick<About, 'icon' | 'look'>) {
  return (
    <span aria-hidden className={cn('grid size-7 place-items-center', LOOKS[look].back)}>
      <Icon name={icon} className={cn('size-full', LOOKS[look].icon)} />
    </span>
  );
}
