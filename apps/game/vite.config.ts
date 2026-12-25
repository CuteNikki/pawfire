import { fileURLToPath } from 'node:url';
import tailwindcss from '@tailwindcss/vite';
import react from '@vitejs/plugin-react';
import { defineConfig, type Plugin } from 'vite';

/** The picture in link previews needs a whole address, so it's only there when building with one: PUBLIC_URL=https://... */
function linkPreview(address = process.env.PUBLIC_URL): Plugin {
  return {
    name: 'link-preview',
    transformIndexHtml() {
      if (!address) return [];
      const picture = new URL('/share.jpg', address).href;
      const property = (name: string, content: string) => ({ tag: 'meta', attrs: { property: name, content } });
      return [
        property('og:url', new URL('/', address).href),
        property('og:image', picture),
        property('og:image:width', '1200'),
        property('og:image:height', '630'),
        property('og:image:alt', 'The Pawfire logo under northern lights'),
        { tag: 'meta', attrs: { name: 'twitter:card', content: 'summary_large_image' } },
      ];
    },
  };
}

/** Where the game server is while developing. */
const GAME = process.env.GAME_PORT ?? '3002';

export default defineConfig({
  plugins: [react(), tailwindcss(), linkPreview()],
  resolve: { alias: { '@': fileURLToPath(new URL('./src', import.meta.url)) } },
  server: {
    port: 5173,
    strictPort: true,
    // For trying it on a phone in the same network
    host: process.env.LAN === '1',
    // The game server, on the page's own address as it is behind a reverse proxy
    proxy: { '/ws': { target: `ws://localhost:${GAME}`, ws: true }, '/api': `http://localhost:${GAME}` },
  },
});
