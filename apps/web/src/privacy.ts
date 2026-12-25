import { parsePrivacy, type Privacy } from '@campfire/shared';

import { send } from './friends';
import { useStore } from './store';

/** One after the other, so that the last change is the one that stays. */
let sending: Promise<unknown> = Promise.resolve();
let waiting = 0;

/** Shows a change right away. False when it didn't work, and it's back to what it was. */
export async function changePrivacy(changes: Partial<Privacy>) {
  const before = useStore.getState().privacy;
  if (!before) return false;
  useStore.setState({ privacy: { ...before, ...changes } });
  waiting++;
  const answer = sending.then(() => send('PUT', '/api/privacy', changes));
  sending = answer;
  const saved = (await answer)?.['privacy'];
  waiting--;
  // Something newer is still on its way
  if (saved && !waiting && useStore.getState().privacy) useStore.setState({ privacy: parsePrivacy(saved) });
  if (saved) return true;
  useStore.setState(({ privacy }) => {
    if (!privacy) return {};
    const back = Object.keys(changes).map((name) => [name, before[name as keyof Privacy]]);
    return { privacy: { ...privacy, ...(Object.fromEntries(back) as Partial<Privacy>) } };
  });
  return false;
}
