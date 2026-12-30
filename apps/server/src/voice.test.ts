import { expect, test } from 'bun:test';
import { TokenVerifier } from 'livekit-server-sdk';

import { setUpVoice } from './voice';

const env = {
  LIVEKIT_URL: 'ws://voice.test',
  LIVEKIT_API_KEY: 'key',
  LIVEKIT_API_SECRET: 'a-secret-that-is-long-enough-for-it',
};

test('there is only voice chat with a server for it', () => {
  expect(setUpVoice({})).toBeNull();
  expect(setUpVoice({ ...env, LIVEKIT_API_SECRET: '' })).toBeNull();
});

test('a pass is for one player at one camp, who can only talk and listen', async () => {
  const verifier = new TokenVerifier(env.LIVEKIT_API_KEY, env.LIVEKIT_API_SECRET);
  const { url, token } = (await setUpVoice(env)?.passFor('anna', 'BCDFGH')) ?? { url: '', token: '' };
  expect(url).toBe(env.LIVEKIT_URL);
  const { sub, video } = await verifier.verify(token);
  expect(sub).toBe('anna');
  expect(video).toMatchObject({
    room: 'BCDFGH',
    roomJoin: true,
    canPublishSources: ['microphone'],
    canPublishData: false,
  });
  expect(video?.roomAdmin).toBeUndefined();
});

test('whoever only listens can not talk, whatever their browser does', async () => {
  const verifier = new TokenVerifier(env.LIVEKIT_API_KEY, env.LIVEKIT_API_SECRET);
  const pass = await setUpVoice(env)?.passFor('guest', 'BCDFGH', { listensOnly: true });
  expect(pass?.listensOnly).toBe(true);
  const { video } = await verifier.verify(pass?.token ?? '');
  expect(video).toMatchObject({ canPublish: false, canSubscribe: true });
});

test('whoever looks into a report is not seen, and can not talk', async () => {
  const verifier = new TokenVerifier(env.LIVEKIT_API_KEY, env.LIVEKIT_API_SECRET);
  const pass = await setUpVoice(env)?.passFor('mod', 'BCDFGH', { unseen: true });
  expect(pass).toMatchObject({ listensOnly: true, unseen: true });
  const { video } = await verifier.verify(pass?.token ?? '');
  expect(video).toMatchObject({ canPublish: false, canSubscribe: true, hidden: true, recorder: true });
  // Without a report, nobody is told about them, and they hear nobody, so their game doesn't say that they listen
  const hidden = await setUpVoice(env)?.passFor('mod', 'BCDFGH', { hidden: true });
  expect(hidden).toMatchObject({ listensOnly: true, unseen: false });
  const { video: grants } = await verifier.verify(hidden?.token ?? '');
  expect(grants).toMatchObject({ canPublish: false, hidden: true });
  expect(grants?.recorder).toBeUndefined();
  const usual = await setUpVoice(env)?.passFor('mod', 'BCDFGH');
  expect((await verifier.verify(usual?.token ?? '')).video?.hidden).toBeUndefined();
});
