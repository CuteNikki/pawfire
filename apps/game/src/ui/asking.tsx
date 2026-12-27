import { cn } from 'cn';
import { TriangleAlert } from 'lucide-react';
import { useId, useState } from 'react';

import {
  BAN_HOURS,
  isBan,
  isNameOf,
  MAX_NAME_LENGTH,
  MAX_NOTE_LENGTH,
  MEASURES,
  REASONS,
  shorten,
  type BanHours,
  type Because,
  type Measure,
  type Reason,
} from '@campfire/shared';
import { dropCampModerator, pickCampModerator, sendOut, stopHelping } from '@/camp-team';
import { Button } from '@/components/ui/button';
import { Dialog, DialogContent, DialogTitle } from '@/components/ui/dialog';
import { Input } from '@/components/ui/input';
import { blockPlayer } from '@/friends';
import { describeSince, MEASURE_NAMES, pickGameModerator, REASON_NAMES, reportPlayer, takeMeasure } from '@/moderation';
import { useCursor } from '@/mouse';
import { useStore, type Asking } from '@/store';

import { Picture } from './picture';
import { CampModeratorBadge, GAME_MODERATOR, RoleBadge } from './role-badge';
import { PickRow, Rows, WideRow } from './rows';
import { blockQuestion, Sure } from './sure';

const HOURS = { 1: '1 hour', 24: '1 day', 168: '7 days', 720: '30 days', good: 'For good' } as const;
type Hours = keyof typeof HOURS;
const nameOfHours = (hours: BanHours) => String(hours ?? 'good') as `${Hours}`;

/** Why, in one word and maybe in some more. */
function Why({ why, onChange }: { why: Because; onChange: (why: Because) => void }) {
  const id = useId();
  return (
    <>
      <PickRow
        label='Reason'
        names={REASON_NAMES}
        options={REASONS}
        value={why.reason}
        onChange={(reason) => onChange({ ...why, reason })}
      />
      <WideRow label='What happened' htmlFor={id}>
        <Input
          id={id}
          value={why.note}
          maxLength={MAX_NOTE_LENGTH}
          autoComplete='off'
          placeholder='Optional'
          onChange={({ target }) => onChange({ ...why, note: target.value })}
        />
      </WideRow>
    </>
  );
}

interface ButtonsProps {
  action: string;
  isBusy?: boolean;
  onYes: () => void;
  onNo: () => void;
}
function Buttons({ action, isBusy, onYes, onNo }: ButtonsProps) {
  return (
    <div className='grid grid-cols-2 gap-2'>
      <Button type='button' variant='outline' className='font-bold' onClick={onNo}>
        Cancel
      </Button>
      <Button type='button' variant='destructive' className='font-bold' disabled={isBusy} onClick={onYes}>
        {action}
      </Button>
    </div>
  );
}

/** What to do about someone, for those who look after the game. */
function MeasureForm({ asking, onDone }: { asking: Extract<Asking, { about: 'measure' }>; onDone: () => void }) {
  const [measure, setMeasure] = useState<Measure>(asking.measure);
  const [why, setWhy] = useState<Because>({ reason: asking.reason ?? ('insults' satisfies Reason), note: '' });
  const [hours, setHours] = useState<BanHours>(24);
  const [isBusy, setIsBusy] = useState(false);
  return (
    <>
      <Rows>
        <PickRow label='What' names={MEASURE_NAMES} options={MEASURES} value={measure} onChange={setMeasure} />
        <PickRow
          label='How long'
          names={HOURS}
          options={BAN_HOURS.map(nameOfHours)}
          value={nameOfHours(hours)}
          disabled={!isBan(measure)}
          onChange={(picked) => setHours(BAN_HOURS.find((one) => nameOfHours(one) === picked) ?? null)}
        />
        <Why why={why} onChange={setWhy} />
      </Rows>
      <p className='text-sm text-muted-foreground'>
        They get to read the reason and what happened, but not who did it.
      </p>
      <Buttons
        action={MEASURE_NAMES[measure]}
        isBusy={isBusy}
        onYes={() => {
          setIsBusy(true);
          // The lists behind it are read again once it's gone, and have to know of it by then
          void takeMeasure(asking.target, asking.name, {
            ...why,
            measure,
            hours: isBan(measure) ? hours : null,
          }).finally(onDone);
        }}
        onNo={onDone}
      />
    </>
  );
}

