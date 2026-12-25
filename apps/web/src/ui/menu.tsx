import { ArrowLeft, Cat, Fish, LogOut, Play, Settings, Signpost, Tent, User, Users } from 'lucide-react';
import { useEffect, useRef, type ComponentProps, type KeyboardEvent, type ReactNode } from 'react';

import { Button } from '@/components/ui/button';
import { Dialog, DialogContent, DialogPanel, DialogTitle } from '@/components/ui/dialog';
import { isForInterface } from '@/game/controls';
import { useCursor } from '@/mouse';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { AccountPanel } from './account';
import { CampPage } from './camp-page';
import { CampList, CAMPS_SIZE, NewCamp } from './camps';
import { CollectionCount, CollectionList } from './collection';
import { AskingCount, FriendList } from './friends';
import { Logo } from './logo';
import { LookEditor } from './look-editor';
import { useMenuSpace } from './menu-space';
import { Presets } from './presets';
import { SETTINGS_SIZE, SettingsTabs } from './settings';
import { SurpriseButton } from './surprise-button';

/** The list to pick from, or what was picked there. */
export type MenuPage =
  'list' | 'character' | 'catches' | 'camp' | 'camps' | 'new-camp' | 'friends' | 'settings' | 'account';

/** Where Escape and the arrow lead from a page, unless it's the list. */
const BEFORE: Partial<Record<MenuPage, MenuPage | null>> = { list: null, 'new-camp': 'camps' };

interface Props {
  session: Session;
  page: MenuPage | null;
  /** Something else that Escape closes is open. */
  busy: boolean;
  onPageChange: (page: MenuPage | null) => void;
}

const isWorld = (target: EventTarget | null) => target instanceof HTMLCanvasElement;

/** Up and down through the buttons. */
function moveFocus(event: KeyboardEvent<HTMLElement>) {
  const step = { ArrowDown: 1, ArrowUp: -1 }[event.key];
  if (!step) return;
  event.preventDefault();
  const buttons = [...event.currentTarget.querySelectorAll('button')];
  const at = buttons.findIndex((button) => button === document.activeElement);
  buttons.at((at < 0 && step < 0 ? step : at + step) % buttons.length)?.focus();
}

function Entry(props: ComponentProps<typeof Button>) {
  return <Button variant='outline' size='lg' className='justify-start gap-3 text-base font-bold' {...props} />;
}

function Heading({ children, note, onBack }: { children: string; note?: ReactNode; onBack: () => void }) {
  return (
    <div className='flex items-center gap-2'>
      <Button
        variant='ghost'
        size='icon-sm'
        className='-ml-1.5 rounded-full'
        aria-label='Back'
        title='Back'
        onClick={onBack}
      >
        <ArrowLeft />
      </Button>
      <DialogTitle className='min-w-0 truncate pr-6 font-display text-2xl leading-normal font-normal'>
        {children}
      </DialogTitle>
      {note}
    </div>
  );
}

/** Next to the cat, which looks into the camera meanwhile. */
function Character({
  session,
  onBack,
  ...props
}: { session: Session; onBack: () => void } & ComponentProps<typeof DialogPanel>) {
  const panel = useRef<HTMLDivElement>(null);
  useMenuSpace(panel, session);

  useEffect(() => {
    session.setPosing(true);
    return () => session.setPosing(false);
  }, [session]);

  // Dragging the world turns the camera around the cat, and must not take the keys away from here
  useEffect(() => {
    const listeners = new AbortController();
    window.addEventListener('mousedown', (event) => isWorld(event.target) && event.preventDefault(), {
      signal: listeners.signal,
    });
    return () => listeners.abort();
  }, []);

  return (
    <DialogPanel
      ref={panel}
      data-pad='look'
      className='inset-x-3 bottom-3 flex max-h-[70dvh] flex-col gap-4 p-4 md:inset-y-0 md:right-auto md:left-6 md:my-auto md:h-fit md:max-h-[calc(100dvh-1.5rem)] md:w-96 md:p-6'
      onInteractOutside={(event) => isWorld(event.target) && event.preventDefault()}
      {...props}
    >
      <Heading onBack={onBack}>Character</Heading>
      <LookEditor />
      <div className='grid grid-cols-2 gap-2'>
        <Presets />
        <SurpriseButton />
      </div>
    </DialogPanel>
  );
}

