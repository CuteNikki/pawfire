import type { Metadata } from 'next';
import { headers } from 'next/headers';
import { Suspense } from 'react';

import { TextPage } from '@/components/site/parts/text-page';
import { legalText } from '@/lib/texts';

export const metadata: Metadata = {
  title: 'Privacy',
  description: 'What Pawfire stores about you, why, and for how long.',
  alternates: { canonical: '/privacy' },
};

async function Text() {
  // Whoever runs the site is only known once it runs. Links to here fetch this ahead, unlike after connection()
  await headers();
  return <TextPage text={await legalText('privacy')} />;
}

export default function Page() {
  return (
    <Suspense fallback={<div className='h-svh' />}>
      <Text />
    </Suspense>
  );
}