function ReportForm({ id, name, onDone }: { id: string; name: string; onDone: () => void }) {
  const [why, setWhy] = useState<Because>({ reason: 'insults', note: '' });
  return (
    <>
      <Rows>
        <Why why={why} onChange={setWhy} />
      </Rows>
      <p className='text-sm text-muted-foreground'>
        {why.reason === 'voice'
          ? 'The game moderators also hear what they say now.'
          : 'The game moderators also get what they wrote last.'}{' '}
        {name} isn&apos;t told about it.
      </p>
      <Buttons
        action='Report'
        onYes={() => {
          void reportPlayer(id, name, why);
          onDone();
        }}
        onNo={onDone}
      />
    </>
  );
}

/** The one of theirs, with their badge beside it. */
const CAMP_MODERATOR = () => 'Camp moderator';
const TITLES: Record<Asking['about'], (name: string) => string> = {
  block: () => 'Block',
  'send-out': () => 'Send out',
  'keep-out': () => 'Keep out',
  'camp-moderator': CAMP_MODERATOR,
  'drop-camp-moderator': CAMP_MODERATOR,
  'stop-helping': CAMP_MODERATOR,
  'game-moderator': () => 'Game moderator',
  report: (name) => `Report ${name}`,
  measure: (name) => name,
};

type Question = Exclude<Asking['about'], 'measure' | 'report' | 'game-moderator'>;
const QUESTIONS: Record<
  Question,
  {
    action: string;
    isGood?: boolean;
    ask: (name: string, camp: string) => string;
    run: (id: string, name: string, camp: string) => Promise<unknown>;
  }
> = {
  block: { action: 'Block', ask: blockQuestion, run: blockPlayer },
  'send-out': {
    action: 'Send out',
    ask: (name: string, camp: string) => `Send ${name} out of ${camp}? They can come back.`,
    run: (id: string, name: string) => sendOut(id, name, false),
  },
  'keep-out': {
    action: 'Keep out',
    ask: (name: string, camp: string) =>
      `Send ${name} out of ${camp} for good? You can let them in again under Camp > People. Guests stay out for a day.`,
    run: (id: string, name: string) => sendOut(id, name, true),
  },
  'camp-moderator': {
    action: 'Make camp moderator',
    isGood: true,
    ask: (name: string, camp: string) =>
      `Make ${name} a camp moderator of ${camp}? Only at ${camp}, they can send visitors out and keep them out, and change its name, tags, time, weather and season. They can do nothing at other camps.`,
    run: pickCampModerator,
  },
  'drop-camp-moderator': {
    action: 'Remove',
    ask: (name: string, camp: string) =>
      `Remove ${name} as a camp moderator of ${camp}? To pick them again, both of you have to be there.`,
    run: dropCampModerator,
  },
  'stop-helping': {
    action: 'Stop',
    ask: (name: string) => `Stop being a camp moderator of ${name}? Only its owner can pick you again.`,
    run: (id: string) => stopHelping(id),
  },
};

function QuestionForm({ asking, onDone }: { asking: Extract<Asking, { about: Question }>; onDone: () => void }) {
  const { about, id, name } = asking;
  const { action, isGood = false, ask, run } = QUESTIONS[about];
  const here = useStore((state) => state.camp?.about.name ?? 'your camp');
  const camp = ('camp' in asking && asking.camp) || here;
  return (
    <Sure
      question={ask(name, camp)}
      action={action}
      isGood={isGood}
      onYes={() => {
        // The list behind it is read again once it's gone, and has to know of it by then
        void run(id, name, camp).finally(onDone);
      }}
      onNo={onDone}
    />
  );
}

/**
 * Having someone look after the whole game, which looks like nothing else that's asked, and takes typing their name. No key does it: the
 * field isn't part of a form, and it starts at Cancel.
 */
