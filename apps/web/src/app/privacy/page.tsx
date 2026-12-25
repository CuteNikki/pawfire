import type { Metadata } from 'next';
import { connection } from 'next/server';
import { Suspense } from 'react';

import { TextPage } from '@/components/site/text-page';
import { legalText } from '@/lib/texts';

export const metadata: Metadata = {
  title: 'Privacy',
  description: 'What Pawfire stores about you, why, and for how long.',
  alternates: { canonical: '/privacy' },
};

async function Text() {
  // Whoever runs the site is only known once it runs
  await connection();
  return <TextPage text={await legalText('privacy')} />;
}

export default function Page() {
  return (
    <Suspense fallback={<div className='h-svh' />}>
      <Text />
    </Suspense>
  );
}
