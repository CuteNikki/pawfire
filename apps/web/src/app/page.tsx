import { cacheLife } from 'next/cache';

import { Animals } from '@/components/site/animals';
import { Devices } from '@/components/site/devices';
import { Ending } from '@/components/site/ending';
import { Hero } from '@/components/site/hero';
import { Latest } from '@/components/site/latest';
import { Questions } from '@/components/site/questions';
import { Together } from '@/components/site/together';
import { seasonOf } from '@/lib/seasons';

export default async function HomePage() {
  'use cache';
  // For the season to change on its own
  cacheLife('days');

  return (
    <>
      <Hero season={seasonOf(new Date())} />
      <Animals />
      <Together />
      <Devices />
      <Latest />
      <Questions />
      <Ending />
    </>
  );
}
