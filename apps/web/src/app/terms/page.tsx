import type { Metadata } from 'next';
import { headers } from 'next/headers';

import { TextPage } from '@/components/site/parts/text-page';
import { legalText } from '@/lib/texts';

export const metadata: Metadata = {
  title: 'Terms',
  description: 'What you agree to when you sign in to Pawfire.',
  alternates: { canonical: '/terms' },
};

/** All of it at once, for those without scripts as well: nothing is there yet that could be shown before. */
export const instant = false;

export default async function Page() {
  // Whoever runs the site is only known once it runs. Links to here fetch this ahead, unlike after connection()
  await headers();
  return <TextPage text={await legalText('terms')} />;
}
