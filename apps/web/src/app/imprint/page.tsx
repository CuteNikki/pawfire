import type { Metadata } from 'next';
import { connection } from 'next/server';
import { Suspense } from 'react';

import { TextPage } from '@/components/site/text-page';
import { legalText } from '@/lib/texts';

export const metadata: Metadata = {
  title: 'Legal notice',
  description: 'Who runs Pawfire, and how to reach them.',
  alternates: { canonical: '/imprint' },
};

async function Text() {
  // Whoever runs the site is only known once it runs
  await connection();
  return <TextPage text={await legalText('imprint')} />;
}

export default function Page() {
  return (
    <Suspense fallback={<div className='h-svh' />}>
      <Text />
    </Suspense>
  );
}
