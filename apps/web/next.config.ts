import { resolve } from 'node:path';
import type { NextConfig } from 'next';

/** The repository, whose lockfile and packages this shares. */
const root = resolve(import.meta.dirname, '../..');

const nextConfig: NextConfig = {
  // A server of its own, with only the files it needs, for the Docker image
  output: 'standalone',
  outputFileTracingRoot: root,
  // Read while the site runs
  outputFileTracingIncludes: { '/*': ['./legal/*.md'] },
  turbopack: { root },
  cacheComponents: true,
  partialPrefetching: true,
  reactCompiler: true,
  images: {
    // Flat colors and thin lines show it early when a picture is compressed a lot
    qualities: [88],
    // Up to what large screens need, which have a place between the usual ones
    deviceSizes: [640, 828, 1080, 1280, 1600, 1920, 2560, 3200],
  },
  // Nobody needs to know what it's built with
  poweredByHeader: false,

  headers: () =>
    Promise.resolve([
      {
        source: '/:path*',
        headers: [
          { key: 'Content-Security-Policy', value: "frame-ancestors 'none'" },
          { key: 'X-Content-Type-Options', value: 'nosniff' },
          { key: 'Referrer-Policy', value: 'strict-origin-when-cross-origin' },
        ],
      },
      // They nearly never change, and each page would ask whether they did
      {
        source: '/pictures/:path*',
        headers: [{ key: 'Cache-Control', value: 'public, max-age=86400, stale-while-revalidate=604800' }],
      },
    ]),
};

export default nextConfig;
