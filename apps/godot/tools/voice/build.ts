// bun tools/voice/build.ts <folder>: makes voices.js, which the page loads for those who use the voice chat.
export async function buildVoices(folder: string) {
  const { outputs } = await Bun.build({
    entrypoints: [`${import.meta.dir}/page.ts`],
    outdir: folder,
    naming: 'voices.js',
    minify: true,
    format: 'iife',
    target: 'browser',
  });
  return outputs[0]!;
}

const [folder] = process.argv.slice(2);
if (import.meta.main && folder) await buildVoices(folder);
