// Settings as the first Pawfire keeps them, for tests/old_settings.gd
import { PAWFIRE, write } from './write';

const { parseSettings, DEFAULT_SETTINGS }: typeof import('../../../pawfire/apps/game/src/settings') = await import(`${PAWFIRE}/apps/game/src/settings.ts`);
const { isFree, USUAL_KEYS }: typeof import('../../../pawfire/apps/game/src/keys') = await import(`${PAWFIRE}/apps/game/src/keys.ts`);

const codes = [
  ...Array.from({ length: 26 }, (_, i) => `Key${String.fromCharCode(65 + i)}`),
  ...Array.from({ length: 10 }, (_, i) => `Numpad${i}`),
  ...'ShiftLeft Space Tab Enter Backspace Insert Delete Home End PageUp PageDown Backquote Minus Equal BracketLeft BracketRight Semicolon Quote Backslash Comma Period Slash IntlBackslash IntlRo IntlYen NumpadAdd NumpadSubtract NumpadMultiply NumpadDivide NumpadDecimal NumpadEnter'.split(' '),
];
if (!codes.every(isFree)) throw new Error('Not all of them are free');
const changed = parseSettings({
  ...DEFAULT_SETTINGS, autoQuality: false, resolution: 'most', shadows: 'static', lamps: '12', plants: 'some', clouds: false, frames: '60', performance: 'fps',
  time: 'night', weather: 'fog', season: 'fall', aurora: 'on', brightness: 'dim', colors: 'vivid', theme: 'dark', textSize: 'large', lessMotion: true,
  names: 'friends', fieldOfView: 63, sensitivity: 130, padSensitivity: 90, zoomSpeed: 40, reverseLook: true, deadZone: 22, swapSticks: true,
  showKeys: false, vibration: false, walkSide: 'right', stickPlace: 'corner', alwaysRun: true, touchSize: 'large', touchVisibility: 60, run: 'toggle',
  keys: { ...USUAL_KEYS, forward: 'KeyZ', jump: 'NumpadEnter', map: 'IntlBackslash', chat: 'KeyT' }, mainVolume: 71, natureVolume: 0, worldVolume: 33, menuVolume: 12,
  messageVolume: 99, background: 'nothing', silenced: ['birds', 'bell'], voice: false, microphone: 'open', partyMicrophone: 'open', microphoneId: 'abc',
  noiseSuppression: true, echoCancellation: true, voiceVolume: 5, partyVolume: 55, hearsUntil: 35, heardUntil: 10,
});
await write('old-settings', { usual: DEFAULT_SETTINGS, changed, codes });
