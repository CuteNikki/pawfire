import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';

import './index.css';

import { startAccount } from './account';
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

// The same as `LOOKING_INSIDE`, written out for the file to be left out of the game for everyone
if ((import.meta.env.DEV || import.meta.env.MODE === 'phone') && location.hash.startsWith('#bench'))
  void import('./bench').then(({ bench }) => bench(location.hash === '#bench-crowd'));
