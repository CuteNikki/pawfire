import { cn } from 'cn';
import { ArrowLeft } from 'lucide-react';
import { useEffect, useRef, type ComponentProps, type KeyboardEvent, type ReactNode } from 'react';

import type { Target } from '@/camps';
import { Button } from '@/components/ui/button';
import { Dialog, DialogContent, DialogPanel, DialogTitle } from '@/components/ui/dialog';
import { codeOf } from '@/keys';
import type { Session } from '@/session';
import { useMenuSound } from '@/sound/interface';
import { campRank, useStore } from '@/store';

import { AccountPanel, SignInFirst } from './account';
import { CampPage } from './camp-page';
import { CampList, CAMPS_SIZE, NewCamp } from './camps';
import { CollectionCount, CollectionList } from './collection';
import { FriendList } from './friends';
import { LookEditor } from './look-editor';
import { MapPage } from './map-page';
import { isInChat } from './menu-chat';
import { useMenuSpace } from './menu-space';
import { ModerationPage } from './moderation-page';
import { OwnCamp } from './own-camp';
import { PartyPage } from './party';
import { Presets } from './presets';
import { SETTINGS_SIZE, SettingsTabs } from './settings';
import { SurpriseButton } from './surprise-button';

/** The list to pick from, or what was picked there. `own-camp` is where to change it, or make it. */
export type MenuPage =
  | 'list'
  | 'character'
  | 'catches'
  | 'camp'
  | 'map'
  | 'camps'
  | 'new-camp'
  | 'own-camp'
  | 'friends'
  | 'party'
  | 'moderation'
  | 'settings'
  | 'account';

/** Where Escape and the arrow lead from a page, unless it's the list. */
const BEFORE: Partial<Record<MenuPage, MenuPage | null>> = { list: null, 'new-camp': 'camps' };

/** Phones have no room to waste around what's on a page. */
const PAGE = 'small:p-3 max-sm:max-w-[calc(100%-1rem)]';

/** As wide as the window is high allows, for all of the map to be in sight. */
const MAP_SIZE = 'flex flex-col sm:max-w-[min(48rem,calc(100dvh-4rem))]';

const isWorld = (target: EventTarget | null) => target instanceof HTMLCanvasElement;
/** What can be used without closing what's open in the menu, such as a question about someone that was asked from there. */
const isBeside = (target: EventTarget | null) =>
  isWorld(target) || isInChat(target) || useStore.getState().asking !== null;

