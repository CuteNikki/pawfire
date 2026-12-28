// Writes down what every mouth is drawn from in Pawfire, for tools/bakery/faces.gd, which has to run after this.
// bun tools/bakery/mouths.ts
const PAWFIRE = process.env.PAWFIRE ?? `${process.env.HOME}/Code/pawfire`;
const { mouthLayers, MOUTH_SHAPES } = await import(`${PAWFIRE}/apps/game/src/game/mouths.ts`);
const { MOUTHS } = await import(`${PAWFIRE}/packages/shared/src/looks.ts`);

const layers = Object.fromEntries(
	[...MOUTHS, 'teeth'].map((kind: string) => [
		kind,
		Object.fromEntries(MOUTH_SHAPES.map((shape: string) => [shape, mouthLayers(shape, kind)])),
	]),
);
await Bun.write(`${import.meta.dir}/../../raw/characters/mouths.json`, JSON.stringify(layers));
console.log(`${Object.keys(layers).length} mouths in ${MOUTH_SHAPES.length} shapes`);
