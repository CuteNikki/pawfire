import { useEffect, useEffectEvent, useState } from 'react';

import { Button } from '@/components/ui/button';
import { ACTIONS, codeOf, isFree, nameOfKey, pickKey, USUAL_KEYS, type Action } from '@/keys';
import { myRole, setSettings, useStore } from '@/store';

import { useFixedKeys } from './controls';
import { Key } from './key';
import { Row, Rows, SwitchRow } from './rows';

const NAMES: Record<Action, string> = {
  forward: 'Walk forward',
  left: 'Walk left',
  back: 'Walk back',
  right: 'Walk right',
  run: 'Run',
  jump: 'Jump',
  emotes: 'Emotes',
  interact: 'Interact',
  offer: 'Use what is in front of you',
  accept: 'Accept a hug or food',
  light: 'Lantern or torch',
  snowball: 'Make or throw a snowball',
  chat: 'Chat',
  talk: 'Talk to those nearby',
  party: 'Talk to your party',
  players: 'See who is here',
  map: 'Map',
  photo: 'Hide everything for a screenshot',
  fly: 'Fly',
  sink: 'Go down while flying',
  hide: 'Be invisible',
};
/** Only those who look after the game can do these. */
const FOR_STAFF: readonly Action[] = ['fly', 'sink', 'hide'];

const HOW = 'Pick one to change it. The arrow keys always walk, too.';

/** The key for everything, to change with a click and a press of another one. */
export function KeySettings() {
  const keys = useStore((state) => state.settings.keys);
  const showKeys = useStore((state) => state.settings.showKeys);
  const layout = useStore((state) => state.layout);
  const isStaff = useStore((state) => myRole(state) !== null);
  const fixed = useFixedKeys();
  const [picking, setPicking] = useState<Action | null>(null);
  const [news, setNews] = useState(HOW);
  const shown = ACTIONS.filter((action) => isStaff || !FOR_STAFF.includes(action));
  const nameOf = (code: string) => nameOfKey(code, layout);

  const pick = useEffectEvent((event: KeyboardEvent) => {
    if (!picking) return;
    const code = codeOf(event);
    if (code === 'Escape') {
      setPicking(null);
      setNews(HOW);
      return;
    }
    // The slash starts a command in the chat, on whichever key it is
    if (!isFree(code) || event.key === '/') {
      setNews("That one can't be used here. Press another one, or Esc to leave it as it was.");
      return;
    }
    const other = shown.find((action) => action !== picking && keys[action] === code);
    setNews(other ? `${nameOf(code)} was for "${NAMES[other]}", which is on ${nameOf(keys[picking])} now.` : HOW);
    setSettings({ keys: pickKey(keys, picking, code) });
    setPicking(null);
  });

  useEffect(() => {
    if (!picking) return;
    const listeners = new AbortController();
    const { signal } = listeners;
    window.addEventListener(
      'keydown',
      (event) => {
        // Before anything else hears about it, such as the menu, which Escape closes
        event.preventDefault();
        event.stopImmediatePropagation();
        if (event.repeat) return;
        // Space would press the button again once it's let go of
        window.addEventListener('keyup', (lifted) => lifted.preventDefault(), { capture: true, once: true });
        pick(event);
      },
      { signal, capture: true },
    );
    window.addEventListener('pointerdown', () => setPicking(null), { signal, capture: true });
    return () => listeners.abort();
  }, [picking]);

  return (
    <Rows
      title='Keys'
      button={
        <Button
          variant='outline'
          size='sm'
          className='font-bold'
          disabled={ACTIONS.every((action) => keys[action] === USUAL_KEYS[action])}
          onClick={() => {
            setSettings({ keys: USUAL_KEYS });
            setNews(HOW);
          }}
        >
          Reset
        </Button>
      }
      // Room for as many lines as it takes, so nothing moves when it says something else
      about={<output className='min-h-10 text-sm text-muted-foreground @lg:min-h-5'>{news}</output>}
    >
      <SwitchRow label='Show keys on buttons' value={showKeys} onChange={(show) => setSettings({ showKeys: show })}>
        Small reminders of which key does the same as a button.
      </SwitchRow>
      {shown.map((action) => (
        <Row key={action} label={NAMES[action]}>
          <Button
            variant={picking === action ? 'default' : 'outline'}
            size='sm'
            className='w-26 shrink-0 font-bold'
            aria-label={`${NAMES[action]}: ${picking === action ? 'press a key' : nameOf(keys[action])}`}
            onClick={() => {
              setPicking(action);
              setNews(`Press the key for "${NAMES[action]}", or Esc to leave it as it was.`);
            }}
          >
            {picking === action ? 'Press a key' : nameOf(keys[action])}
          </Button>
        </Row>
      ))}
      {fixed.map(([key, action]) => (
        <Row key={action} label={action}>
          {typeof key === 'string' ? <Key>{key}</Key> : <Key {...key} />}
        </Row>
      ))}
    </Rows>
  );
}
