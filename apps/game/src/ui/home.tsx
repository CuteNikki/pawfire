import { Shield, Signpost, Tent } from 'lucide-react';
import { useEffect, useId, useRef, useState } from 'react';

import { cleanText, EVERYONES_CAMP, MAX_NAME_LENGTH } from '@campfire/shared';
import { setTarget, type Target } from '@/camps';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { readModeration } from '@/moderation';
import type { Session } from '@/session';
import { myRole, setName, useStore } from '@/store';

import { AskingDialog } from './asking';
import { Problem, useCampList } from './camps';
import { Logo } from './logo';
import { MenuChat } from './menu-chat';
import { AccountEntry, count, Entries, Entry, Footer, MainEntry } from './menu-entries';
import { MenuPages, moveFocus, type MenuPage } from './menu-pages';
import { BESIDE, PANEL, Place } from './place';

/** The form for a name, whose button is somewhere else. */
const INTRODUCTION = 'introduction';

/** `first` if they have to say who they are before anything else. */
function NameField({ first, onSubmit }: { first: boolean; onSubmit: () => void }) {
  const id = useId();
  const isTouch = useStore((state) => state.device === 'touch');
  const name = useStore((state) => state.name);
  return (
    <form
      id={INTRODUCTION}
      className='grid gap-2'
      onSubmit={(event) => {
        event.preventDefault();
        onSubmit();
      }}
    >
      <label htmlFor={id} className='text-sm leading-normal font-bold'>
        Name
      </label>
      <Input
        id={id}
        // The keyboard of a phone would cover the rest
        data-first={first && !isTouch ? '' : undefined}
        value={name}
        maxLength={MAX_NAME_LENGTH}
        placeholder='Your name'
        autoComplete='off'
        spellCheck={false}
        onChange={(event) => setName(event.target.value)}
      />
    </form>
  );
}

/** What the game opens with: where to go from here, next to the player's character. */
export function Home({ session }: { session: Session | null }) {
  const account = useStore((state) => state.account);
  const name = useStore((state) => cleanText(state.name, MAX_NAME_LENGTH));
  const joining = useStore((state) => state.phase === 'joining');
  const unsupported = useStore((state) => state.unsupported);
  const error = useStore((state) => state.error);
  const target = useStore((state) => state.target);
  /** Without a name for as long as that isn't known. */
  const camp = target ? (target.name ?? 'The camp') : EVERYONES_CAMP.name;
  const isStaff = useStore((state) => myRole(state) !== null);
  const reports = useStore((state) => state.reports);
  const { answer } = useCampList();
  // How many reports are open, which only a camp would tell by itself
  useEffect(() => {
    if (isStaff) void readModeration();
  }, [isStaff]);
  const [page, setPage] = useState<MenuPage | null>(() => (useStore.getState().signInFailed ? 'account' : null));
  /** They were on their way to a camp, but have to say who they are first. */
  const [introducing, setIntroducing] = useState(false);
  const title = useRef<HTMLHeadingElement>(null);
  const list = useRef<HTMLDivElement>(null);
  /** The page opened with the keyboard, to go on from there afterwards. */
  const opened = useRef<MenuPage | null>(null);
  const ready = !joining && !unsupported;

  useEffect(() => {
    if (page) return;
    const entry = opened.current && list.current?.querySelector<HTMLElement>(`[data-page=${opened.current}]`);
    (entry || list.current)?.focus();
    opened.current = null;
  }, [page]);

  const show = (next: MenuPage | null) => {
    // Whatever went wrong before has been read by then
    useStore.setState({ error: null });
    setIntroducing(false);
    setPage(next === 'list' ? null : next);
  };
  const join = (to: Target | null) => {
    if (name) {
      session?.join(to);
      return;
    }
    setTarget(to);
    show('character');
    setIntroducing(true);
  };
  const opens = (next: MenuPage) => ({
    'data-page': next,
    onClick: ({ detail }: { detail: number }) => {
      if (detail === 0) opened.current = next;
      show(next);
    },
  });

  const all = answer && [...answer.camps, ...(answer.mine && !answer.mine.isPublic ? [answer.mine] : [])];
  const there = all?.find(({ code }) => code === (target?.code ?? null))?.players;
  const problem = unsupported ? 'This browser has no WebGL, which the game needs. Is hardware acceleration on?' : error;

  return (
    <div data-pad='look' className='contents'>
      {!page && (
        <>
          {/* The menu has no room for it on a phone */}
          <h1 ref={title} className='pointer-events-none absolute inset-x-0 top-0 screen-edges pb-0 md:hidden'>
            <Logo onWorld className='mx-auto h-12' />
          </h1>
          <Place session={session} title={title}>
            <h1 className='max-md:hidden'>
              <Logo className='mx-auto h-16 short:h-12 small:h-9' />
            </h1>
            <div
              ref={list}
              role='toolbar'
              aria-orientation='vertical'
              tabIndex={-1}
              data-keys
              aria-label='Menu'
              onKeyDown={moveFocus}
              className='@container flex flex-1 flex-col gap-4 outline-none small:gap-3'
            >
              <MainEntry
                type='submit'
                title={joining ? 'Joining...' : 'Play now'}
                status={there ? `${camp}, ${there} there now` : camp}
                disabled={!ready}
                onClick={() => join(target)}
              />
              <Problem>{problem}</Problem>
              <Entries opens={opens}>
                {account && (
                  <>
                    <Entry
                      {...opens('camps')}
                      icon={<Signpost />}
                      title='Camps'
                      status={answer ? `${count(answer.camps.length, 'camp')} to visit` : undefined}
                    />
                    <Entry
                      {...opens('own-camp')}
                      icon={<Tent />}
                      title='Your camp'
                      status={
                        answer?.mine?.name ?? (answer || account === 'guest' ? 'Make one of your own' : undefined)
                      }
                    />
                  </>
                )}
                {isStaff && (
                  <Entry
                    {...opens('moderation')}
                    icon={<Shield />}
                    title='Game moderation'
                    status={reports ? count(reports, 'open report') : 'Players and bans'}
                    asks={reports > 0}
                  />
                )}
              </Entries>
              {account && (
                <Footer>
                  <AccountEntry {...opens('account')} />
                </Footer>
              )}
            </div>
          </Place>
        </>
      )}
      <AskingDialog />
      {session && account && <MenuChat session={session} className={BESIDE} />}
      <MenuPages
        session={session}
        page={page}
        onPageChange={show}
        onJoin={join}
        panel={PANEL}
        character={{
          before: <NameField first={introducing} onSubmit={() => introducing && ready && name && session?.join()} />,
          after: introducing && (
            <>
              <Problem>{error}</Problem>
              <Button type='submit' form={INTRODUCTION} size='lg' className='px-4 font-bold' disabled={!ready || !name}>
                <span className='truncate'>
                  {joining ? 'Joining...' : `Join ${target && !target.name ? 'the camp' : camp}`}
                </span>
              </Button>
            </>
          ),
        }}
      />
    </div>
  );
}
