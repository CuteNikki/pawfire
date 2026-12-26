import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';

import './index.css';

import { startAccount } from './account';
import { isBenchmark } from './benchmark/address';
import { startCamps } from './camps';
import { startFriends } from './friends';
import { startInterfaceSounds } from './sound/interface';
import { startMessageSounds } from './sound/messages';
import { startTheme } from './theme';
import { App } from './ui/app';

const root = document.getElementById('root');
if (!root) throw new Error('The page has no #root');

// Names are drawn on canvases too, which don't wait for a font by themselves
await document.fonts.load('600 16px "Fredoka Variable"').catch(() => undefined);

startTheme();
startInterfaceSounds();
startMessageSounds();
// It's a page of its own, to go to and to leave
const isOnBenchmark = isBenchmark();
window.addEventListener('hashchange', () => isBenchmark() !== isOnBenchmark && location.reload());
if (!isOnBenchmark) {
  startAccount();
  startCamps();
  startFriends();
}
const Page = isOnBenchmark ? (await import('./benchmark/page')).BenchmarkPage : App;
createRoot(root).render(
  <StrictMode>
    <Page />
  </StrictMode>,
);
