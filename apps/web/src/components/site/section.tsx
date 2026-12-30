import { cn } from 'cn';
import type { ReactNode } from 'react';

import { Arrives } from './arrives';
import { More } from './more';

/** The heading of a part of the page. Lines are broken where it says so. */
export function SectionTitle({
  lines,
  children,
  more,
  className,
}: {
  lines: string[];
  children?: ReactNode;
  /** Where there's more of it. */
  more?: { href: string; title: string };
  className?: string;
}) {
  return (
    <Arrives className={cn('mb-10 grid gap-4', className)}>
      <h2 className='text-title leading-[1.1] tracking-tight'>
        {lines.map((line) => (
          <span key={line} className='block'>
            {line}{' '}
          </span>
        ))}
      </h2>
      {children && <p className='max-w-136 text-[1.1875rem] text-muted-foreground'>{children}</p>}
      {more && <More href={more.href}>{more.title}</More>}
    </Arrives>
  );
}
