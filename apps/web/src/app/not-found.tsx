import Link from 'next/link';

import { CutOut } from '@/components/site/characters/moving';
import { Button } from '@/components/ui/button';
import { LOST } from '@/lib/animals';

export const metadata = { title: 'Page not found' };

export default function NotFound() {
  return (
    <div className='greets shell grid justify-items-center gap-5 pt-[calc(var(--header)+4rem)] pb-24 text-center'>
      <div className='relative w-52'>
        <CutOut {...LOST} alt='A raccoon who shrugs' sizes='16rem' />
      </div>
      <h1 className='text-title leading-tight tracking-tight'>There&apos;s nothing here.</h1>
      <p className='max-w-md text-muted-foreground'>
        The raccoon looked everywhere. The way back to the camp is easier to find.
      </p>
      <Button asChild>
        <Link href='/'>Back to the start</Link>
      </Button>
    </div>
  );
}
