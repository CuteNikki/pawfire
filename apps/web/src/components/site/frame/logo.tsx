import { cn } from 'cn';
import Image from 'next/image';

import { SITE_NAME } from '@/lib/site';

/** The name with its paw. */
export const Logo = ({ className }: { className?: string }) => (
  <Image
    src='/logo.svg'
    alt={SITE_NAME}
    width={1063}
    height={282}
    unoptimized
    loading='eager'
    className={cn('h-9.5 w-auto max-xs:h-8', className)}
  />
);
