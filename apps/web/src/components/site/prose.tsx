import { cn } from 'cn';
import Link from 'next/link';
import Markdown, { type Components } from 'react-markdown';
import remarkGfm from 'remark-gfm';

import { idOf } from '@/lib/headings';

const COMPONENTS: Components = {
  h1: ({ children }) => <h1 className='text-title leading-tight tracking-tight'>{children}</h1>,
  h2: ({ children }) => (
    <h2 id={idOf(String(children))} className='mt-12 scroll-mt-20 text-2xl leading-tight'>
      {children}
    </h2>
  ),
  p: ({ children }) => <p className='mt-4'>{children}</p>,
  ul: ({ children }) => <ul className='mt-4 list-disc space-y-3 pl-5 marker:text-ember'>{children}</ul>,
  strong: ({ children }) => <strong className='font-extrabold text-foreground'>{children}</strong>,
  em: ({ children }) => <em className='text-base text-muted-foreground not-italic'>{children}</em>,
  code: ({ children }) => (
    <code className='rounded-sm bg-accent px-1.5 py-0.5 text-[0.875em] wrap-break-word'>{children}</code>
  ),
  a: ({ href = '', children }) => (
    <Link href={href} className='rounded-sm font-bold text-ember underline underline-offset-4 hover:no-underline'>
      {children}
    </Link>
  ),
};

const PLUGINS = [remarkGfm];

/** A long text from Markdown. */
export const Prose = ({ text, className }: { text: string; className?: string }) => (
  <div
    className={cn('leading-7 text-pretty wrap-break-word text-foreground/85 [&_:is(h1,h2)]:text-foreground', className)}
  >
    <Markdown remarkPlugins={PLUGINS} components={COMPONENTS}>
      {text}
    </Markdown>
  </div>
);
