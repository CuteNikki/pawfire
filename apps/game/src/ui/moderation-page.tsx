import { useCallback, useEffect, useId, useState, type ComponentProps, type ReactNode } from 'react';

import {
  cleanText,
  isNameOf,
  MAX_CHAT_LENGTH,
  outranks,
  type Bars,
  type MeasureTaken,
  type ModerationAnswer,
  type Playing,
  type Report,
} from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import {
  closeReport,
  describeSince,
  describeUntil,
  dropGameModerator,
  liftMeasure,
  MEASURE_NAMES,
  momentOf,
  readModeration,
  REASON_NAMES,
} from '@/moderation';
import type { Session } from '@/session';
import { myRole, useStore } from '@/store';

import { Problem } from './camps';
import { StaffHistory } from './history';
import { Panels } from './panels';
import { Nobody, Row, Section, type Run } from './people';
import { ReportSound } from './report-sound';
import { GAME_MODERATOR, RoleBadge } from './role-badge';
import { Rows, SwitchRow, WideRow } from './rows';
import { useKeyName } from './use-key';

/** How often it's read again, in ms. */
const REFRESH = 5000;
/** How many are listed to pick from. More are found by typing. */
const CHOICES = 8;

/** Going to players, being unseen and the like need a camp to be at. */
const useIsAtCamp = () => useStore((state) => state.camp !== null);

interface Props {
  session: Session;
  /** Closes the menu, to see where the player went. */
  onGo: () => void;
}
interface ListProps extends Props {
  found: ModerationAnswer;
  run: Run;
}

const Small = (props: Omit<ComponentProps<typeof Button>, 'size' | 'type'>) => (
  <Button type='button' variant='outline' size='sm' className='font-bold' {...props} />
);
const Buttons = ({ children }: { children: ReactNode }) => (
  <div className='grid grid-cols-2 gap-2 *:only:col-span-full empty:hidden'>{children}</div>
);
/** One below the other, as wide as there's room. */
const Whole = ({ children }: { children: ReactNode }) => (
  <div className='grid min-w-0 grid-cols-1 content-start gap-6 @lg:col-span-full'>{children}</div>
);

const reasonOf = ({ reason, note }: Pick<Report, 'reason' | 'note'>) =>
  [REASON_NAMES[reason], note].filter(Boolean).join(', ');

function ReportRow({ report, session, run, onGo }: { report: Report } & Omit<ListProps, 'found'>) {
  const isAtCamp = useIsAtCamp();
  const { id, name, isGuest, by, at, camp, lines, player, before } = report;
  return (
    <Row
      one={report}
      status={`${isGuest ? 'Guest. ' : ''}Reported by ${by}, ${momentOf(at)}`}
      buttons={<Small onClick={() => run(closeReport(id))}>Done</Small>}
    >
      <div className='grid gap-1 rounded-lg bg-muted px-3 py-2 text-sm wrap-anywhere'>
        <p className='font-bold'>{reasonOf(report)}</p>
        <p className='text-muted-foreground'>
          At {camp}.{' '}
          {before ? `Warned, kicked or banned ${before === 1 ? 'once' : `${before} times`} before.` : 'Nothing before.'}
          {!player && ' Not playing right now.'}
        </p>
        {lines.map((line, i) => (
          // oxlint-disable-next-line react/no-array-index-key -- they never change
          <p key={i}>&quot;{line}&quot;</p>
        ))}
        <ReportSound report={report} />
      </div>
      <Buttons>
        {player && isAtCamp && (
          <Small
            onClick={() => {
              session.lookInto(id);
              onGo();
            }}
          >
            Join unseen
          </Small>
        )}
        <Small
          onClick={() =>
            useStore.setState({
              asking: { about: 'measure', target: { report: id }, name, measure: 'warn', reason: report.reason },
            })
          }
        >
          Do something
        </Small>
      </Buttons>
    </Row>
  );
}

const barNames = (bars: Bars) => Object.keys(bars).map((ban) => MEASURE_NAMES[ban as keyof Bars]);

function PlayingRow({ one, session, onGo }: { one: Playing } & Props) {
  const isAtCamp = useIsAtCamp();
  const you = useStore((state) => state.you);
  const isHere = useStore((state) => one.player in state.players);
  const mine = useStore((state) => myRole(state));
  const { player, name, role, isGuest, camp, bars } = one;
  const isBelow = outranks(mine, role);
  return (
    <Row
      one={one}
      mark={<RoleBadge role={role} />}
      status={[camp.name, isGuest && 'guest', ...barNames(bars)].filter(Boolean).join(', ')}
    >
      {player !== you && (
        <div className='grid grid-cols-[1fr_1fr_auto] gap-2 *:only:col-span-full'>
          {isAtCamp && (
            <>
              <Small
                onClick={() => {
                  session.goTo(player);
                  onGo();
                }}
              >
                Go to
              </Small>
              <Small disabled={!isBelow || !isHere} onClick={() => session.bring(player)}>
                Bring
              </Small>
            </>
          )}
          <Small
            disabled={!isBelow}
            onClick={() =>
              useStore.setState({ asking: { about: 'measure', target: { player }, name, measure: 'warn' } })
            }
          >
            Warn or ban
          </Small>
        </div>
      )}
    </Row>
  );
}

