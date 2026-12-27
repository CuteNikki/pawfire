// Can Pawfire's own code build animals and islands without a browser, and how long does it take?
Reflect.set(globalThis, 'document', { createElement: () => ({ getContext: () => null, style: {}, append() {}, classList: { add() {}, toggle() {} } }) });
const PAWFIRE = `${import.meta.dir}/../../../pawfire`;
const G = `${PAWFIRE}/apps/game/src/game`;
const three = await import(`${PAWFIRE}/apps/game/node_modules/three`);
const { randomLook, createRandom, SPECIES, landOf, EVERYONES_CAMP } = await import(`${PAWFIRE}/packages/shared/src/index.ts`);
const { Cat } = await import(`${G}/cat.ts`);
const { moveTo } = await import(`${G}/here.ts`);
const took = (from: number) => `${Math.round(performance.now() - from)} ms`;
const size = (root: any) => { const seen = new Set(); let meshes = 0, triangles = 0, bytes = 0; const materials = new Map<string, number>(); root.traverse((o: any) => { if (!o.isMesh && !o.isPoints) return; meshes++; const g = o.geometry; triangles += ((g.index?.count ?? g.attributes.position?.count ?? 0) / 3) * (o.isInstancedMesh ? o.count : 1); for (const m of [o.material].flat()) { const key = `${m.type} ${m.customProgramCacheKey?.()?.slice(0, 40)}`; materials.set(key, (materials.get(key) ?? 0) + 1); } if (o.isInstancedMesh) bytes += o.count * 64; if (seen.has(g)) return; seen.add(g); for (const a of Object.values(g.attributes) as any[]) bytes += a.array?.byteLength ?? 0; bytes += g.index?.array.byteLength ?? 0; }); return { meshes, shapes: seen.size, triangles: Math.round(triangles), mb: +(bytes / 1e6).toFixed(1), materials }; };
let from = performance.now(); moveTo(landOf(EVERYONES_CAMP)); console.log('land of everyone', took(from));
const random = createRandom(5);
for (const species of SPECIES) { from = performance.now(); try { const cat = new Cat({ ...randomLook(random), species }); const { materials, ...rest } = size(cat.root); console.log(species, took(from), JSON.stringify(rest)); if (species === SPECIES[0]) console.log([...materials.keys()].join(' | ')); } catch (error) { console.log(species, 'FAILED', String(error).slice(0, 200)); } }
from = performance.now(); const again = new Cat(randomLook(random)); console.log('one more, its species known', took(from));
void again;
const { Island } = await import(`${G}/island.ts`);
for (const land of [landOf(EVERYONES_CAMP), landOf({ ...EVERYONES_CAMP, seed: 123456 }), landOf({ ...EVERYONES_CAMP, size: 'small', seed: 7 })]) { from = performance.now(); try { moveTo(land); const island = new Island(); const { materials, ...rest } = size(island.root); console.log('island', took(from), JSON.stringify(rest), materials.size, 'kinds of material'); if (land === landOf(EVERYONES_CAMP)) void 0; if ([...materials].length) console.log([...materials].map(([k, n]) => `${n}x ${k}`).join(' | ').slice(0, 900)); } catch (error) { console.log('island FAILED', (error as Error).stack?.slice(0, 600)); } }
process.exit();
