import type { ComponentProps } from 'react';

import { Button } from '@/components/ui/button';

/** Floats over the world, in a corner. */
export function RoundButton({ label, ...props }: { label: string } & ComponentProps<typeof Button>) {
  return (
    <Button
      variant='secondary'
      size='icon'
      className='pointer-events-auto relative rounded-full bg-card shadow-md'
      aria-label={label}
      title={label}
      {...props}
    />
  );
}
