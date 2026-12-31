import { cn } from 'cn';

/** Where a picture ends and the page begins. */
export const Hills = ({ className }: { className?: string }) => (
  <svg
    viewBox='0 0 1440 150'
    preserveAspectRatio='none'
    aria-hidden
    className={cn('absolute inset-x-0 -bottom-px w-full fill-background', className)}
  >
    <path d='M0 62C210 14 420 20 690 62s520 44 750-14v102H0Z' opacity='0.45' />
    <path d='M0 92c260-44 500-34 760-4s470 22 680-18v80H0Z' />
  </svg>
);
