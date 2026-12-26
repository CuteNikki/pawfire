import { clockTime, hourIn } from '@campfire/shared';
import { aboutWord, RULES, type Suggestion } from '@/commands';
import { useStore } from '@/store';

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
  return 'word' in suggestion ? suggestion.word : suggestion.someone.id;
}

const About = ({ children }: { children: string }) => (
  <span className='ml-auto text-right text-xs text-muted-foreground'>{children}</span>
);

/** What to finish the typed text with, above the text field. */
export function Suggestions({ id, suggestions, selected, onPick }: Props) {
  const players = useStore((state) => state.players);
  /** Not everyone is at the camp. */
  const friends = useStore((state) => state.friends);
  const lookOf = (id: string) =>
    Object.values(friends ?? {})
      .flat()
      .find((one) => one.id === id)?.look;

  return (
    <div
      id={id}
      // oxlint-disable-next-line jsx-a11y/prefer-tag-over-role -- a select can't show pictures, or leave the focus alone
      role='listbox'
      aria-label='Suggestions'
      // Beside the text field on a phone that's held sideways, as the keyboard leaves no room below it
      className='absolute inset-x-0 bottom-full z-10 mb-2 flex flex-col rounded-lg bg-card p-1 text-sm shadow-lg *:shrink-0 touch:top-full touch:bottom-auto touch:mt-2 touch:mb-0 touch:max-h-[calc(var(--seen-height,100dvh)---spacing(14))] touch:overflow-y-auto touch:overscroll-contain touch:landscape:top-0 touch:landscape:right-auto touch:landscape:left-full touch:landscape:mt-0 touch:landscape:ml-2 touch:landscape:max-h-[calc(var(--seen-height,100dvh)---spacing(2))] touch:landscape:w-[calc(100%---spacing(2))]'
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
            className='flex min-h-9 cursor-pointer items-center gap-2 rounded-md px-2 py-1 text-left hover:bg-accent aria-selected:bg-accent'
            // The text field keeps the focus
            onPointerDown={(event) => event.preventDefault()}
            onClick={() => onPick(suggestion)}
          >
            {suggestion.kind === 'command' && (
              <>
                <span className='min-w-0'>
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
            {someone && (
              <>
                <span className='size-7 shrink-0 overflow-hidden rounded-full bg-secondary'>
                  {portrait && <img src={portrait} alt='' className='size-full' />}
                  {look && <Picture look={look} />}
                </span>
                <span className='truncate font-bold'>@{someone.name}</span>
              </>
            )}
          </button>
        );
      })}
    </div>
  );
}
