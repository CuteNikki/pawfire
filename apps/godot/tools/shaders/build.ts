// bun tools/shaders/build.ts <folder>: puts what the page (tools/page/shell.html) loads next to the game there: shaders.js and
// shaders.bin, its pictures and its font. What's in made/shaders.bin comes from tools/shaders/record.ts.
import { Glob } from 'bun';

const PAGE = `${import.meta.dir}/../page`;
const FONT = 'fredoka-latin.woff2';
export async function buildShaders(folder: string) {
  await Bun.write(`${folder}/shaders.bin`, Bun.file(`${import.meta.dir}/../../made/shaders.bin`));
  for (const name of new Glob('*.{svg,png,jpg}').scanSync(PAGE))
    await Bun.write(`${folder}/${name}`, Bun.file(`${PAGE}/${name}`));
  await Bun.write(`${folder}/${FONT}`, Bun.file(`${import.meta.dir}/../../made/ui/fonts/${FONT}`));
  await Bun.build({
    entrypoints: [`${import.meta.dir}/page.ts`],
    outdir: folder,
    naming: 'shaders.js',
    minify: true,
    format: 'iife',
    target: 'browser',
  });
}

const [folder] = process.argv.slice(2);
if (import.meta.main && folder) await buildShaders(folder);