/** The menu while playing. Escape opens it, and goes back from whatever is open in it. */
export function Menu({ session, page, busy, onPageChange }: Props) {
  useCursor(page !== null);
  const hasAccounts = useStore((state) => state.account !== null);
  const camp = useStore((state) => state.camp?.about.name ?? 'Camp');
  const mayChange = useStore((state) => state.camp?.mayChange ?? false);

  useEffect(() => {
    if (busy || page) return;
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        // Whatever it has just closed has taken care of it
        if (event.code !== 'Escape' || event.repeat || event.defaultPrevented || isForInterface(event)) return;
        event.preventDefault();
        onPageChange('list');
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  }, [busy, page, onPageChange]);

  const back = () => {
    const before = page && BEFORE[page];
    onPageChange(before === undefined ? 'list' : before);
  };
  /** One that may tell about a camp that couldn't be joined, but not about the last time. */
  const show = (page: MenuPage) => {
    useStore.setState({ error: null });
    onPageChange(page);
  };
  const shared = {
    'aria-describedby': undefined,
    // Arrows and letters are for the menu while it's open
    'data-keys': true,
    onEscapeKeyDown: (event: globalThis.KeyboardEvent) => {
      event.preventDefault();
      if (!event.repeat) back();
    },
    onOpenAutoFocus: (event: Event) => {
      // On the menu itself, or what scrolls in it: Tab and the arrows go on from there
      event.preventDefault();
      if (!(event.currentTarget instanceof HTMLElement)) return;
      const { currentTarget: menu } = event;
      (menu.querySelector<HTMLElement>('[data-scroll]') ?? menu).focus();
    },
    // To the game, which the button would take Space from
    onCloseAutoFocus: (event: Event) => event.preventDefault(),
  };

  return (
    // The world stays within reach next to the character, to look at it from all sides
    <Dialog
      key={page}
      modal={page !== 'character'}
      open={page !== null}
      onOpenChange={(open) => !open && onPageChange(null)}
    >
      {page === 'list' && (
        // 'Keep playing' closes it
        <DialogContent {...shared} showCloseButton={false} className='sm:max-w-xs' onKeyDown={moveFocus}>
          <DialogTitle>
            <Logo className='mx-auto h-12' />
          </DialogTitle>
          <div className='grid gap-2'>
            <Entry variant='default' onClick={() => onPageChange(null)}>
              <Play />
              Keep playing
            </Entry>
            <Entry onClick={() => onPageChange('character')}>
              <Cat />
              Character
            </Entry>
            <Entry onClick={() => onPageChange('catches')}>
              <Fish />
              Catches
            </Entry>
            <Entry onClick={() => onPageChange('camp')}>
              <Tent />
              Camp
            </Entry>
            {hasAccounts && (
              <>
                <Entry onClick={() => show('camps')}>
                  <Signpost />
                  Other camps
                </Entry>
                <Entry onClick={() => show('friends')}>
                  <Users />
                  Friends
                  <AskingCount className='ml-auto' />
                </Entry>
              </>
            )}
            <Entry onClick={() => onPageChange('settings')}>
              <Settings />
              Settings
            </Entry>
            {hasAccounts && (
              <Entry onClick={() => onPageChange('account')}>
                <User />
                Account
              </Entry>
            )}
            <Entry onClick={() => session.leave()}>
              <LogOut />
              Leave the camp
            </Entry>
          </div>
        </DialogContent>
      )}
      {page === 'character' && <Character {...shared} session={session} onBack={back} />}
      {page === 'catches' && (
        <DialogContent {...shared} className='flex flex-col sm:max-w-3xl'>
          <Heading onBack={back} note={<CollectionCount />}>
            Catches
          </Heading>
          <CollectionList />
        </DialogContent>
      )}
      {page === 'camp' && (
        <DialogContent {...shared} className={mayChange ? SETTINGS_SIZE : undefined}>
          <Heading onBack={back}>{camp}</Heading>
          <CampPage session={session} />
        </DialogContent>
      )}
      {page === 'camps' && (
        <DialogContent {...shared} className={CAMPS_SIZE}>
          <Heading onBack={back}>Other camps</Heading>
          <CampList onJoin={(target) => session.move(target)} onNew={() => onPageChange('new-camp')} />
        </DialogContent>
      )}
      {page === 'new-camp' && (
        <DialogContent {...shared} className={SETTINGS_SIZE}>
          <Heading onBack={back}>Your camp</Heading>
          <NewCamp onMade={(target) => session.move(target)} />
        </DialogContent>
      )}
      {page === 'friends' && (
        <DialogContent {...shared} className={CAMPS_SIZE}>
          <Heading onBack={back}>Friends</Heading>
          <FriendList onJoin={(target) => session.move(target)} />
        </DialogContent>
      )}
      {page === 'settings' && (
        <DialogContent {...shared} className={SETTINGS_SIZE}>
          <Heading onBack={back}>Settings</Heading>
          <SettingsTabs />
        </DialogContent>
      )}
      {page === 'account' && (
        <DialogContent {...shared}>
          <Heading onBack={back}>Account</Heading>
          <AccountPanel />
        </DialogContent>
      )}
    </Dialog>
  );
}
