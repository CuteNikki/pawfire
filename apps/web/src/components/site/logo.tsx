import { cn } from 'cn';
import Image from 'next/image';

import { SITE_NAME } from '@/lib/site';

/** The name with its paw. */
export const Logo = ({ className }: { className?: string }) => (
  <Image
    src='/logo.svg'
    alt={SITE_NAME}
    width={1049}
    height={250}
    unoptimized
    loading='eager'
    className={cn('h-8.5 w-auto max-xs:h-7.5', className)}
  />
);
