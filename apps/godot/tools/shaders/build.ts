// bun tools/shaders/build.ts <folder>: puts shaders.js and shaders.bin there, which the page loads next to the game. What's in
// made/shaders.bin comes from tools/shaders/record.ts.
export async function buildShaders(folder: string) {
  await Bun.build({ entrypoints: [`${import.meta.dir}/page.ts`], outdir: folder, naming: 'shaders.js', minify: true, format: 'iife', target: 'browser' });
  const recorded = Bun.file(`${import.meta.dir}/../../made/shaders.bin`);
  if (await recorded.exists()) await Bun.write(`${folder}/shaders.bin`, recorded);
}

const [folder] = process.argv.slice(2);
if (import.meta.main && folder) await buildShaders(folder);
