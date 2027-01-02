import { Crown, Plus, Tent } from 'lucide-react';
import type { ReactNode } from 'react';

import { COMMAND_GROUPS, type ChatCommand, type ChatWord, type CommandRank } from '@/content/guide';

import { Arrives } from '../parts/arrives';

/** Names stand below each other, whether they belong to a command or to one of its words. */
const COLUMNS = 'grid items-baseline gap-x-5 px-5 sm:grid-cols-[17rem_1fr]';

const RANKS = {
  leader: { icon: Crown, text: 'Only the leader' },
  owner: { icon: Crown, text: 'Only the owner' },
  team: { icon: Tent, text: 'Owner and camp moderators' },
} as const;

/** What to type, with what is up to the player set apart. */
const Usage = ({ name, needs }: { name: string; needs?: string }) => (
  <span className='font-bold wrap-anywhere'>
    /{name}
    {needs && <span className='font-medium text-muted-foreground'> {needs}</span>}
  </span>
);

const Rank = ({ rank }: { rank: CommandRank }) => {
  const { icon: Icon, text } = RANKS[rank];
  return (
    <span className='flex items-center gap-1.5 text-muted-foreground'>
      <Icon aria-hidden className='size-4 shrink-0' />
      {text}
    </span>
  );
};

/** What it does, and below that its other names and who can use it. */
const About = ({ about, also, rank }: { about: string; also?: readonly string[]; rank?: CommandRank }) => (
  <span className='grid gap-1 text-base leading-snug max-sm:col-span-full'>
    {about}
    {also && (
      <span className='text-muted-foreground'>
        Also <span className='text-foreground'>{also.join(', ')}</span>
      </span>
    )}
    {rank && <Rank rank={rank} />}
  </span>
);

const Word = ({ before, word, needs, about, also, rank }: ChatWord & { before: string }) => (
  <div className={`${COLUMNS} py-2`}>
    <dt className='leading-snug'>
      <Usage name={before + word} needs={needs} />
    </dt>
    <dd>
      <About about={about} also={also?.map((one) => `/${before}${one}`)} rank={rank} />
    </dd>
  </div>
);

/** One command. One with words opens to show them, also without scripts. */
function Command({ name, needs, about, also, rank, words, isOptional }: ChatCommand) {
  const row = (end?: ReactNode) => (
    <>
      <Usage name={name} needs={needs} />
      <About about={about} also={also?.map((one) => `/${one}`)} rank={rank} />
      {end}
    </>
  );
  if (!words) return <li className={`${COLUMNS} border-b py-3 last:border-b-0`}>{row()}</li>;
  return (
    <li className='border-b last:border-b-0'>
      <details className='answer group'>
        <summary
          className={`${COLUMNS} cursor-pointer py-3 -outline-offset-3 max-sm:grid-cols-[1fr_auto] sm:grid-cols-[17rem_1fr_auto] [&::-webkit-details-marker]:hidden`}
        >
          {row(
            <span className='flex items-center gap-2 text-base leading-snug text-muted-foreground max-sm:col-start-2 max-sm:row-start-1'>
              {words.length} {words.length === 1 ? 'option' : 'options'}
              <Plus
                aria-hidden
                className='size-5 shrink-0 text-ember transition-[rotate] duration-350 ease-settle group-open:rotate-45'
              />
            </span>,
          )}
        </summary>
        <dl className='border-t bg-background py-2'>
          {words.map((word) => (
            <Word key={word.word} before={isOptional ? '' : `${name} `} {...word} />
          ))}
        </dl>
      </details>
    </li>
  );
}

/** Everything that can be typed into the chat after a slash. */
export const Commands = () => (
  <div className='grid grid-cols-1 gap-8'>
    {COMMAND_GROUPS.map(({ id, title, text, commands }) => (
      <Arrives key={id} id={`commands-${id}`} className='grid grid-cols-1 gap-3'>
        <h3 className='text-xl leading-snug'>{title}</h3>
        {text && <p className='max-w-2xl text-base leading-snug text-muted-foreground'>{text}</p>}
        <ul className='overflow-hidden rounded-xl border bg-card'>
          {commands.map((command) => (
            <Command key={command.name} {...command} />
          ))}
        </ul>
      </Arrives>
    ))}
  </div>
);
