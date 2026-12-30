// bun tools/compare/all.ts: writes the values that tests/*.gd compare theirs with, into build/compare
import { readdirSync } from 'node:fs';

const NOT_THESE = ['all.ts', 'write.ts', 'in-memory-stores.ts'];
const files = readdirSync(import.meta.dir).filter(
  (file) => file.endsWith('.ts') && !NOT_THESE.includes(file) && !file.startsWith('run-'),
);
await Promise.all(files.map((file) => import(`./${file}`)));
