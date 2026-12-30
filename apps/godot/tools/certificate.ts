// The certificate for phones that tools/serve.ts is opened on. It has to be https: Safari runs scripts many times slower on pages that
// aren't, which says nothing about how the game runs for others. It's made here, so the phone asks once whether that's fine.
import { $ } from 'bun';
import { mkdir } from 'node:fs/promises';
import { networkInterfaces } from 'node:os';

/** How many days a certificate is good for at most, for phones to take it. */
const DAYS = 397;

/** The same one again from that folder, or the phone would ask each time. */
export async function certificateFor(folder: string) {
  const [key, cert] = [`${folder}/key.pem`, `${folder}/cert.pem`];
  const isThere = (await Bun.file(key).exists()) && (await Bun.file(cert).exists());
  if (!isThere || (await $`openssl x509 -checkend 0 -noout -in ${cert}`.quiet().nothrow()).exitCode !== 0) {
    const own = Object.values(networkInterfaces())
      .flatMap((all) => all ?? [])
      .filter(({ family, internal }) => family === 'IPv4' && !internal)
      .map(({ address }) => `IP:${address}`);
    const names = `subjectAltName=${['DNS:localhost', ...own].join(',')}`;
    await mkdir(folder, { recursive: true });
    await $`openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -days ${DAYS} -subj /CN=Pawfire -addext ${names} -addext extendedKeyUsage=serverAuth -keyout ${key} -out ${cert}`.quiet();
  }
  return { key: Bun.file(key), cert: Bun.file(cert) };
}
