import type { MetadataRoute } from 'next';

import { NEWS } from '@/content/news';
import { DOWNLOAD_PAGE, LEGAL_PAGES, PAGES, RULES_PAGE, SITE_URL } from '@/lib/site';

export default function sitemap(): MetadataRoute.Sitemap {
  const pages = [...PAGES, DOWNLOAD_PAGE, RULES_PAGE, ...LEGAL_PAGES].map(({ href }) => href);
  const articles = NEWS.map(({ id }) => `/news/${id}`);
  return ['', ...pages, ...articles].map((path) => ({ url: `${SITE_URL}${path}` }));
}
