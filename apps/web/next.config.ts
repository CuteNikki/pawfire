import { createHash } from 'node:crypto';
import { readdirSync, readFileSync } from 'node:fs';
import { relative, resolve } from 'node:path';
import type { NextConfig } from 'next';

/** The repository, whose lockfile and packages this shares. */
const root = resolve(import.meta.dirname, '../..');

const PICTURES = resolve(import.meta.dirname, 'public/pictures');
/** Changes with any of the films and pictures. */
function versionOfPictures() {
  const hash = createHash('sha256');
  const files = readdirSync(PICTURES, { withFileTypes: true, recursive: true }).filter((file) => file.isFile());
  for (const path of files.map((file) => resolve(file.parentPath, file.name)).toSorted())
    hash.update(relative(PICTURES, path)).update(readFileSync(path));
  return hash.digest('hex').slice(0, 10);
}
const isDevelopment = process.env.NODE_ENV === 'development';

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
    // Any `search`, as `newest` puts the version there
    localPatterns: [{ pathname: '/pictures/**' }],
    // Up to what large screens need, which have a place between the usual ones
    deviceSizes: [640, 828, 1080, 1280, 1600, 1920, 2560, 3200],
  },
  env: { PICTURES_VERSION: versionOfPictures() },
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
        source: '/(pictures/.*|logo.svg)',
        headers: [
          {
            key: 'Cache-Control',
            // They do change while they're being made
            value: isDevelopment ? 'no-cache' : 'public, max-age=86400, stale-while-revalidate=604800',
          },
        ],
      },
      // With their version in the address, they have another one once they change
      {
        source: '/pictures/:path*',
        has: [{ type: 'query', key: 'v' }],
        headers: [{ key: 'Cache-Control', value: isDevelopment ? 'no-cache' : 'public, max-age=31536000, immutable' }],
      },
    ]),
};

export default nextConfig;
