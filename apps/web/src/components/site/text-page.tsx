import { idOf, titlesOf } from '@/lib/headings';

import { Prose } from './prose';

/** A long text, with its parts listed beside it where there's room. */
export const TextPage = ({ text }: { text: string }) => (
  <div className='shell grid grid-cols-1 gap-x-16 pt-[calc(var(--header)+4rem)] pb-24 lg:grid-cols-[14rem_1fr]'>
    <nav aria-label='On this page' className='max-lg:hidden'>
      <ul className='sticky top-24 grid gap-0.5 text-base'>
        {titlesOf(text).map((title) => (
          <li key={title}>
            <a
              href={`#${idOf(title)}`}
              className='block rounded-lg py-1.5 text-muted-foreground transition-colors hover:text-foreground'
            >
              {title}
            </a>
          </li>
        ))}
      </ul>
    </nav>
    <article className='max-w-3xl min-w-0'>
      <Prose text={text} />
    </article>
  </div>
);
