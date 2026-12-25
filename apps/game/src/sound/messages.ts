import type { FriendNews, PartyNews, ServerEvent } from '@campfire/shared';

import { isAtHub, useStore } from '../store';
import type { SoundName } from './recipes';
import { sounds } from './sounds';

const FRIENDS: Record<FriendNews['kind'], SoundName> = {
  asked: 'asked',
  invited: 'asked',
  accepted: 'friendly',
  online: 'friendly',
};
const PARTY: Partial<Record<PartyNews['kind'], SoundName>> = {
  invited: 'asked',
  called: 'asked',
  joined: 'friendly',
  promoted: 'friendly',
  left: 'left',
  declined: 'left',
  removed: 'left',
  ended: 'left',
};

/** Everyone's notes are a little higher or lower than those of others, and always the same. */
function voiceOf(name: string) {
  const sum = [...name].reduce((sum, letter) => (sum * 31 + (letter.codePointAt(0) ?? 0)) % 997, 7);
  return 2 ** ((sum / 997 - 0.5) * 0.6);
}

/** What someone wrote, who came and went, and what friends and the party want. */
export function playEvent(event: ServerEvent) {
  const { you, party } = useStore.getState();
  if (event.type === 'chat' || event.type === 'party-chat') {
    const isMine = event.id === (event.type === 'chat' ? you : party?.you);
    const name = event.type === 'party-chat' ? 'partyMessage' : event.to === undefined ? 'message' : 'whisper';
    if (isMine) sounds.play('sent');
    else sounds.play(name, { pitch: voiceOf(event.name) });
  } else if (event.type === 'friend-chat') {
    if (event.sent) sounds.play('sent');
    else sounds.play('whisper', { pitch: voiceOf(event.name) });
  } else if (event.type === 'joined' || event.type === 'left') {
    if (!isAtHub()) sounds.play(event.type);
  } else if (event.type === 'friends' && event.news) sounds.play(FRIENDS[event.news.kind]);
  else if (event.type === 'party' && event.news) {
    const name = PARTY[event.news.kind];
    if (name) sounds.play(name);
  }
}

/** Has whatever goes wrong make a sound, wherever that comes from. */
export function startMessageSounds() {
  useStore.subscribe(({ chat }, before) => {
    const last = chat.at(-1);
    if (last?.tone === 'error' && last !== before.chat.at(-1)) sounds.play('wrong');
  });
}
