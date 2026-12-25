import { cn } from 'cn';

/** The name with its paw. Set its height, the width follows. */
export function Logo({ className }: { className?: string }) {
  return (
    <img
      src='/logo.svg'
      alt='Pawfire'
      width={1049}
      height={250}
      draggable={false}
      className={cn('w-auto', className)}
    />
  );
}
