// PAGE=Settings TAB=Audio bun tools/pair.ts tools/press-all.ts [--no-export]: presses everything there is on a page of the menu, in both games, and
// tells what then isn't the same: what can be read, the settings and the character. SMALL=1 is a phone, FIRST=1 the menu that the game
// opens with. PART=0/2 only every second one, for two of them to share a page.
// High enough for nothing to scroll
const HIGH = 2000;
const { PAGE = '', TAB = '', SMALL, FIRST: IS_HOME, PART = '0/1' } = process.env;
export const options = { ...(SMALL ? { width: 390, height: HIGH, isPhone: true } : { width: 1100, height: HIGH }), joins: !IS_HOME, settings: { season: 'winter' } };
// What leaves the page or the game, is another way back, or waits for a key
const NOT_THESE = /^(Back|Close|Leave the camp|Back to the fire|Keep playing|Play now|Join .*|Run the benchmark.*|Start.*)$/;

export default async ({ both, theirs, mine, ask, sleep }: any) => {
  const called = [SMALL ? 'phone' : 'desktop', IS_HOME && 'home', PAGE, TAB].filter(Boolean).join(' ');
  const [part, of] = PART.split('/').map(Number) as [number, number];
  const known = new Set<string>();
  /** The pages of both games, whatever was open before. */
  const start = async () => {
    for (let i = 0; i < 5; i++) {
      const { page } = await ask({ controls: true }, 'controls');
      if (page === (IS_HOME ? '' : 'list')) break;
      if (page === '' && SMALL) await both.open('Open menu').catch(() => {});
      else await both.press('Escape');
      await sleep(250);
    }
    if (PAGE) await both.open(PAGE);
    await sleep(450);
    if (TAB) await both.open(TAB);
    await sleep(300);
  };
  const compare = async (after: string) => {
    const { all, settings, look } = await ask({ controls: true }, 'controls');
    const reference = await theirs.evaluate(() => ({ settings: (window as any).game.settings, look: (window as any).store?.getState().look }));
    const lines: string[] = await both.words();
    for (const [name, value] of Object.entries(reference.settings)) {
      const other = settings[name.replace(/[A-Z]/g, (letter) => `_${letter.toLowerCase()}`)];
      if (typeof value !== 'object' && other !== undefined && other !== value) lines.push(`  setting ${name}: ${other} for ${value}`);
    }
    for (const [name, value] of Object.entries(reference.look ?? {})) if (look[name] !== undefined && look[name] !== value) lines.push(`  look ${name}: ${look[name]} for ${value}`);
    for (const one of all) for (const wrong of one.wrong) lines.push(`  "${one.name}" (${one.kind}): ${wrong}`);
    const fresh = lines.filter((line) => !known.has(line.replaceAll(/-?\d+/g, '#')));
    for (const line of lines) known.add(line.replaceAll(/-?\d+/g, '#'));
    if (fresh.length) console.log(`[${called}] ${after}:\n${fresh.slice(0, 14).join('\n')}`);
    return all;
  };
  await sleep(600);
  await start();
  const all = await compare('opened');
  await both.shot(`all-${called.replaceAll(' ', '-')}`);
  const theirNames: string[] = await theirs.evaluate(() => [...document.querySelectorAll('button,[role=switch],[role=slider],input')].filter((one) => (one as HTMLElement).checkVisibility({ visibilityProperty: true, opacityProperty: true }) && one.getBoundingClientRect().width > 1).map((one) => (one.getAttribute('aria-label') ?? (one as HTMLElement).innerText ?? '').trim()).filter(Boolean));
  const names = [...new Set<string>(all.filter((one: any) => /Button/.test(one.kind) && !one.off).map((one: any) => one.name))].filter((name) => name && !NOT_THESE.test(name) && name !== TAB);
  const mineNames = all.map((one: any) => one.name.toLowerCase());
  const missing = [...new Set(theirNames)].filter((name) => !mineNames.some((own: string) => own && (name.toLowerCase().startsWith(own) || own.startsWith(name.toLowerCase().split('\n')[0]!))));
  if (missing.length) console.log(`[${called}] only Pawfire has to press: ${missing.map((name) => JSON.stringify(name)).join(', ')}`);
  const until = Date.now() + 52_000;
  let done = 0;
  for (const [i, name] of names.entries()) {
    if (i % of !== part) continue;
    if (Date.now() > until) break;
    try {
      await both.open(name);
      await sleep(400);
      await compare(`pressed "${name}"`);
      const { page } = await ask({ controls: true }, 'controls');
      const popped = await theirs.evaluate(() => !!document.querySelector('[data-radix-popper-content-wrapper],[role=alertdialog]'));
      const now = await ask({ controls: true }, 'controls');
      const isOther = popped || page === '' || now.all.length !== all.length;
      if (isOther) { await both.press('Escape'); await sleep(200); await start(); }
    } catch (error) { console.log(`[${called}] "${name}" ${String(error).slice(0, 160)}`); await start(); }
    done++;
  }
  console.log(`[${called}] pressed ${done} of ${Math.ceil(names.length / of)}`);
};
