import { useEffect, useId, useRef, useState } from 'react';

import {
  CAMP_SIZES,
  cleanText,
  MAX_CAMP_NAME_LENGTH,
  MOST_TAGS,
  TAGS,
  type CampSize,
  type CampDetails as Details,
} from '@campfire/shared';
import { TAG_NAMES } from '@/camp-words';
import { Input } from '@/components/ui/input';

import { PickRow, PicksRow, Rows, SwitchRow, WideRow } from './rows';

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
    <WideRow label='Name' htmlFor={id}>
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
    </WideRow>
  );
}

/** What a camp's owner decides about it. Camp moderators only change its name and its tags. */
export function CampDetails({
  details,
  isOwner = true,
  onChange,
}: {
  details: Details;
  isOwner?: boolean;
  onChange: (details: Details) => void;
}) {
  const change = (part: Partial<Details>) => onChange({ ...details, ...part });
  const name = <CampName name={details.name} onChange={(name) => change({ name })} />;
  const tags = (
    <PicksRow
      label='Tags'
      about={`Up to ${MOST_TAGS}, for others to see in the list of camps.`}
      names={TAG_NAMES}
      options={TAGS}
      most={MOST_TAGS}
      picked={details.tags}
      onChange={(tags) => change({ tags })}
    />
  );
  if (!isOwner) {
    return (
      <Rows>
        {name}
        {tags}
      </Rows>
    );
  }
  return (
    <Rows>
      {name}
      <PickRow
        label='Who can come'
        about='Everyone puts it in the list of open camps.'
        names={{ code: 'With an invite', everyone: 'Everyone' }}
        options={['code', 'everyone']}
        value={details.isPublic ? 'everyone' : 'code'}
        onChange={(who) => change({ isPublic: who === 'everyone' })}
      />
      <SwitchRow
        label='Only players with an account'
        value={details.accountsOnly}
        onChange={(accountsOnly) => change({ accountsOnly })}
      >
        Keeps guests out, who can only be blocked for a day. Those here can stay.
      </SwitchRow>
      <SwitchRow label='Voice chat' value={details.voice} onChange={(voice) => change({ voice })}>
        Those close to each other can talk. Without it, only parties hear each other here.
      </SwitchRow>
      <PickRow
        label='Room for'
        about='How many can be here at once. You can always come.'
        names={SIZE_NAMES}
        options={SIZES}
        value={`${details.size as CampSize}`}
        onChange={(size) => change({ size: Number(size) as CampSize })}
      />
      {tags}
    </Rows>
  );
}
