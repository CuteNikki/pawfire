/**
 * Serves the game to phones in the same network, made as it is for everyone. While developing, it's hundreds of files that
 * are a lot bigger, and it runs slower too. Changes are there after loading the page again.
 *
 * It has to be https: Safari runs scripts many times slower on pages that aren't, which takes minutes to load and says
 * nothing about how the game runs for others. The certificate is made here, so the phone asks once whether that's fine.
 */
import { $ } from 'bun';
import { connect, type AddressInfo } from 'node:net';
import { networkInterfaces } from 'node:os';
import { createServer } from 'node:tls';
import { fileURLToPath } from 'node:url';
import { build, preview } from 'vite';

const kept = fileURLToPath(new URL('./node_modules/.phone/', import.meta.url));
const [key, cert] = [Bun.file(`${kept}key.pem`), Bun.file(`${kept}cert.pem`)];
/** How many days a certificate is good for at most, for phones to take it. */
const DAYS = 397;

const PORT = 5173;

/** Where this computer is found in its networks. */
const own = Object.values(networkInterfaces())
  .flatMap((all) => all ?? [])
  .filter(({ family, internal }) => family === 'IPv4' && !internal)
  .map(({ address }) => address);
const names = ['DNS:localhost', ...own.map((address) => `IP:${address}`)];
/** The same one again, or the phone would ask each time. */
const isGood = async () => {
  if (!(await cert.exists()) || !(await key.exists())) return false;
  const { exitCode } = await $`openssl x509 -checkend 0 -noout -in ${cert.name}`.quiet().nothrow();
  return exitCode === 0;
};
if (!(await isGood())) {
  await $`mkdir -p ${kept}`;
  await $`openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -days ${DAYS} -subj /CN=Pawfire -addext ${`subjectAltName=${names.join(',')}`} -addext extendedKeyUsage=serverAuth -keyout ${key.name} -out ${cert.name}`.quiet();
}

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
// Vite's own https doesn't work with Bun, so everything goes through this
const server = await preview({ mode, preview: { host: 'localhost' } });
const inside = (server.httpServer.address() as AddressInfo).port;
createServer({ key: await key.text(), cert: await cert.text() }, (phone) => {
  const game = connect(inside, 'localhost');
  phone.pipe(game).pipe(phone);
  phone.on('error', () => game.destroy());
  game.on('error', () => phone.destroy());
}).listen(PORT, '0.0.0.0', () => {
  for (const address of own) console.log(`  Network: https://${address}:${PORT}/`);
});
