// bun tools/shot/pawfire.ts '{"name":"fire","camera":[0,3,8],"at":[0,1,0],"time":"evening"}': how Pawfire looks from there.
// Saves build/shots/<name>-pawfire.png. Needs build/reference: see tools/shot/README.md.
import { mkdirSync, mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { chromium } from '../../../pawfire/branding/src/node_modules/playwright-core';
import { complete, PAWFIRE, read, ROOT } from './spec';

mkdirSync(`${ROOT}/build/shots`, { recursive: true });
const free = Bun.serve({ port: 0, fetch: () => new Response() });
const port = free.port;
await free.stop(true);
// In an empty folder, or it would read the settings for developing, with accounts and a database
const server = Bun.spawn(['bun', `${PAWFIRE}/apps/server/src/index.ts`], {
  cwd: mkdtempSync(`${tmpdir()}/pawfire-shot-`),
  env: { PATH: process.env.PATH, HOME: process.env.HOME, PORT: String(port), HOST: '127.0.0.1', GAME_FILES: `${ROOT}/../pawfire-godot/build/reference` },
  stdout: 'ignore',
  stderr: 'inherit',
});
const browser = await chromium.launch({ channel: 'chrome', headless: true, args: ['--enable-gpu', '--ignore-gpu-blocklist'] });
try {
  for (const given of await read()) {
    const spec = complete(given);
    const context = await browser.newContext({ viewport: { width: spec.width, height: spec.height } });
    await context.addInitScript(({ time, weather, season, look }) => {
      const settings = { autoQuality: false, resolution: 'most', time, weather, season, names: 'nobody' };
      localStorage.setItem('campfire:settings', JSON.stringify(settings));
      localStorage.setItem('campfire:look', JSON.stringify(look));
    }, spec);
    const page = await context.newPage();
    page.on('pageerror', (error) => console.log('page:', error.message));
    for (let tries = 0; ; tries++) {
      try {
        await page.goto(`http://127.0.0.1:${port}/`);
        break;
      } catch (error) {
        if (tries > 40) throw error;
        await Bun.sleep(100);
      }
    }
    await page.waitForFunction(() => 'game' in window);
    const play = page.getByRole('button', { name: /Play now/ });
    await play.click();
    const name = page.getByRole('textbox').first();
    if (await name.isVisible().catch(() => false)) {
      await name.fill('Shot');
      await name.press('Enter');
    }
    await page.waitForFunction(() => (window as any).game.playing, undefined, { timeout: 20000 });
    await page.evaluate(({ camera, at, fov, me, look, emote, run }) => {
      const { game } = window as any;
      game.setLook(look);
      // Straight to where they stand: the server would send them back, so it isn't told
      game.send = () => {};
      game.moveTo({ ...me, speed: 0, grounded: true });
      if (emote) game.me.cat.play(emote, emote === 'dance' ? { since: 0, seed: 1 } : null);
      if (run) new Function('game', run)(game);
      game.orbit.update = () => {
        const { camera: lens } = game.orbit;
        lens.fov = fov;
        lens.updateProjectionMatrix();
        lens.position.set(...camera);
        lens.lookAt(...at);
      };
    }, spec);
    await page.addStyleTag({ content: 'body *:not(:has(canvas)):not(canvas) { visibility: hidden !important }' });
    await page.waitForTimeout(spec.wait * 1000);
    await page.screenshot({ path: `${ROOT}/build/shots/${given.name}-pawfire.png` });
    console.log(`build/shots/${given.name}-pawfire.png`);
    await context.close();
  }
} finally {
  await browser.close();
  server.kill();
}
process.exit();
