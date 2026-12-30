// The trailer for the game's page on Steam: bun trailer.ts FILE CLIPS TUNE. CLIPS is where the film tool left its scenes `clip-` with
// KEEP=1 (apps/godot/build/film), and TUNE the music of the home screen, which apps/godot/tools/music/make.sh leaves as build/music/out/home.ogg. It's cut on the bars of the tune, which is quieter
// than usual where something can be heard in the game. Rules: https://partner.steamgames.com/doc/store/trailer
import { existsSync } from 'node:fs';
import { chromium } from 'playwright';

const [TO, CLIPS, TUNE] = process.argv.slice(2);
if (!TO || !CLIPS || !TUNE) throw new Error('bun trailer.ts FILE CLIPS TUNE');

const [WIDTH, HEIGHT, FPS] = [1920, 1080, 30];
const BAR = (60 / 72) * 4;
/**
 * Which bars of the tune: a bar before it begins, its first line, the one that most play, and the one that comes home. The file begins with a bit
 * of its end, in seconds, and one part turns into the next one within `turns`.
 */
const TUNE_BEGINS = 0.1;
const MUSIC = [
  { from: 3, bars: 5 },
  { from: 16, bars: 4 },
  { from: 8, bars: 4 },
];
const TURNS = 0.06;
/** How long films glide into their first moment: GLIDES and SEAM of film.ts, in pictures. */
const usual = 42;
/** Which scene, from which second of it on, for how many bars, how much louder its own sounds are, in dB, and how long it already ran before. */
const CUTS: [scene: string, from: number, bars: number, louder: number, before?: number][] = [
  // Someone comes to the fire at dusk and sits down with the others
  ['evening', 0.2, 2, 10, 0],
  // What they do together
  ['cooking', 1.7, 1, 12],
  ['fishing', 1.9, 1, 14],
  ['characters', BAR / 4, 1, 6, 0],
  ['table', 0.5, 1, 10, 0],
  ['hug', 1.5, 1, 12],
  ['dancing', 0, 1, 6],
  ['crowd', 0, 1, 8, 60],
  // And it gets quiet again
  ['christmas', 1.4, 1, 10, 80],
  ['aurora', 0, 2, 12, 80],
  ['end', 0, 1, 10, 0],
];

/** The name, which comes in at the end. */
const logo = `${CLIPS}/trailer-logo.png`;
const browser = await chromium.launch({ channel: 'chrome', chromiumSandbox: true });
const page = await browser.newPage({ viewport: { width: WIDTH, height: HEIGHT } });
const svg = Buffer.from(await Bun.file(new URL('../logo.svg', import.meta.url).pathname).bytes()).toString('base64');
await page.setContent(
  `<style>body{margin:0}img{position:absolute;left:50%;top:24%;width:1053px;transform:translate(-50%,-50%)}</style><img src="data:image/svg+xml;base64,${svg}">`,
);
await page.evaluate(() => document.images[0]!.decode());
await page.screenshot({ path: logo, omitBackground: true });
await browser.close();

const inputs: string[] = [];
const parts: string[] = [];
let bars = 0;
for (const [i, [scene, from, long, louder, before = usual]] of CUTS.entries()) {
  const file = `${CLIPS}/clip-${scene}`;
  if (!existsSync(`${file}.mkv`) || !existsSync(`${file}.wav`)) throw new Error(`${scene} hasn't been filmed`);
  inputs.push('-i', `${file}.mkv`, '-i', `${file}.wav`);
  // Each ends where the tune does, not a picture later with every cut
  const [start, end] = [Math.round(bars * BAR * FPS), Math.round((bars + long) * BAR * FPS)];
  const first = before + Math.round(from * FPS);
  const seconds = (end - start) / FPS;
  parts.push(
    `[${i * 2}:v]trim=start_frame=${first}:end_frame=${first + end - start},setpts=PTS-STARTPTS,format=gbrp[v${i}]`,
  );
  // Just enough to not click where it's cut
  parts.push(
    `[${i * 2 + 1}:a]atrim=start=${first / FPS}:duration=${seconds},asetpts=PTS-STARTPTS,volume=${louder}dB,afade=t=in:d=0.08,afade=t=out:st=${seconds - 0.15}:d=0.15,apad=whole_dur=${seconds}[a${i}]`,
  );
  bars += long;
}
const seconds = Math.round(bars * BAR * FPS) / FPS;
const end = (bars - 1) * BAR;
const all = CUTS.map((_, i) => `[v${i}][a${i}]`).join('');
const [tune, name] = [CUTS.length * 2, CUTS.length * 2 + 1];
const filter = [
  ...parts,
  `${all}concat=n=${CUTS.length}:v=1:a=1[seen][heard]`,
  `[${name}:v]format=rgba,fade=t=in:st=${end + 0.2}:d=0.5:alpha=1[name]`,
  `[seen][name]overlay=shortest=1:format=gbrp,fade=t=in:d=0.8,fade=t=out:st=${seconds - 0.7}:d=0.7,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p[film]`,
  `[${tune}:a]asplit=${MUSIC.length}${MUSIC.map((_, i) => `[t${i}]`).join('')}`,
  ...MUSIC.map(
    ({ from, bars: long }, i) =>
      `[t${i}]atrim=start=${TUNE_BEGINS + from * BAR}:duration=${long * BAR + (i < MUSIC.length - 1 ? TURNS : 0)},asetpts=PTS-STARTPTS[m${i}]`,
  ),
  ...MUSIC.slice(1).map((_, i) => `[${i ? `j${i}` : 'm0'}][m${i + 1}]acrossfade=d=${TURNS}:c1=tri:c2=tri[j${i + 1}]`),
  `[j${MUSIC.length - 1}]afade=t=in:d=0.05,afade=t=out:st=${seconds - 1.6}:d=1.6[tune]`,
  `[heard][tune]amix=inputs=2:normalize=0,alimiter=limit=0.89:level=0,loudnorm=I=-16:TP=-1.5:LRA=11,aresample=48000[sound]`,
].join(';');
const picture = '-c:v libx264 -preset slow -crf 14 -maxrate 30M -bufsize 60M -profile:v high'.split(' ');
const colors = '-color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv'.split(' ');
const sound = '-c:a aac -b:a 320k -ac 2'.split(' ');
const sources = [...inputs, '-i', TUNE, '-loop', '1', '-framerate', String(FPS), '-i', logo];
const shape = [
  '-filter_complex',
  filter,
  '-map',
  '[film]',
  '-map',
  '[sound]',
  '-t',
  String(seconds),
  '-r',
  String(FPS),
];
const run = Bun.spawn(
  [
    'ffmpeg',
    '-y',
    '-loglevel',
    'error',
    ...sources,
    ...shape,
    ...picture,
    ...colors,
    ...sound,
    '-movflags',
    '+faststart',
    TO,
  ],
  { stdout: 'inherit', stderr: 'inherit' },
);
if (await run.exited) process.exit(1);
console.log(TO, `${seconds.toFixed(1)} s`);