/** Up and down through the buttons. */
export function moveFocus(event: KeyboardEvent<HTMLElement>) {
  const step = { ArrowDown: 1, ArrowUp: -1 }[event.key];
  if (!step) return;
  event.preventDefault();
  const buttons = [...event.currentTarget.querySelectorAll('button')];
  const at = buttons.findIndex((button) => button === document.activeElement);
  buttons.at((at < 0 && step < 0 ? step : at + step) % buttons.length)?.focus();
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
  before,
  after,
  className,
  ...props
}: {
  session: Session | null;
  onBack: () => void;
  /** Above and below what's there to change. */
  before?: ReactNode;
  after?: ReactNode;
} & ComponentProps<typeof DialogPanel>) {
  const panel = useRef<HTMLDivElement>(null);
  useMenuSpace(panel, session);

  useEffect(() => {
    session?.setPosing(true);
    return () => session?.setPosing(false);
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
      className={cn(
        'inset-x-3 bottom-3 flex flex-col gap-4 p-4 md:inset-y-0 md:right-auto md:left-6 md:my-auto md:h-fit md:max-h-[calc(100dvh-1.5rem)] md:w-96 md:p-6',
        className,
        // The character needs its place above
        'max-md:max-h-[70dvh]',
      )}
      onInteractOutside={(event) => isBeside(event.target) && event.preventDefault()}
      {...props}
    >
      <Heading onBack={onBack}>Character</Heading>
      {before}
      <LookEditor />
      <div className='grid grid-cols-2 gap-2'>
        <Presets />
        <SurpriseButton />
      </div>
      {after}
    </DialogPanel>
  );
}

interface Props {
  session: Session | null;
  page: MenuPage | null;
  onPageChange: (page: MenuPage | null) => void;
  onJoin: (target: Target | null) => void;
  /** What the list is, for a menu that has it in here as well. */
  list?: (props: ComponentProps<typeof DialogContent>) => ReactNode;
  /** Where every page goes, for a menu that has them all in the same place. */
  panel?: string;
  character?: Pick<ComponentProps<typeof Character>, 'before' | 'after'>;
}

/** What there is to pick in the menu, before playing and meanwhile. Escape goes back from whatever is open. */
export function MenuPages({ session, page, onPageChange, onJoin, list, panel, character }: Props) {
  const isGuest = useStore((state) => state.account === 'guest');
  /** What the camp is called that they are at. */
  const here = useStore((state) => state.camp?.about.name);
  const mayChange = useStore((state) => (state.camp?.mayChange ?? false) || campRank(state) !== null);
  const mapKey = useStore((state) => state.settings.keys.map);

  useMenuSound(page !== null);

  const back = () => {
    const before = page && BEFORE[page];
    onPageChange(before === undefined ? 'list' : before);
  };
  const shared = {
    'aria-describedby': undefined,
    // Arrows and letters are for the menu while it's open
    'data-keys': true,
    onEscapeKeyDown: (event: globalThis.KeyboardEvent) => {
      event.preventDefault();
      // That one closes itself
      if (!event.repeat && !isInChat(event.target)) back();
    },
    onOpenAutoFocus: (event: Event) => {
      // On the menu itself, or what comes first or scrolls in it: Tab and the arrows go on from there
      event.preventDefault();
      if (!(event.currentTarget instanceof HTMLElement)) return;
      const { currentTarget: menu } = event;
      (menu.querySelector<HTMLElement>('[data-first], [data-scroll]') ?? menu).focus();
    },
    // To the game, which the button would take Space from
    onCloseAutoFocus: (event: Event) => event.preventDefault(),
  };

  /** The chat is behind what's in the middle, but next to a panel. */
  const showChat = () => !panel && onPageChange(null);
  const Page = panel ? DialogPanel : DialogContent;
  const at = (size?: string) =>
    panel
      ? {
          ...shared,
          className: cn(panel, 'small:p-3'),
          // The arrow does the same there
          showCloseButton: false,
          onInteractOutside: (event: Event) => isBeside(event.target) && event.preventDefault(),
        }
      : { ...shared, className: cn(PAGE, size) };

  const signInFirst = <SignInFirst>Sign in to make a camp of your own, which stays as you leave it.</SignInFirst>;
  return (
    // The world stays within reach next to the character, to look at it from all sides
    <Dialog
      key={page}
      modal={!panel && page !== 'character'}
      open={page !== null}
      onOpenChange={(open) => !open && onPageChange(null)}
    >
      {page === 'list' && list?.(shared)}
      {page === 'character' && <Character {...at()} {...character} session={session} onBack={back} />}
      {page === 'catches' && (
        <Page {...at('flex flex-col sm:max-w-3xl')}>
          <Heading onBack={back} note={<CollectionCount />}>
            Catches
          </Heading>
          <CollectionList />
        </Page>
      )}
      {page === 'camp' && session && (
        <Page {...at(mayChange ? SETTINGS_SIZE : undefined)}>
          <Heading onBack={back}>{here ?? 'Camp'}</Heading>
          <CampPage session={session} />
        </Page>
      )}
      {page === 'map' && session && (
        <Page
          {...at(MAP_SIZE)}
          // The key that opens it closes it, too
          onKeyDown={(event) => codeOf(event) === mapKey && !event.repeat && onPageChange(null)}
        >
          <Heading onBack={back}>Map</Heading>
          <MapPage session={session} />
        </Page>
      )}
      {page === 'camps' && (
        <Page {...at(CAMPS_SIZE)}>
          <Heading onBack={back}>{here ? 'Other camps' : 'Camps'}</Heading>
          <CampList onJoin={onJoin} {...(!panel && { onNew: () => onPageChange('new-camp') })} />
        </Page>
      )}
      {page === 'new-camp' && (
        <Page {...at(isGuest ? undefined : SETTINGS_SIZE)}>
          <Heading onBack={back}>Your camp</Heading>
          {isGuest ? signInFirst : <NewCamp onMade={onJoin} />}
        </Page>
      )}
      {page === 'own-camp' && (
        <Page {...at(isGuest ? undefined : SETTINGS_SIZE)}>
          <Heading onBack={back}>Your camp</Heading>
          {isGuest ? signInFirst : <OwnCamp onJoin={onJoin} />}
        </Page>
      )}
      {page === 'friends' && (
        <Page {...at(CAMPS_SIZE)}>
          <Heading onBack={back}>Friends</Heading>
          <FriendList onJoin={onJoin} onWrite={showChat} />
        </Page>
      )}
      {page === 'party' && (
        <Page {...at(CAMPS_SIZE)}>
          <Heading onBack={back}>Party</Heading>
          <PartyPage onJoin={onJoin} onWrite={showChat} onIntroduce={() => onPageChange('character')} />
        </Page>
      )}
      {page === 'moderation' && session && (
        <Page {...at(SETTINGS_SIZE)}>
          <Heading onBack={back}>Game moderation</Heading>
          <ModerationPage session={session} onGo={() => onPageChange(null)} />
        </Page>
      )}
      {page === 'settings' && (
        <Page {...at(SETTINGS_SIZE)}>
          <Heading onBack={back}>Settings</Heading>
          <SettingsTabs />
        </Page>
      )}
      {page === 'account' && (
        <Page {...at()}>
          <Heading onBack={back}>Account</Heading>
          <AccountPanel />
        </Page>
      )}
    </Dialog>
  );
}