function Players({ found, ...props }: ListProps) {
  const [search, setSearch] = useState('');
  const wanted = search.trim().toLowerCase();
  const players = found.playing.filter(
    ({ name, camp }) => name.toLowerCase().includes(wanted) || camp.name.toLowerCase().includes(wanted),
  );
  return (
    <Whole>
      <Input
        aria-label='Search players'
        placeholder='Search by name or camp'
        value={search}
        onChange={({ target }) => setSearch(target.value)}
      />
      {players.length ? (
        <Section title={`${found.playing.length} playing`}>
          {players.map((one) => (
            <PlayingRow key={one.player} one={one} {...props} />
          ))}
        </Section>
      ) : (
        <Rows list>
          <Nobody>Nobody here has that name.</Nobody>
        </Rows>
      )}
    </Whole>
  );
}

function MeasureRow({ taken, run }: { taken: MeasureTaken; run: Run }) {
  const { id, measure, isGuest, by, at, until, liftedBy, isOn } = taken;
  const what = [
    `${MEASURE_NAMES[measure]}${isOn ? ` ${describeUntil(until)}` : ''}`,
    isGuest && 'guest',
    liftedBy && `ended by ${liftedBy}`,
  ];
  return (
    <Row
      one={taken}
      status={what.filter(Boolean).join(', ')}
      buttons={isOn && <Small onClick={() => run(liftMeasure(id))}>End it</Small>}
    >
      <p className='text-sm wrap-anywhere text-muted-foreground'>
        {reasonOf(taken)}. By {by}, {momentOf(at)}
      </p>
    </Row>
  );
}

function Measures({ found: { measures }, run }: ListProps) {
  if (!measures.length) {
    return (
      <Rows list>
        <Nobody>Nobody had to be warned, kicked or banned yet.</Nobody>
      </Rows>
    );
  }
  const rows = (isOn: boolean) =>
    measures.filter((one) => one.isOn === isOn).map((taken) => <MeasureRow key={taken.id} taken={taken} run={run} />);
  return (
    <Whole>
      <Section title='Going on'>{rows(true)}</Section>
      <Section title='Over'>{rows(false)}</Section>
    </Whole>
  );
}

function Announce({ session }: { session: Session }) {
  const id = useId();
  const [text, setText] = useState('');
  const message = cleanText(text, MAX_CHAT_LENGTH);
  return (
    <WideRow label='Tell everyone who plays' htmlFor={id}>
      <form
        className='flex items-center gap-2'
        onSubmit={(event) => {
          event.preventDefault();
          if (!message) return;
          session.announce(message);
          setText('');
        }}
      >
        <Input
          id={id}
          value={text}
          maxLength={MAX_CHAT_LENGTH}
          autoComplete='off'
          placeholder='Back in 5 minutes'
          onChange={({ target }) => setText(target.value)}
        />
        <Button type='submit' variant='outline' size='sm' className='font-bold' disabled={!message}>
          Send
        </Button>
      </form>
    </WideRow>
  );
}

/** Everyone who plays whom a developer could pick to look after the whole game. That's asked again, in a window of its own. */
function PickGameModerator({ playing }: Pick<ModerationAnswer, 'playing'>) {
  const [open, setOpen] = useState(false);
  const [search, setSearch] = useState('');
  const wanted = search.trim().toLowerCase();
  const some = playing.filter(({ name, role, isGuest }) => !isGuest && !role && name.toLowerCase().includes(wanted));
  const choose = ({ player: id, name, look, camp, since }: (typeof some)[number]) =>
    useStore.setState({
      asking: { about: 'game-moderator', id, name, look, camp: camp.name, ...(since && { since }) },
    });
  if (!open) return <Small onClick={() => setOpen(true)}>Add a game moderator</Small>;
  return (
    <div className='grid gap-3'>
      <Input
        aria-label='Search players with an account'
        placeholder='Players with an account'
        value={search}
        autoComplete='off'
        onChange={({ target }) => setSearch(target.value)}
      />
      <Rows list>
        {some.length ? (
          some.slice(0, CHOICES).map((one) => (
            <Row
              key={one.player}
              one={one}
              status={one.camp.name}
              buttons={
                <Small aria-label={`Make ${one.name} a game moderator`} onClick={() => choose(one)}>
                  Choose
                </Small>
              }
            >
              {one.since && some.some((other) => other !== one && isNameOf(other.name, one.name)) && (
                <p className='text-sm text-muted-foreground'>{describeSince(one.since)}</p>
              )}
            </Row>
          ))
        ) : (
          <Nobody>Nobody who plays with an account has that name.</Nobody>
        )}
      </Rows>
      <Small onClick={() => setOpen(false)}>Done</Small>
    </div>
  );
}

