import { useEffect, useId, useRef, useState } from 'react';

import {
  CAMP_SIZES,
  cleanText,
  MAX_CAMP_NAME_LENGTH,
  MOST_TAGS,
  TAGS,
  type CampSize,
  type CampDetails as Details,
  type Tag,
} from '@campfire/shared';
import { Input } from '@/components/ui/input';

import { Choices, Picks, Toggle } from './options';

export const TAG_NAMES: Record<Tag, string> = {
  chill: 'Chill',
  newcomers: 'Newcomers',
  talkative: 'Talkative',
  quiet: 'Quiet',
  fishing: 'Fishing',
  roleplay: 'Roleplay',
};
const SIZES = CAMP_SIZES.map((size) => String(size) as `${CampSize}`);
const SIZE_NAMES = Object.fromEntries(SIZES.map((size) => [size, size])) as Record<`${CampSize}`, string>;
/** How long nobody has to type before a name counts, in ms. */
const SETTLED = 700;

/** `onChange` gets a name once it's typed, and never an empty one. */
function CampName({ name, onChange }: { name: string; onChange: (name: string) => void }) {
  const id = useId();
  const [typed, setTyped] = useState(name);
  const wanted = cleanText(typed, MAX_CAMP_NAME_LENGTH);
  const send = useRef(() => {});
  useEffect(() => {
    send.current = () => wanted && wanted !== name && onChange(wanted);
  });
  useEffect(() => {
    const timer = setTimeout(() => send.current(), SETTLED);
    return () => clearTimeout(timer);
  }, [wanted]);
  // Closed before that
  useEffect(() => () => send.current(), []);

  return (
    <div className='grid content-start gap-2'>
      <label htmlFor={id} className='text-sm leading-normal font-bold'>
        Name
      </label>
      <Input
        id={id}
        value={typed}
        maxLength={MAX_CAMP_NAME_LENGTH}
        placeholder='What is it called?'
        autoComplete='off'
        spellCheck={false}
        onChange={({ target }) => setTyped(target.value)}
        onBlur={() => send.current()}
      />
    </div>
  );
}

/** What a camp's owner decides about it. */
export function CampDetails({ details, onChange }: { details: Details; onChange: (details: Details) => void }) {
  const change = (part: Partial<Details>) => onChange({ ...details, ...part });
  return (
    <>
      <CampName name={details.name} onChange={(name) => change({ name })} />
      <Choices
        label='Who can come'
        names={{ code: 'With an invite', everyone: 'Everyone' }}
        options={['code', 'everyone']}
        value={details.isPublic ? 'everyone' : 'code'}
        onChange={(who) => change({ isPublic: who === 'everyone' })}
      />
      <Choices
        label='Room for'
        names={SIZE_NAMES}
        options={SIZES}
        short
        value={`${details.size as CampSize}`}
        onChange={(size) => change({ size: Number(size) as CampSize })}
      />
      <Picks
        label='Tags'
        names={TAG_NAMES}
        options={TAGS}
        most={MOST_TAGS}
        picked={details.tags}
        onChange={(tags) => change({ tags })}
      />
      <div className='grid content-start gap-1'>
        <Toggle
          label='Only players with an account'
          value={details.accountsOnly}
          onChange={(accountsOnly) => change({ accountsOnly })}
        />
        <p className='text-sm text-muted-foreground'>
          Keeps guests out, who can only be blocked for a day. Those here can stay.
        </p>
      </div>
    </>
  );
}
