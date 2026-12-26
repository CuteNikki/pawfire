import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';

import './index.css';

import { startAccount } from './account';
import { startCamps } from './camps';
import { startFriends } from './friends';
import { LOOKING_INSIDE } from './looking-inside';
import { startInterfaceSounds } from './sound/interface';
import { startMessageSounds } from './sound/messages';
import { startTheme } from './theme';
import { App } from './ui/app';

const root = document.getElementById('root');
if (!root) throw new Error('The page has no #root');

// Names are drawn on canvases too, which don't wait for a font by themselves
await document.fonts.load('600 16px "Fredoka Variable"').catch(() => undefined);

startTheme();
startAccount();
startCamps();
startFriends();
startInterfaceSounds();
startMessageSounds();
createRoot(root).render(
  <StrictMode>
    <App />
  </StrictMode>,
);

if (LOOKING_INSIDE && location.hash.startsWith('#bench'))
  void import('./bench').then(({ bench }) => bench(location.hash === '#bench-crowd'));
