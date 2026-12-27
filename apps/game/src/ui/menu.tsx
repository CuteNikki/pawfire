import { FlameKindling, LogOut, Map, Shield, Signpost, Tent } from 'lucide-react';
import { useEffect, useState, type ComponentProps } from 'react';

import { DialogContent, DialogTitle } from '@/components/ui/dialog';
import { isForInterface } from '@/game/controls';
import { codeOf } from '@/keys';
import { useCursor } from '@/mouse';
import type { Session } from '@/session';
import { myRole, useStore } from '@/store';

import { useCampList } from './camps';
import { Logo } from './logo';
import { AccountEntry, count, Entries, Entry, Footer, FooterEntry, MainEntry } from './menu-entries';
import { MenuPages, moveFocus, type MenuPage } from './menu-pages';
import { useKey } from './use-key';

interface Props {
  session: Session;
  page: MenuPage | null;
  /** Something else that Escape closes is open. */
  busy: boolean;
  onPageChange: (page: MenuPage | null) => void;
}

/** What Escape opens. */
function List({
  onPlay,
  onOpen,
  onRespawn,
  onLeave,
  ...props
}: {
  onPlay: () => void;
  onOpen: (page: MenuPage) => void;
  onRespawn: () => void;
  onLeave: () => void;
} & ComponentProps<typeof DialogContent>) {
  const hasAccounts = useStore((state) => state.account !== null);
  const about = useStore((state) => state.camp?.about);
  const players = useStore((state) => Object.keys(state.players).length);
  const isStaff = useStore((state) => myRole(state) !== null);
  const reports = useStore((state) => state.reports);
  const mapKey = useStore((state) => state.settings.keys.map);
  const { answer } = useCampList();
  const others = answer?.camps.filter(({ code }) => code !== about?.code).length;
  const opens = (page: MenuPage) => ({ onClick: () => onOpen(page) });

  return (
    // 'Keep playing' closes it
    <DialogContent
      {...props}
      showCloseButton={false}
      className='flex flex-col gap-5 sm:max-w-104 sm:low:max-w-xl small:gap-3 small:p-4 small:max-[22rem]:p-3'
      onKeyDown={(event) => {
        moveFocus(event);
        if (codeOf(event) === mapKey && !event.repeat) onOpen('map');
      }}
    >
      <DialogTitle>
        <Logo className='mx-auto h-16 small:h-8' />
      </DialogTitle>
      <MainEntry title='Keep playing' status={about?.name ?? ''} onClick={onPlay} />
      <Entries opens={opens}>
        <Entry {...opens('camp')} icon={<Tent />} title='Camp' status={about && `${players} of ${about.size} here`} />
        <Entry {...opens('map')} action='map' icon={<Map />} title='Map' status='See who is where' />
        {hasAccounts && (
          <Entry
            {...opens('camps')}
            icon={<Signpost />}
            title='Other camps'
            status={
              others === undefined
                ? undefined
                : others
                  ? `${count(others, 'camp')} to visit`
                  : 'Make one, or use a code'
            }
          />
        )}
        {isStaff && (
          <Entry
            {...opens('moderation')}
            icon={<Shield />}
            title='Game moderation'
            status={reports ? count(reports, 'open report') : 'Players, bans and tools'}
            asks={reports > 0}
          />
        )}
      </Entries>
      <Footer>
        {hasAccounts && <AccountEntry {...opens('account')} />}
        <FooterEntry icon={<FlameKindling />} title='Back to the fire' onClick={onRespawn} />
        <FooterEntry icon={<LogOut />} title='Leave the camp' onClick={onLeave} />
      </Footer>
    </DialogContent>
  );
}

/** The menu while playing. Escape opens it, and goes back from whatever is open in it. */
export function Menu({ session, page, busy, onPageChange }: Props) {
  /** Whether the map was opened by its key, so that there's no menu to go back to. */
  const [isMapOnly, setMapOnly] = useState(false);
  useCursor(page !== null);

  useEffect(() => {
    if (busy || page) return;
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        // Whatever it has just closed has taken care of it
        if (event.repeat || event.defaultPrevented || isForInterface(event)) return;
        if (event.code !== 'Escape' || event.ctrlKey || event.metaKey || event.altKey) return;
        event.preventDefault();
        setMapOnly(false);
        onPageChange('list');
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  }, [busy, page, onPageChange]);

  useKey(
    'map',
    () => {
      setMapOnly(true);
      onPageChange('map');
    },
    { on: !busy && !page },
  );

  /** One that may tell about a camp that couldn't be joined, but not about the last time. */
  const show = (page: MenuPage) => {
    useStore.setState({ error: null });
    onPageChange(page);
  };

  const respawn = () => {
    session.respawn();
    onPageChange(null);
  };

  return (
    <MenuPages
      session={session}
      page={page}
      onPageChange={(next) => onPageChange(isMapOnly && page === 'map' ? null : next)}
      onJoin={(target) => session.move(target)}
      list={(props) => (
        <List
          {...props}
          onPlay={() => onPageChange(null)}
          onOpen={show}
          onRespawn={respawn}
          onLeave={() => session.leave()}
        />
      )}
    />
  );
}
