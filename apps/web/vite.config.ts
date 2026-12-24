import { fileURLToPath } from 'node:url';
import tailwindcss from '@tailwindcss/vite';
import react from '@vitejs/plugin-react';
import { defineConfig } from 'vite';

export default defineConfig({
  plugins: [react(), tailwindcss()],
  resolve: { alias: { '@': fileURLToPath(new URL('./src', import.meta.url)) } },
  server: {
    port: 5173,
    strictPort: true,
    // For trying it on a phone in the same network
    host: process.env.LAN === '1',
    // The game server, on the page's own address as it is behind a reverse proxy
    proxy: { '/ws': { target: 'ws://localhost:3002', ws: true } },
  },
});
