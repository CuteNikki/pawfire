import type { Metadata } from 'next';
import { headers } from 'next/headers';
import { Suspense } from 'react';

import { TextPage } from '@/components/site/parts/text-page';
import { legalText } from '@/lib/texts';

export const metadata: Metadata = {
  title: 'Terms',
  description: 'What you agree to when you sign in to Pawfire.',
  alternates: { canonical: '/terms' },
};

async function Text() {
  // Whoever runs the site is only known once it runs. Links to here fetch this ahead, unlike after connection()
  await headers();
  return <TextPage text={await legalText('terms')} />;
}

export default function Page() {
  return (
    <Suspense fallback={<div className='h-svh' />}>
      <Text />
    </Suspense>
  );
}
