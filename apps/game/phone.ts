/**
 * Serves the game to phones in the same network, made as it is for everyone. While developing, it's hundreds of files that
 * are a lot bigger, which a phone waits minutes for, and it runs slower too. Changes are there after loading the page again.
 */
import { build, preview } from 'vite';

const mode = 'phone';
const builds = await build({
  mode,
  build: { watch: {}, chunkSizeWarningLimit: Infinity, reportCompressedSize: false },
});
if (!('on' in builds)) throw new Error('This only builds once');
await new Promise<void>((done) => {
  builds.on('event', ({ code }) => {
    if (code === 'END') done();
  });
});
const server = await preview({ mode, preview: { port: 5173, strictPort: true, host: true } });
server.printUrls();