/** What those who look after the game can do for themselves, and whom developers pick to help them. */
function Tools({ found: { moderators, playing }, session, run }: ListProps) {
  const isAtCamp = useIsAtCamp();
  const isDeveloper = useStore((state) => myRole(state) === 'developer');
  const { hidden, flying } = useStore((state) => state.ghost);
  const touch = useStore((state) => state.device === 'touch');
  const hideKey = useKeyName('hide');
  const flyKey = useKeyName('fly');
  const upKey = useKeyName('jump');
  const downKey = useKeyName('sink');
  const fastKey = useKeyName('run');
  return (
    <>
      {isAtCamp ? (
        <Rows>
          <SwitchRow
            label={touch ? 'Invisible' : `Invisible (${hideKey})`}
            value={hidden}
            onChange={(on) => session.setHidden(on)}
          />
          <SwitchRow label={touch ? 'Fly' : `Fly (${flyKey})`} value={flying} onChange={(on) => session.setFlying(on)}>
            {touch
              ? 'While flying, every tap on the jump button lifts you. Nothing is in your way.'
              : `While flying, ${upKey} goes up and ${downKey} down, and ${fastKey} is faster. Nothing is in your way.`}
          </SwitchRow>
          {isDeveloper && <Announce session={session} />}
        </Rows>
      ) : (
        <Rows list>
          <Nobody>
            {isDeveloper
              ? 'Being invisible, flying and telling everyone something work once you are at a camp.'
              : 'Being invisible and flying work once you are at a camp.'}
          </Nobody>
        </Rows>
      )}
      {isDeveloper && (
        <>
          <Rows
            list
            title='Game moderators'
            about={
              <p className='text-sm text-muted-foreground'>
                They look after the whole game, at every camp. Camp moderators are something else: owners pick those for
                their own camp.
              </p>
            }
          >
            {moderators.length ? (
              moderators.map((one) => (
                <Row
                  key={one.id}
                  one={one}
                  mark={<RoleBadge role={GAME_MODERATOR} />}
                  buttons={
                    <Small
                      aria-label={`Remove ${one.name} as a game moderator`}
                      onClick={() => run(dropGameModerator(one.id))}
                    >
                      Remove
                    </Small>
                  }
                />
              ))
            ) : (
              <Nobody>None yet.</Nobody>
            )}
          </Rows>
          <Whole>
            <PickGameModerator playing={playing} />
          </Whole>
        </>
      )}
    </>
  );
}

/** For those who look after the whole game: what was reported, who plays, and what was done. */
export function ModerationPage(props: Props) {
  const [found, setFound] = useState<ModerationAnswer | null>(null);
  const [failed, setFailed] = useState(false);
  const open = useStore((state) => state.reports);
  const isAsking = useStore((state) => state.asking !== null);

  const take = useCallback((answer: ModerationAnswer | null) => {
    setFailed(!answer);
    if (answer) setFound(answer);
  }, []);
  // Also right after something was done, or reported
  useEffect(() => {
    if (isAsking) return;
    const read = () => void readModeration().then(take);
    read();
    const timer = setInterval(read, REFRESH);
    return () => clearInterval(timer);
  }, [take, isAsking, open]);

  const problem = <Problem>{failed ? "That didn't work. Check your connection and try again." : null}</Problem>;
  if (!found) return failed ? problem : <div className='min-h-0 flex-1 animate-pulse rounded-lg bg-muted' />;
  const run: Run = (action) => {
    void action.then(async (worked) => {
      take(await readModeration());
      if (!worked) setFailed(true);
    });
  };
  const list = { ...props, found, run };
  return (
    <>
      <p className='-mt-3 text-sm text-muted-foreground'>For the whole game, at every camp.</p>
      <Panels
        panels={[
          {
            name: found.reports.length ? `Reports (${found.reports.length})` : 'Reports',
            content: (
              <Rows list>
                {found.reports.length ? (
                  found.reports.map((report) => <ReportRow key={report.id} report={report} {...props} run={run} />)
                ) : (
                  <Nobody>Nothing was reported. All is well.</Nobody>
                )}
              </Rows>
            ),
          },
          { name: 'Players', content: <Players {...list} /> },
          { name: 'Bans', content: <Measures {...list} /> },
          { name: 'History', content: <StaffHistory /> },
          { name: 'Tools', content: <Tools {...list} /> },
        ]}
      />
      {problem}
    </>
  );
}
