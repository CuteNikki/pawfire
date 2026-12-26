import { Headset } from 'lucide-react';
import { useEffect, useRef } from 'react';

import { clockTime, hourIn } from '@campfire/shared';
import { aboutWord, RULES, type Suggestion } from '@/commands';
import { useStore } from '@/store';

import { keepsFocus } from './keep-focus';
import { Picture } from './picture';

/** How many there are at most. More are found by typing on. */
export const MOST_SUGGESTIONS = 8;

export const optionId = (list: string, index: number) => `${list}-${index}`;

interface Props {
  id: string;
  suggestions: Suggestion[];
  selected: number;
  onPick: (suggestion: Suggestion) => void;
}

function keyOf(suggestion: Suggestion) {
  if (suggestion.kind === 'command') return suggestion.command.name;
  if (suggestion.kind === 'zone') return suggestion.place;
  if (suggestion.kind === 'rule') return suggestion.rule;
  if (suggestion.kind === 'value') return suggestion.value;
  if (suggestion.kind === 'to-party') return suggestion.kind;
  return 'word' in suggestion ? suggestion.word : suggestion.someone.id;
}

const About = ({ children }: { children: string }) => <span className='text-xs text-muted-foreground'>{children}</span>;

/** What to finish the typed text with. */
export function Suggestions({ id, suggestions, selected, onPick }: Props) {
  const players = useStore((state) => state.players);
  /** Not everyone is at the camp. */
  const friends = useStore((state) => state.friends);
  const list = useRef<HTMLDivElement>(null);
  useEffect(() => {
    list.current?.children[selected]?.scrollIntoView({ block: 'nearest' });
  }, [selected]);
  const lookOf = (id: string) =>
    Object.values(friends ?? {})
      .flat()
      .find((one) => one.id === id)?.look;

  return (
    <div
      ref={list}
      id={id}
      // oxlint-disable-next-line jsx-a11y/prefer-tag-over-role -- a select can't show pictures, or leave the focus alone
      role='listbox'
      aria-label='Suggestions'
      // In place of the messages
      className='flex min-h-0 scrollbar-thin [scrollbar-color:var(--input)_transparent] flex-col gap-0.5 overflow-y-auto overscroll-contain p-1.5 text-sm *:shrink-0 touch:small:landscape:p-0'
    >
      {suggestions.map((suggestion, i) => {
        const someone = 'someone' in suggestion ? suggestion.someone : null;
        const portrait = someone && players[someone.id]?.portrait;
        const look = someone && !portrait && lookOf(someone.id);
        return (
          <button
            type='button'
            key={keyOf(suggestion)}
            id={optionId(id, i)}
            // oxlint-disable-next-line jsx-a11y/prefer-tag-over-role -- goes with the list
            role='option'
            aria-selected={i === selected}
            tabIndex={-1}
            className='group/option flex cursor-pointer scroll-m-1.5 flex-col justify-center rounded-lg px-2.5 py-1.5 text-left hover:bg-accent aria-selected:bg-accent touch:small:landscape:scroll-m-0 touch:small:landscape:py-0.5'
            {...keepsFocus}
            onClick={() => onPick(suggestion)}
          >
            {suggestion.kind === 'command' && (
              <>
                <span>
                  <span className='font-bold'>/{suggestion.command.name}</span> {suggestion.command.needs}
                </span>
                <About>{suggestion.command.about}</About>
              </>
            )}
            {'word' in suggestion && (
              <>
                <span className='font-bold'>{suggestion.word}</span>
                <About>{aboutWord(suggestion)}</About>
              </>
            )}
            {suggestion.kind === 'zone' && (
              <>
                <span className='font-bold'>{suggestion.place}</span>
                <About>{`${clockTime(hourIn(suggestion.zone, new Date()))} right now`}</About>
              </>
            )}
            {suggestion.kind === 'rule' && (
              <>
                <span className='font-bold'>{suggestion.rule}</span>
                <About>{RULES[suggestion.rule].about}</About>
              </>
            )}
            {suggestion.kind === 'value' && (
              <>
                <span className='font-bold'>{suggestion.value}</span>
                <About>{RULES[suggestion.rule].values[suggestion.value] ?? ''}</About>
              </>
            )}
            {suggestion.kind === 'to-party' && (
              <span className='flex items-center gap-2'>
                <span className='grid size-7 shrink-0 place-items-center rounded-full bg-party text-party-foreground'>
                  <Headset aria-hidden className='size-4' />
                </span>
                <span className='font-bold'>Party</span>
              </span>
            )}
            {someone && (
              <span className='flex items-center gap-2'>
                <span className='size-7 shrink-0 overflow-hidden rounded-full bg-secondary group-hover/option:bg-card group-aria-selected/option:bg-card'>
                  {portrait && <img src={portrait} alt='' className='size-full' />}
                  {look && <Picture look={look} />}
                </span>
                <span className='truncate font-bold'>@{someone.name}</span>
              </span>
            )}
          </button>
        );
      })}
    </div>
  );
}
