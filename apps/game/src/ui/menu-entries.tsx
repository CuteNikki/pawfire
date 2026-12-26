import { cn } from 'cn';
import { ChevronRight, Fish, Headset, Settings, Users } from 'lucide-react';
import { useEffect, type ComponentProps, type ReactNode } from 'react';

import { cleanText, FINDS, MAX_NAME_LENGTH, PARTY_SIZE } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { readFriends } from '@/friends';
import { SPECIES_NAMES } from '@/game/looks';
import type { Action } from '@/keys';
import { useStore } from '@/store';

import { PersonPicture } from './account';
import { ActionKey } from './key';
import type { MenuPage } from './menu-pages';
import { Picture } from './picture';

/** How often friends are read again, in ms. News about them only come by themselves while playing. */
const REFRESH = 5000;

/** What most open the menu for. */
export function MainEntry({ title, status, ...props }: { title: string; status: string } & ComponentProps<'button'>) {
  return (
    <Button type='button' className='h-16 w-full flex-col gap-0 rounded-lg px-4 py-0 small:h-13' {...props}>
      <span className='font-display text-xl leading-tight font-normal'>{title}</span>
      <span className='max-w-full truncate leading-tight'>{status}</span>
    </Button>
  );
}

/** For icons and titles to be in line, whatever kind of row they're in. */
const ROW =
  'group/entry relative w-full min-w-0 justify-start gap-3 rounded-lg px-3 has-[>svg]:px-3 small:gap-1.5 small:px-2.5 small:has-[>svg]:px-2.5 small:max-[22rem]:gap-1 small:max-[22rem]:px-2 small:max-[22rem]:has-[>svg]:px-2';
/** Around an icon, which stands out from a hovered row. Small menus have no room for a circle. */
const ICON =
  'grid shrink-0 place-items-center overflow-hidden rounded-full bg-accent text-accent-foreground transition-colors group-hover/entry:bg-card small:size-6 small:bg-transparent small:group-hover/entry:bg-transparent';

/** Something to open, and what there is to know about it already. */
export function Entry({
  icon,
  title,
  status,
  asks = false,
  action,
  ...props
}: {
  icon: ReactNode;
  title: string;
  status: string | undefined;
  /** Something in there waits for an answer. */
  asks?: boolean;
  /** What there's a key for that opens it too. */
  action?: Action;
} & ComponentProps<'button'>) {
  return (
    <Button type='button' variant='ghost' className={cn(ROW, 'h-14 bg-muted text-left small:h-11')} {...props}>
      <span className={cn(ICON, 'size-10 [&_svg]:size-5')}>{icon}</span>
      <span className='min-w-0 flex-1 leading-snug'>
        <span className='block truncate text-base font-bold small:text-sm'>{title}</span>
        <span className='block h-5 truncate text-sm font-normal text-muted-foreground small:hidden'>{status}</span>
      </span>
      {asks && (
        <span aria-hidden className='size-2.5 rounded-full bg-primary small:absolute small:top-1.5 small:right-1.5' />
      )}
      {action && <ActionKey action={action} />}
      <ChevronRight className='text-muted-foreground small:hidden' />
    </Button>
  );
}

export const count = (number: number, one: string, many = `${one}s`) => `${number} ${number === 1 ? one : many}`;

function useFriendStatus() {
  const isSignedIn = useStore((state) => state.account === 'signed-in');
  const friends = useStore((state) => state.friends);
  useEffect(() => {
    const timer = setInterval(() => void readFriends(), REFRESH);
    return () => clearInterval(timer);
  }, []);
  if (!isSignedIn) return 'Play together';
  if (!friends) return undefined;
  if (friends.asking.length) return `${count(friends.asking.length, 'player wants', 'players want')} to be friends`;
  if (!friends.friends.length) return 'None yet';
  return `${friends.friends.filter(({ isOnline }) => isOnline).length} of ${friends.friends.length} online`;
}

/** Parties are only for those who play. */
function PartyEntry(props: ComponentProps<'button'>) {
  const party = useStore((state) => state.party);
  const invites = useStore((state) => state.partyInvites.length);
  const leader = party?.members.find(({ id }) => id === party.leader);
  const status = party
    ? `${party.members.length} of ${PARTY_SIZE}, ${party.leader === party.you ? 'you lead' : `led by ${leader?.name}`}`
    : invites
      ? count(invites, 'invitation')
      : 'Create or join one';
  return <Entry {...props} icon={<Headset />} title='Party' status={status} asks={invites > 0} />;
}

/** What there is to open: `children` are the camps. */
export function Entries({
  opens,
  children,
}: {
  opens: (page: MenuPage) => ComponentProps<'button'>;
  children?: ReactNode;
}) {
  const hasAccounts = useStore((state) => state.account !== null);
  const name = useStore((state) => cleanText(state.name, MAX_NAME_LENGTH));
  const look = useStore((state) => state.look);
  const found = useStore((state) => FINDS.filter((find) => state.catches[find]).length);
  const asks = useStore((state) => Boolean(state.friends?.asking.length));
  const friendStatus = useFriendStatus();
  const isPlaying = useStore((state) => state.phase !== 'menu');
  return (
    <div className='grid gap-2 low:@lg:grid-cols-2 low:@lg:*:last:odd:col-span-full small:grid-cols-2 small:*:last:odd:col-span-full small:max-[22rem]:gap-1.5 small:@lg:grid-cols-3'>
      {children}
      {hasAccounts && (
        <Entry {...opens('friends')} icon={<Users />} title='Friends' status={friendStatus} asks={asks} />
      )}
      {hasAccounts && isPlaying && <PartyEntry {...opens('party')} />}
      <Entry
        {...opens('character')}
        icon={<Picture look={look} />}
        title='Character'
        status={[name, SPECIES_NAMES[look.species]].filter(Boolean).join(', ')}
      />
      <Entry {...opens('catches')} icon={<Fish />} title='Catches' status={`${found} of ${FINDS.length} found`} />
      <Entry {...opens('settings')} icon={<Settings />} title='Settings' status='Graphics and controls' />
    </div>
  );
}

/** Below the rest, for what isn't about the game. */
export const Footer = ({ children }: { children: ReactNode }) => (
  <div className='mt-auto grid gap-1 border-t pt-4 small:pt-2 sm:small:flex'>{children}</div>
);

export function FooterEntry({ icon, title, ...props }: { icon: ReactNode; title: string } & ComponentProps<'button'>) {
  return (
    <Button type='button' variant='ghost' className={cn(ROW, 'h-11 font-bold sm:small:w-auto')} {...props}>
      <span className={cn(ICON, 'mx-1 size-8 small:mx-0 small:[&_svg]:size-5')}>{icon}</span>
      <span className='min-w-0 flex-1 truncate text-left'>{title}</span>
    </Button>
  );
}

/** Who they are signed in as. */
export function AccountEntry(props: ComponentProps<'button'>) {
  const isGuest = useStore((state) => state.account === 'guest');
  const name = useStore((state) => state.person?.name);
  return (
    <FooterEntry
      icon={<PersonPicture className='[img&]:size-full [svg&]:size-4' />}
      title={isGuest ? 'Sign in with Discord' : (name ?? 'Account')}
      {...props}
    />
  );
}
