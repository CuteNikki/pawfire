import type { MetadataRoute } from 'next';

import { DOWNLOAD_PAGE, LEGAL_PAGES, PAGES, RULES_PAGE, SITE_URL } from '@/lib/site';

export default function sitemap(): MetadataRoute.Sitemap {
  const pages = [...PAGES, DOWNLOAD_PAGE, RULES_PAGE, ...LEGAL_PAGES].map(({ href }) => href);
  return ['', ...pages].map((path) => ({ url: `${SITE_URL}${path}` }));
}
