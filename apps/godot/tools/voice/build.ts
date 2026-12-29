// bun tools/voice/build.ts <folder>: makes voices.js, which the page loads for those who use the voice chat. LiveKit's library is
// the one that Pawfire has.
const PAWFIRE = `${import.meta.dir}/../../../pawfire/apps/game`;

export async function buildVoices(folder: string) {
  const { outputs } = await Bun.build({
    entrypoints: [`${import.meta.dir}/page.ts`],
    outdir: folder,
    naming: 'voices.js',
    minify: true,
    format: 'iife',
    target: 'browser',
    plugins: [
      {
        name: 'livekit',
        setup: (build) =>
          void build.onResolve({ filter: /^livekit-client$/ }, () => ({ path: Bun.resolveSync('livekit-client', PAWFIRE) })),
      },
    ],
  });
  return outputs[0]!;
}

const [folder] = process.argv.slice(2);
if (import.meta.main && folder) await buildVoices(folder);
