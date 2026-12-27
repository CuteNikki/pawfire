// How to get to each page of Pawfire's interface, for tools/shot/menus.ts, and what the server says meanwhile
import type { BrowserContext, Page } from '../../../pawfire/branding/src/node_modules/playwright-core';
import { LOOK } from './spec';

export async function prepare(context: BrowserContext, name: string, theme: string) {
  await context.addInitScript(
    ({ look, theme }) => {
      localStorage.setItem('campfire:settings', JSON.stringify({ autoQuality: false, resolution: 'half', theme }));
      localStorage.setItem('campfire:look', JSON.stringify({ name: 'Shot', look, kept: [look] }));
    },
    { look: LOOK, theme },
  );
}

export const PAGES: Record<string, (page: Page, more: string[]) => Promise<void>> = {
  home: async (page) => {
    await page.getByRole('button', { name: /Play now/ }).waitFor();
  },
};
