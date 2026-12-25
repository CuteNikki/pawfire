import Image from 'next/image';
import Link from 'next/link';

import { Button } from '@/components/ui/button';
import { pictureOf } from '@/lib/animals';

export const metadata = { title: 'Page not found' };

export default function NotFound() {
  return (
    <div className='shell grid justify-items-center gap-5 pt-[calc(var(--header)+4rem)] pb-24 text-center'>
      <Image {...pictureOf('raccoon', 2)} alt='A raccoon' sizes='16rem' loading='eager' className='w-52' />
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
