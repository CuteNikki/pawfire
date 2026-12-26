import { cn } from 'cn';
import { Headset, Lock, LogIn, LogOut, TriangleExclamationPoint } from 'lucide-react';

import type { ChatGroup } from '@/chat-groups';
import type { Part } from '@/mentions';
import { useStore, type ChatLine, type Sender } from '@/store';

import { useJoined } from './joined';
import { Picture } from './picture';
import { useSnug } from './snug';

const NAME_COLORS = [
  'text-(--name-orange)',
  'text-(--name-green)',
  'text-(--name-violet)',
  'text-(--name-blue)',
  'text-(--name-pink)',
];

/** Always the same one for a name. */
function colorOf(name: string) {
  let hash = 0x811c9dc5;
  for (const letter of name) hash = Math.imul(hash ^ (letter.codePointAt(0) ?? 0), 0x01000193) >>> 0;
  return NAME_COLORS[(hash >>> 8) % NAME_COLORS.length];
}

/** Whoever wrote something, or the first letter of their name until there's a picture. */
function Face({ from: { name, player, portrait, look }, className }: { from: Sender; className?: string }) {
  const now = useStore((state) => (player ? state.players[player]?.portrait : null));
  const picture = now ?? portrait;
  return (
    <span
      aria-hidden
      className={cn(
        'grid size-8 shrink-0 place-items-center overflow-hidden rounded-full bg-secondary text-sm font-bold text-secondary-foreground',
        className,
      )}
    >
      {picture ? <img src={picture} alt='' className='size-full' /> : look ? <Picture look={look} /> : [...name][0]}
    </span>
  );
}

const Words = ({ parts }: { parts: readonly Part[] }) =>
  parts.map(({ text, mention }, i) =>
    mention ? (
      <strong key={i} className='font-extrabold'>
        {text}
      </strong>
    ) : (
      text
    ),
  );

/** What only some can read. The icons are those of the text field, as not everyone sees the colors apart. */
const CIRCLES = {
  party: { icon: Headset, title: 'text-party-foreground', fill: 'bg-party' },
  whisper: { icon: Lock, title: 'text-whisper-foreground', fill: 'bg-whisper' },
};
const circleOf = ({ tone }: ChatLine) => (tone === 'party' || tone === 'whisper' ? CIRCLES[tone] : null);

/** Who wrote it, and who else can read it if not everyone can. */
function Name({ from, line }: { from: Sender; line: ChatLine }) {
  const circle = circleOf(line);
  return (
    <p className='truncate'>
      <span className={cn('font-extrabold', colorOf(from.name))}>{from.name}</span>{' '}
      {circle && (
        <span className={cn('text-xs font-semibold', circle.title)}>
          <circle.icon aria-hidden className='mx-1 inline size-3.5 align-text-bottom' />
          {line.title}
        </span>
      )}
    </p>
  );
}

const PANEL_NOTES = {
  plain: 'text-muted-foreground',
  error: 'text-destructive',
  news: 'rounded-lg bg-secondary px-3 py-2 text-sm text-secondary-foreground border-2 border-primary dark:border-ring',
};
const WORLD_NOTES = {
  plain: 'rounded-xl bg-tag/75 text-tag-foreground',
  error: 'rounded-xl bg-destructive-fill text-white',
  news: 'rounded-xl bg-secondary text-secondary-foreground border-2 border-primary dark:border-ring',
};
const ICONS = { joined: LogIn, left: LogOut, error: TriangleExclamationPoint };
const noteOf = ({ tone }: ChatLine) => (tone === 'error' || tone === 'news' ? tone : 'plain');

/** What the game says, with an icon if someone comes or goes, or if something didn't work: not everyone sees the red. */
function Note({ line: { tone, title, parts }, titleClass }: { line: ChatLine; titleClass?: string }) {
  const Icon = tone === 'joined' || tone === 'left' || tone === 'error' ? ICONS[tone] : null;
  return (
    <>
      {title && <p className={cn('text-sm font-bold', titleClass)}>{title}</p>}
      {Icon && <Icon aria-hidden className='mr-1.5 inline size-3.5 align-text-bottom' />}
      <Words parts={parts} />
    </>
  );
}

interface Props {
  group: ChatGroup;
}

/** In the panel, while the chat is open. */
export function PanelGroup({ group: { lines } }: Props) {
  const [first] = lines;
  if (!first) return null;
  const { from, title } = first;
  const circle = circleOf(first);
  if (!from) {
    return (
      <li
        className={cn(
          'text-xs wrap-anywhere',
          title ? 'text-pretty' : 'text-center text-balance',
          PANEL_NOTES[noteOf(first)],
        )}
      >
        <Note line={first} titleClass='text-foreground' />
      </li>
    );
  }
  return (
    <li
      className={cn(
        'flex gap-2.5 text-sm',
        // The faces stay in line with the others
        circle && '-mx-2 rounded-lg p-2 touch:small:landscape:py-1',
        circle?.fill,
      )}
    >
      <Face from={from} className='mt-0.5 touch:small:landscape:mt-1' />
      <div className='min-w-0 flex-1 wrap-anywhere'>
        <Name from={from} line={first} />
        {lines.map((line) => (
          <p key={line.key}>
            <Words parts={line.parts} />
          </p>
        ))}
      </div>
    </li>
  );
}

const FACE_GAP = 'gap-1.5';
/** Phones on their side only have room for the last few. */
const HIDDEN_SIDEWAYS = 'touch:small:landscape:nth-last-[n+3]:hidden';

/** What the game says while the chat is closed, next to the face of whomever it's about. */
function WorldNote({ line }: { line: ChatLine }) {
  const snug = useSnug<HTMLDivElement>();
  return (
    <li className={cn('flex max-w-full items-center', FACE_GAP, HIDDEN_SIDEWAYS)}>
      {line.who ? <Face from={line.who} className='shadow-md' /> : <span className='w-8 shrink-0' />}
      <div ref={snug} className={cn('min-w-0 px-4 py-2 text-xs text-balance wrap-anywhere', WORLD_NOTES[noteOf(line)])}>
        <Note line={line} />
      </div>
    </li>
  );
}

/**
 * On top of the world while it's closed, like the speech bubbles there. They point to the face, which is at the edge of
 * the screen that the chat is at: the bottom, or the top on phones. Those of one person are joined on the side of the
 * face, on phones down to the last one, and on the other side wherever they reach. What the game says is in line with
 * them.
 */
export function BubbleGroup({ group: { lines } }: Props) {
  const joined = useJoined(lines.length);
  const [first] = lines;
  if (!first) return null;
  const { from } = first;
  if (!from) return <WorldNote line={first} />;
  return (
    <li className={cn('flex max-w-full items-end touch:items-start', FACE_GAP, HIDDEN_SIDEWAYS)}>
      <Face from={from} className='shadow-md' />
      <div ref={joined} className='flex min-w-0 flex-col items-start gap-0.5'>
        {lines.map((line, i) => (
          <div
            key={line.key}
            className={cn(
              'max-w-full rounded-xl rounded-bl-sm bg-card px-4 py-2 text-sm wrap-anywhere text-card-foreground shadow-md not-first:rounded-tl-sm data-joins-above:rounded-tr-sm data-joins-below:rounded-br-sm touch:rounded-tl-sm touch:only:rounded-bl-xl',
              circleOf(line)?.fill,
            )}
          >
            {i === 0 && <Name from={from} line={line} />}
            <p className='line-clamp-3'>
              <Words parts={line.parts} />
            </p>
          </div>
        ))}
      </div>
    </li>
  );
}
