import { readFile } from 'node:fs/promises';
import path from 'node:path';
import type { Metadata } from 'next';

import { TextPage } from '@/components/site/parts/text-page';

export const metadata: Metadata = {
  title: 'Credits',
  description: 'Whose sounds and tools Pawfire is made with.',
  alternates: { canonical: '/credits' },
};

export default async function Page() {
  'use cache';
  return <TextPage text={await readFile(path.join(process.cwd(), 'legal/credits.md'), 'utf8')} />;
}
