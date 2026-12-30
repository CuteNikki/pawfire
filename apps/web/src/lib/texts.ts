import 'server-only';

import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { cacheLife } from 'next/cache';

/** A new line within a paragraph. */
const BREAK = '\\\n';

/**
 * One of the legal texts, as Markdown. Who runs the site is left open in them, as they're in a public repository: that
 * comes from the settings. The line of a detail that isn't set is left out.
 */
export async function legalText(name: 'imprint' | 'privacy' | 'terms') {
  'use cache';
  // Only a restart changes it, which forgets it
  cacheLife('max');

  const text = await readFile(path.join(process.cwd(), 'legal', `${name}.md`), 'utf8');
  const details = {
    name: process.env['LEGAL_NAME'],
    address: process.env['LEGAL_ADDRESS'],
    email: process.env['LEGAL_EMAIL'],
    phone: process.env['LEGAL_PHONE'],
    hosting: process.env['LEGAL_HOSTING'],
    backups: process.env['LEGAL_BACKUPS'],
  };
  return Object.entries(details).reduce((filled, [detail, value]) => {
    if (!value) return filled.replace(new RegExp(`(\\\\\\n)?.*\\{${detail}\\}.*`, 'g'), '');
    const lines = value.split(';').map((line) => line.trim());
    return filled.replaceAll(`{${detail}}`, () => lines.join(BREAK));
  }, text);
}
