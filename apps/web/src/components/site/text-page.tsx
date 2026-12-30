import { idOf, titlesOf } from '@/lib/headings';

import { WithContents } from './contents';
import { Prose } from './prose';

/** A long text, with its parts listed beside it where there's room. */
export const TextPage = ({ text }: { text: string }) => (
  <WithContents parts={titlesOf(text).map((title) => ({ id: idOf(title), title }))}>
    <article className='max-w-3xl'>
      <Prose text={text} />
    </article>
  </WithContents>
);
