import { useId, useState } from 'react';

import {
  BAN_HOURS,
  isBan,
  MAX_NOTE_LENGTH,
  MEASURES,
  REASONS,
  type BanHours,
  type Because,
  type Measure,
  type Reason,
} from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { Dialog, DialogContent, DialogTitle } from '@/components/ui/dialog';
import { Input } from '@/components/ui/input';
import { blockPlayer } from '@/friends';
import { appoint, MEASURE_NAMES, REASON_NAMES, reportPlayer, sendOut, takeMeasure } from '@/moderation';
import { useCursor } from '@/mouse';
import { useStore, type Asking } from '@/store';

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
          ? 'The moderators also hear what they say now.'
          : 'The moderators also get what they wrote last.'}{' '}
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

const TITLES: Record<Asking['about'], (name: string) => string> = {
  block: () => 'Block',
  'send-out': () => 'Send out',
  'keep-out': () => 'Keep out',
  appoint: () => 'Moderator',
  report: (name) => `Report ${name}`,
  measure: (name) => name,
};

type Question = Exclude<Asking['about'], 'measure' | 'report'>;
const QUESTIONS: Record<
  Question,
  { action: string; ask: (name: string) => string; run: (id: string, name: string) => Promise<void> }
> = {
  block: { action: 'Block', ask: blockQuestion, run: blockPlayer },
  'send-out': {
    action: 'Send out',
    ask: (name: string) => `Send ${name} out of your camp? They can come back.`,
    run: (id: string, name: string) => sendOut(id, name, false),
  },
  'keep-out': {
    action: 'Keep out',
    ask: (name: string) =>
      `Send ${name} out of your camp for good? You can let them in again under Camp > Kept out. Guests stay out for a day.`,
    run: (id: string, name: string) => sendOut(id, name, true),
  },
  appoint: {
    action: 'Pick',
    ask: (name: string) =>
      `Have ${name} help to look after the whole game? They can warn, kick and ban others then, and go to every camp.`,
    run: appoint,
  },
};

function QuestionForm({ about, id, name, onDone }: { about: Question; id: string; name: string; onDone: () => void }) {
  const { action, ask, run } = QUESTIONS[about];
  return (
    <Sure
      question={ask(name)}
      action={action}
      onYes={() => {
        void run(id, name);
        onDone();
      }}
      onNo={onDone}
    />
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
          // What is chosen, and not the first there is to choose
          onOpenAutoFocus={(event) => {
            const chosen = (event.currentTarget as HTMLElement | null)?.querySelector<HTMLElement>('input:checked');
            if (!chosen) return;
            event.preventDefault();
            chosen.focus();
          }}
          // To the game
          onCloseAutoFocus={(event) => event.preventDefault()}
        >
          <DialogTitle className='truncate pr-8 font-display text-2xl leading-normal font-normal'>
            {TITLES[asking.about](asking.name)}
          </DialogTitle>
          {asking.about === 'measure' ? (
            <MeasureForm asking={asking} onDone={close} />
          ) : asking.about === 'report' ? (
            <ReportForm id={asking.id} name={asking.name} onDone={close} />
          ) : (
            <QuestionForm about={asking.about} id={asking.id} name={asking.name} onDone={close} />
          )}
        </DialogContent>
      )}
    </Dialog>
  );
}
