import { cn } from 'cn';

import type { ChatGroup } from '@/chat-groups';
import type { Part } from '@/mentions';
import { useStore, type ChatLine, type Sender } from '@/store';

import { useJoined } from './joined';
import { Picture } from './picture';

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

/** Who wrote it, and who else can read it if not everyone can. */
function Name({ from, title }: { from: Sender; title: string | null }) {
  return (
    <p className='truncate'>
      <span className={cn('font-extrabold', colorOf(from.name))}>{from.name}</span>
      {title && <span className='text-xs font-semibold text-muted-foreground'> {title}</span>}
    </p>
  );
}

const PANEL_NOTES = {
  plain: 'text-muted-foreground',
  error: 'text-destructive',
  news: 'rounded-lg bg-secondary px-3 py-2 text-sm text-secondary-foreground ring-2 ring-primary ring-inset',
};
const WORLD_NOTES = {
  plain: 'rounded-xl bg-tag/75 text-tag-foreground',
  error: 'rounded-xl bg-destructive-fill text-white',
  news: 'rounded-xl bg-secondary text-secondary-foreground ring-2 ring-primary ring-inset',
};
const noteOf = ({ tone }: ChatLine) => (tone === 'error' || tone === 'news' ? tone : 'plain');

interface Props {
  group: ChatGroup;
}

/** In the panel, while the chat is open. */
export function PanelGroup({ group: { lines } }: Props) {
  const [first] = lines;
  if (!first) return null;
  const { from, title, parts } = first;
  if (!from) {
    return (
      <li className={cn('text-xs wrap-anywhere', !title && 'text-center text-balance', PANEL_NOTES[noteOf(first)])}>
        {title && <p className='text-sm font-bold text-foreground'>{title}</p>}
        <Words parts={parts} />
      </li>
    );
  }
  return (
    <li className='flex gap-2.5 text-sm'>
      <Face from={from} className='mt-0.5 touch:small:landscape:mt-1' />
      <div className='min-w-0 flex-1 wrap-anywhere'>
        <Name from={from} title={title} />
        {lines.map((line) => (
          <p key={line.key} className={cn(line.tone === 'whisper' && 'italic')}>
            <Words parts={line.parts} />
          </p>
        ))}
      </div>
    </li>
  );
}

/**
 * On top of the world while it's closed, like the speech bubbles there. They point to the face, which is at the edge of
 * the screen that the chat is at: the bottom, or the top on phones. Those of one person are joined on that side,
 * and on the other one wherever they reach.
 */
export function BubbleGroup({ group: { lines } }: Props) {
  const joined = useJoined(lines.length);
  const [first] = lines;
  if (!first) return null;
  const { from, title, parts } = first;
  if (!from) {
    return (
      <li
        className={cn(
          'w-fit max-w-full px-2.5 py-1 text-xs wrap-anywhere touch:small:landscape:nth-last-[n+3]:hidden',
          WORLD_NOTES[noteOf(first)],
        )}
      >
        {title && <p className='text-sm font-bold'>{title}</p>}
        <Words parts={parts} />
      </li>
    );
  }
  return (
    <li className='flex max-w-full items-end gap-1.5 touch:items-start touch:small:landscape:nth-last-[n+3]:hidden'>
      <Face from={from} className='shadow-md' />
      <div ref={joined} className='flex min-w-0 flex-col items-start gap-0.5'>
        {lines.map((line, i) => (
          <div
            key={line.key}
            className={cn(
              'max-w-full rounded-xl rounded-bl-sm bg-card px-3 py-1.5 text-sm wrap-anywhere text-card-foreground shadow-md not-first:rounded-tl-sm data-joins-above:rounded-tr-sm data-joins-below:rounded-br-sm touch:rounded-tl-sm touch:last:rounded-bl-xl',
              line.tone === 'whisper' && 'bg-accent text-accent-foreground',
            )}
          >
            {i === 0 && <Name from={from} title={title} />}
            <p className={cn('line-clamp-3', line.tone === 'whisper' && 'px-0.5 italic')}>
              <Words parts={line.parts} />
            </p>
          </div>
        ))}
      </div>
    </li>
  );
}
