/** What there's a key for, and which one until the player picks another. They go by their place on the keyboard. */
export const USUAL_KEYS = {
  forward: 'KeyW',
  left: 'KeyA',
  back: 'KeyS',
  right: 'KeyD',
  run: 'ShiftLeft',
  jump: 'Space',
  emotes: 'KeyQ',
  interact: 'KeyE',
  offer: 'KeyF',
  accept: 'KeyR',
  light: 'KeyT',
  snowball: 'KeyX',
  chat: 'Enter',
  talk: 'KeyV',
  party: 'KeyB',
  players: 'Tab',
  map: 'KeyM',
  photo: 'KeyP',
  fly: 'KeyG',
  sink: 'KeyC',
  hide: 'KeyH',
} as const;

export type Action = keyof typeof USUAL_KEYS;
export type Keys = Readonly<Record<Action, string>>;

export const ACTIONS = Object.keys(USUAL_KEYS) as Action[];

/** Which key it is. Both Shift keys are the same one. */
export const codeOf = ({ code }: Pick<KeyboardEvent, 'code'>) => (code === 'ShiftRight' ? 'ShiftLeft' : code);

/** The keys that the game may use: not those that belong to the browser, or that always do the same. */
const FREE =
  /^(Key[A-Z]|ShiftLeft|Space|Tab|Enter|Backspace|Insert|Delete|Home|End|PageUp|PageDown|Backquote|Minus|Equal|Bracket(Left|Right)|Semicolon|Quote|Backslash|Comma|Period|Slash|Intl(Backslash|Ro|Yen)|Numpad(\d|Add|Subtract|Multiply|Divide|Decimal|Enter))$/;

export const isFree = (code: string) => FREE.test(code);

/** The keys after picking one. Whatever had it before gets the old one, so there's always one for everything. */
export function pickKey(keys: Keys, action: Action, code: string): Keys {
  const other = ACTIONS.find((one) => keys[one] === code);
  return { ...keys, ...(other && { [other]: keys[action] }), [action]: code };
}

/** Makes keys of whatever was saved, each of them for one thing only. */
export function parseKeys(saved: unknown): Keys {
  if (typeof saved !== 'object' || saved === null) return USUAL_KEYS;
  const codes = saved as Partial<Record<Action, unknown>>;
  return ACTIONS.reduce<Keys>((keys, action) => {
    const code = codes[action];
    return typeof code === 'string' && isFree(code) ? pickKey(keys, action, code) : keys;
  }, USUAL_KEYS);
}

const NAMES: Record<string, string> = {
  ShiftLeft: 'Shift',
  PageUp: 'Page up',
  PageDown: 'Page down',
  Backquote: '`',
  Minus: '-',
  Equal: '=',
  BracketLeft: '[',
  BracketRight: ']',
  Semicolon: ';',
  Quote: "'",
  Backslash: '\\',
  Comma: ',',
  Period: '.',
  Slash: '/',
  IntlBackslash: '<',
  IntlRo: '\\',
  IntlYen: '¥',
  NumpadAdd: 'Num +',
  NumpadSubtract: 'Num -',
  NumpadMultiply: 'Num *',
  NumpadDivide: 'Num /',
  NumpadDecimal: 'Num .',
  NumpadEnter: 'Num Enter',
};

/** What is written on a key, on the player's own keyboard as far as that's known. */
export const nameOfKey = (code: string, layout: Readonly<Record<string, string>> = {}) =>
  layout[code] ?? NAMES[code] ?? code.replace(/^Key/, '').replace(/^Numpad/, 'Num ');
