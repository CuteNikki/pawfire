import { cn } from 'cn';
import Image from 'next/image';

import { SITE_NAME } from '@/lib/site';

/** The name with its paw, for light and for dark pages. */
export function Logo({ className }: { className?: string }) {
  const size = { width: 1049, height: 250, className: cn('h-10.5 w-auto max-xs:h-8', className) };
  return (
    <>
      <Image
        {...size}
        className={cn(size.className, 'dark:hidden')}
        src='/logo.svg'
        alt={SITE_NAME}
        unoptimized
        loading='eager'
      />
      <Image
        {...size}
        className={cn(size.className, 'not-dark:hidden')}
        src='/logo-dark.svg'
        alt={SITE_NAME}
        unoptimized
        loading='eager'
      />
    </>
  );
}
