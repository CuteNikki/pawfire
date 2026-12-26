import type { MuteResult } from '@campfire/shared';

import { FAILED, readFriends, send } from './friends';
import { addAbout, useStore, whoIs } from './store';
import { withVolume, writeVolumes } from './volumes';

/** Turns someone's voice off for the player, or on again, and tells in the chat how it went. */
export async function setMuted(id: string, name: string, on: boolean) {
  const { account, muted, party } = useStore.getState();
  const who = whoIs(id, name);
  const done = on ? 'You muted {name}' : 'You unmuted {name}';
  if (account === 'signed-in') {
    const answer = await send('PUT', '/api/mutes', { who: id, muted: on });
    await readFriends();
    const result = answer?.['result'] as MuteResult | undefined;
    if (result === 'done') addAbout(who, done);
    else if (result === 'guest') addAbout(who, '{name} plays without an account, so nobody hears them', 'error');
    else addAbout(who, result ? "{name} isn't here anymore" : FAILED, 'error');
    return;
  }
  // Nobody else knows about it, so it lasts until one of them leaves. Someone in the party has two ids.
  const member = party?.members.find((one) => one.id === id || one.player === id);
  const ids = [...new Set([id, member?.id, member?.player])].filter((one) => typeof one === 'string');
  const others = Object.keys(muted).filter((one) => !ids.includes(one));
  useStore.setState({ muted: Object.fromEntries((on ? [...others, ...ids] : others).map((one) => [one, true])) });
  addAbout(who, done);
}

/** Changes how loud someone's voice is for the player, in percent. */
export function setVolume(id: string, volume: number) {
  const volumes = withVolume(id, volume, useStore.getState());
  useStore.setState({ volumes });
  writeVolumes(volumes, useStore.getState().friends);
}
