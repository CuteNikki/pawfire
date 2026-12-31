import { cn } from 'cn';
import { ArrowRight } from 'lucide-react';
import Link from 'next/link';
import type { ReactNode } from 'react';

/** The way to the page that has more of it. */
export const More = ({ href, className, children }: { href: string; className?: string; children: ReactNode }) => (
  <Link
    href={href}
    className={cn(
      'group inline-flex items-center gap-1.5 justify-self-start rounded-lg py-2 font-bold text-ember',
      className,
    )}
  >
    {children}
    <ArrowRight
      aria-hidden
      className='size-4.5 shrink-0 transition-[translate] duration-250 ease-settle group-hover:translate-x-1'
    />
  </Link>
);
