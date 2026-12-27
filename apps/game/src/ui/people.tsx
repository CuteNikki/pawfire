import { cn } from 'cn';
import { Ellipsis } from 'lucide-react';
import type { ReactNode } from 'react';

import type { Look } from '@campfire/shared';
import { Button } from '@/components/ui/button';

import { Picture } from './picture';
import { ROW, Rows } from './rows';

/** Does something, and shows it if that didn't work. */
export type Run = (action: Promise<boolean>) => void;

/** Someone, with what can be done about them. */
export function Row({
  one: { name, look, portrait },
  mark,
  status,
  buttons,
  children,
}: {
  /** With a picture that was taken already, if they are at the camp. */
  one: { name: string; look: Look | null; portrait?: string | null };
  /** Beside the name. */
  mark?: ReactNode;
  status?: string;
  buttons?: ReactNode;
  children?: ReactNode;
}) {
  return (
    <li className={cn(ROW, 'grid grid-cols-1 gap-2')}>
      <div className='flex items-center gap-3'>
        <span className='size-10 shrink-0 overflow-hidden rounded-full bg-accent'>
          {portrait ? <img src={portrait} alt='' className='size-full' /> : look && <Picture look={look} />}
        </span>
        <div className='min-w-0 flex-1 leading-snug'>
          <p className='flex items-center gap-1.5 font-bold'>
            <span className='truncate'>{name}</span>
            {mark}
          </p>
          {status && <p className='line-clamp-2 text-sm wrap-anywhere text-muted-foreground'>{status}</p>}
        </div>
        {buttons}
      </div>
      {children}
    </li>
  );
}

export function MoreButton({ name, open, onClick }: { name: string; open: boolean; onClick: () => void }) {
  return (
    <Button
      type='button'
      variant='ghost'
      size='icon'
      className='rounded-full'
      aria-label={`More about ${name}`}
      title='More'
      aria-expanded={open}
      onClick={onClick}
    >
      <Ellipsis />
    </Button>
  );
}

/** In place of a list with nobody in it. */
export const Nobody = ({ children }: { children: string }) => (
  <li className={cn(ROW, 'text-sm text-muted-foreground')}>{children}</li>
);

/** A few of them, or nothing at all. */
export function Section({ title, children }: { title: string; children: ReactNode[] }) {
  if (!children.length) return null;
  return (
    <Rows list title={title}>
      {children}
    </Rows>
  );
}
