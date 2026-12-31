import type { Metadata } from 'next';
import { headers } from 'next/headers';
import { Suspense } from 'react';

import { TextPage } from '@/components/site/parts/text-page';
import { legalText } from '@/lib/texts';

export const metadata: Metadata = {
  title: 'Legal notice',
  description: 'Who runs Pawfire, and how to reach them.',
  alternates: { canonical: '/imprint' },
};

async function Text() {
  // Whoever runs the site is only known once it runs. Links to here fetch this ahead, unlike after connection()
  await headers();
  return <TextPage text={await legalText('imprint')} />;
}

export default function Page() {
  return (
    <Suspense fallback={<div className='h-svh' />}>
      <Text />
    </Suspense>
  );
}