function GameModeratorForm({
  asking: { id, name, look, camp, since },
  onDone,
}: {
  asking: Extract<Asking, { about: 'game-moderator' }>;
  onDone: () => void;
}) {
  const field = useId();
  const [typed, setTyped] = useState('');
  return (
    <>
      <div className='flex items-center gap-3 text-sm wrap-anywhere text-muted-foreground'>
        <span className='size-14 shrink-0 overflow-hidden rounded-full bg-accent'>
          <Picture look={look} />
        </span>
        <div className='min-w-0'>
          <p className='text-base font-bold text-foreground'>{name}</p>
          <p>At {camp}</p>
          {since && <p>{describeSince(since)}</p>}
        </div>
      </div>
      <div className='grid gap-3 rounded-lg bg-destructive-fill p-4 text-sm text-white'>
        <p className='flex items-center gap-2 text-base font-bold'>
          <TriangleAlert aria-hidden className='size-5 shrink-0' />
          For the whole game
        </p>
        <p>
          As a game moderator, <span className='font-bold wrap-anywhere'>{name}</span> can:
        </p>
        <ul className='grid list-disc gap-1 pl-5'>
          <li>warn, kick and ban anyone from the whole game, at every camp</li>
          <li>read every report, and hear what was said around it</li>
          <li>go to every camp, also without being seen</li>
        </ul>
        <p>For only one camp, its owner picks a camp moderator.</p>
      </div>
      <div className='grid gap-2 text-sm'>
        <label htmlFor={field} className='font-bold wrap-anywhere'>
          Type {name} to go on
        </label>
        <Input
          id={field}
          value={typed}
          autoComplete='off'
          spellCheck={false}
          onChange={({ target }) => setTyped(shorten(target.value, MAX_NAME_LENGTH))}
        />
      </div>
      <div className='grid gap-2'>
        <Button type='button' variant='outline' className='font-bold' data-start onClick={onDone}>
          Cancel
        </Button>
        <Button
          type='button'
          variant='destructive'
          className='font-bold'
          disabled={!isNameOf(name, typed)}
          onClick={() => {
            // The list behind it is read again once it's gone
            void pickGameModerator(id, name, typed).finally(onDone);
          }}
        >
          Make game moderator
        </Button>
      </div>
    </>
  );
}

/** Asks once more before something is done about someone, or for what it takes. */
export function AskingDialog() {
  const asking = useStore((state) => state.asking);
  useCursor(asking !== null);
  const close = () => useStore.setState({ asking: null });
  return (
    <Dialog open={asking !== null} onOpenChange={(open) => !open && close()}>
      {asking && (
        <DialogContent
          aria-describedby={undefined}
          data-keys
          className={cn(asking.about === 'game-moderator' && 'border-4 border-destructive-fill')}
          // What is chosen, and not the first there is to choose, or where nothing happens by accident
          onOpenAutoFocus={(event) => {
            const chosen = (event.currentTarget as HTMLElement | null)?.querySelector<HTMLElement>(
              'input:checked, [data-start]',
            );
            if (!chosen) return;
            event.preventDefault();
            chosen.focus();
          }}
          // To the game
          onCloseAutoFocus={(event) => event.preventDefault()}
        >
          <DialogTitle className='flex items-center gap-2 pr-8 font-display text-2xl leading-normal font-normal'>
            <span className='truncate'>{TITLES[asking.about](asking.name)}</span>
            {TITLES[asking.about] === CAMP_MODERATOR && <CampModeratorBadge />}
            {asking.about === 'game-moderator' && <RoleBadge role={GAME_MODERATOR} />}
          </DialogTitle>
          {asking.about === 'measure' ? (
            <MeasureForm asking={asking} onDone={close} />
          ) : asking.about === 'report' ? (
            <ReportForm id={asking.id} name={asking.name} onDone={close} />
          ) : asking.about === 'game-moderator' ? (
            <GameModeratorForm asking={asking} onDone={close} />
          ) : (
            <QuestionForm asking={asking} onDone={close} />
          )}
        </DialogContent>
      )}
    </Dialog>
  );
}
