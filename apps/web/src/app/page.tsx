import type { Metadata } from 'next';
import { cacheLife } from 'next/cache';

import { Animals } from '@/components/site/home/animals';
import { Devices } from '@/components/site/home/devices';
import { Hero } from '@/components/site/home/hero';
import { Latest } from '@/components/site/home/latest';
import { Outside } from '@/components/site/home/outside';
import { Questions } from '@/components/site/home/questions';
import { Together } from '@/components/site/home/together';
import { Ending } from '@/components/site/parts/ending';
import { seasonOf } from '@/lib/seasons';

export const metadata: Metadata = { alternates: { canonical: '/' } };

export default async function HomePage() {
  'use cache';
  // For the season to change on its own
  cacheLife('days');

  return (
    <>
      <Hero season={seasonOf(new Date())} />
      <Animals />
      <Together />
      <Outside />
      <Devices />
      <Latest />
      <Questions />
      <Ending />
    </>
  );
}
