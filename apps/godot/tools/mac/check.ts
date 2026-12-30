// bun tools/mac/check.ts Pawfire.app: whether a Mac would find everything as it was signed, as nobody here has one to try it. It works out
// all hashes again: those of the program's own pages, of Info.plist and of every other file. Whether the game runs there, only a Mac can tell.
import { readdirSync } from 'node:fs';

const app = process.argv[2]!;
const wrong: string[] = [];
const is = (right: boolean, what: string) => right || wrong.push(what);
const sha256 = (bytes: Uint8Array) => new Bun.CryptoHasher('sha256').update(bytes).digest('hex');
const read = async (path: string) => Buffer.from(await Bun.file(`${app}/Contents/${path}`).bytes());

// Numbers of Apple's files: mach-o/fat.h, mach-o/loader.h and kern/cs_blobs.h
const FAT = 0xcafebabe;
const MACHO = 0xfeedfacf;
const CHIPS: Record<number, string> = { 0x1000007: 'Intel', 0x100000c: 'Apple silicon' };
const SIGNATURE = 0x1d;
const [PAGES, REQUIREMENTS, ENTITLEMENTS] = [0xfade0c02, 0xfade0c01, 0xfade7171];
const SHA256 = 2;
const ADHOC = 2;
/** What the numbers before the first page are for. */
const SPECIAL: Record<number, string> = { 1: 'Info.plist', 2: 'requirements', 3: 'CodeResources', 5: 'entitlements' };

const plist = await read('Info.plist');
const resources = await read('_CodeSignature/CodeResources');
const program = await read('MacOS/Pawfire');
const nameIn = (text: Buffer, key: string) => new RegExp(`<key>${key}</key>\\s*<string>([^<]*)`).exec(text.toString())?.[1];

function checkPart(part: Buffer, chip: string) {
  is(part.readUInt32LE(0) === MACHO, `${chip}: no program`);
  let [at, signature] = [32, 0];
  for (let i = part.readUInt32LE(16); i > 0; i--) {
    if (part.readUInt32LE(at) === SIGNATURE) signature = part.readUInt32LE(at + 8);
    at += part.readUInt32LE(at + 4);
  }
  if (!signature) return is(false, `${chip}: not signed`);
  const blobs: Buffer[] = [];
  for (let i = 0; i < part.readUInt32BE(signature + 8); i++) {
    const from = signature + part.readUInt32BE(signature + 16 + i * 8);
    blobs.push(part.subarray(from, from + part.readUInt32BE(from + 4)));
  }
  // There's an older one, too, with weaker hashes
  const directory = blobs.find((blob) => blob.readUInt32BE(0) === PAGES && blob[37] === SHA256);
  if (!directory) return is(false, `${chip}: no list of its pages`);
  const [hashes, name, specials, pages, length] = [16, 20, 24, 28, 32].map((offset) => directory.readUInt32BE(offset)) as [number, number, number, number, number];
  const hash = (i: number) => directory.subarray(hashes + i * 32, hashes + i * 32 + 32).toString('hex');
  const page = 2 ** directory[39]!;
  is(length === signature && pages === Math.ceil(length / page), `${chip}: not all of it is signed`);
  for (let i = 0; i < pages; i++) is(hash(i) === sha256(part.subarray(i * page, Math.min(length, (i + 1) * page))), `${chip}: page ${i}`);
  is((directory.readUInt32BE(12) & ADHOC) !== 0, `${chip}: signed by someone, which this doesn't check`);
  const called = directory.subarray(name, directory.indexOf(0, name)).toString();
  is(called === nameIn(plist, 'CFBundleIdentifier'), `${chip}: signed as ${called}`);
  const blob = (magic: number) => blobs.find((one) => one.readUInt32BE(0) === magic);
  const found: Record<number, Buffer | undefined> = { 1: plist, 2: blob(REQUIREMENTS), 3: resources, 5: blob(ENTITLEMENTS) };
  for (const [slot, what] of Object.entries(SPECIAL)) {
    const bytes = found[Number(slot)];
    is(bytes !== undefined && specials >= Number(slot) && hash(-Number(slot)) === sha256(bytes), `${chip}: ${what}`);
  }
}

is(program.readUInt32BE(0) === FAT, 'not for both kinds of Macs');
const chips: string[] = [];
for (let i = 0; i < program.readUInt32BE(4); i++) {
  const [kind, , from, size] = [0, 4, 8, 12].map((offset) => program.readUInt32BE(8 + i * 20 + offset)) as [number, number, number, number];
  chips.push(CHIPS[kind] ?? String(kind));
  checkPart(program.subarray(from, from + size), chips.at(-1)!);
}
is(chips.length === 2 && Object.values(CHIPS).every((chip) => chips.includes(chip)), `only for ${chips.join(', ')}`);

// Everything else, in Apple's newer list
const listed = new Map<string, string>();
const list = resources.toString().split('<key>files2</key>')[1]!.split('<key>rules</key>')[0]!;
for (const [, path, hash] of list.matchAll(/<key>([^<]+)<\/key>\s*<dict>(?:(?!<\/dict>)[\s\S])*?<key>hash2<\/key>\s*<data>\s*([^<\s]+)/g))
  listed.set(path!, Buffer.from(hash!, 'base64').toString('hex'));
const own = ['Info.plist', 'PkgInfo', 'MacOS/Pawfire', '_CodeSignature/CodeResources'];
const files = readdirSync(`${app}/Contents`, { recursive: true, withFileTypes: true })
  .filter((entry) => !entry.isDirectory())
  .map((entry) => `${entry.parentPath}/${entry.name}`.slice(`${app}/Contents/`.length))
  .filter((path) => !own.includes(path));
for (const path of files) is(listed.get(path) === sha256(await read(path)), path);
for (const path of listed.keys()) is(files.includes(path), `${path} is missing`);
is(files.includes('Resources/Pawfire.pck'), 'the game is missing');
is(((await Bun.file(`${app}/Contents/MacOS/Pawfire`).stat()).mode & 0o111) === 0o111, 'the program may not be started');

for (const what of wrong.slice(0, 10)) console.log(`WRONG in ${app}: ${what}`);
if (wrong.length) process.exit(1);
console.log(`${app} is as it was signed, for ${chips.join(' and ')}`);
