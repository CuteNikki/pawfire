// Whether everyone does exactly the same in several films, by numbers. The films write down what everyone looks like in each picture:
//   POSES=/some/folder PICTURES=/some/folder/ bun tools/film/film.ts hero && bun tools/film/poses.ts /some/folder
import { readdirSync } from 'node:fs';

const folder = process.argv[2];
if (!folder) throw new Error('Which folder?');
/** Less than this can't be seen, in metres, and as a share of a whole turn or stretch: a tenth of a pixel is about a third of a millimetre. */
const SAME = 0.0002;
/** How dark the shadow right below someone is only changes in steps of 0.002, so it depends a little on what was before. That's less than a shade. */
const SHADE = 0.004;
const SHADOW = /(?<="instance_shader_parameters\/strength": )[\d.]+/g;
const NUMBER = /-?\d+(?:\.\d+)?(?:e[-+]?\d+)?/g;

/** What a film has written down: for each picture and everyone in it their face, everything that has numbers, and what's around those. */
async function read(file: string) {
  const all = new Map<string, { face: string; numbers: number[]; shadows: number[]; rest: string }>();
  for (const line of (await Bun.file(`${folder}/${file}`).text()).trimEnd().split('\n')) {
    const [at, who, eyes, mouth, ...more] = line.split(' ');
    const whole = more.join(' ');
    const poses = whole.replace(SHADOW, '#');
    all.set(`${at} ${who}`, {
      face: `${eyes} ${mouth}`,
      numbers: (poses.match(NUMBER) ?? []).map(Number),
      shadows: (whole.match(SHADOW) ?? []).map(Number),
      rest: poses.replace(NUMBER, '#'),
    });
  }
  return all;
}

const files = readdirSync(folder)
  .filter((file) => file.endsWith('.txt'))
  .toSorted();
const first = await read(files[0]!);
console.log(
  `${files[0]}: ${first.size} poses to compare with, of ${[...first.values()][0]!.numbers.length} numbers each`,
);
const furthest = (some: number[], others: number[]) =>
  some.reduce((far, number, i) => Math.max(far, Math.abs(number - others[i]!)), 0);
let isSame = true;
for (const file of files.slice(1)) {
  const other = await read(file);
  let [faces, shapes, poses, most, shade] = [0, 0, 0, 0, 0];
  for (const [key, one] of first) {
    const its = other.get(key);
    if (its?.face !== one.face) faces++;
    if (its?.rest !== one.rest) {
      shapes++;
      continue;
    }
    const apart = furthest(one.numbers, its.numbers);
    if (apart > SAME) poses++;
    most = Math.max(most, apart);
    shade = Math.max(shade, furthest(one.shadows, its.shadows));
  }
  const isLike = !faces && !shapes && !poses && shade < SHADE && other.size === first.size;
  isSame &&= isLike;
  const about = `${faces} other faces, ${poses} other poses, ${shapes} with other parts, at most ${most.toPrecision(2)} apart, shadows ${shade.toPrecision(2)}`;
  console.log(`${isLike ? 'same ' : 'OTHER'} ${file}: ${other.size} poses, ${about}`);
}
process.exit(isSame ? 0 : 1);
