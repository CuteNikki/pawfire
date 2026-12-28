import { cn } from 'cn';
import { Headset, Lock, SendHorizontal, UsersRound, X } from 'lucide-react';
import { useEffect, useId, useRef, useState } from 'react';
import { flushSync } from 'react-dom';

import {
  cleanText,
  clockTime,
  MAX_CHAT_LENGTH,
  placeOf,
  RULE_NAMES,
  type RuleChange,
  type RuleName,
  type TimeChange,
  type Weather,
} from '@campfire/shared';
import {
  commandsFor,
  isQuestion,
  NOBODY,
  readCommand,
  RULES,
  ruleText,
  suggest,
  suggestReaders,
  TIMES,
  usageOf,
  type Asked,
  type ChangeOf,
  type Circle,
  type Command,
  type Suggestion,
} from '@/commands';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import {
  acceptFriend,
  askFriend,
  blockPlayer,
  dropFriend,
  hasAccount,
  relationTo,
  unblock,
  whispered,
} from '@/friends';
import { isForInterface } from '@/game/controls';
import { isBarred } from '@/moderation';
import { setMuted } from '@/mutes';
import {
  callParty,
  createParty,
  declineParty,
  endParty,
  hasParties,
  inviteToParty,
  isLeader,
  joinPartyOf,
  leaveParty,
  partyOthers,
  promote,
  removeFromParty,
  setPublic,
} from '@/party';
import { SEASON_WORDS } from '@/season-words';
import type { Session } from '@/session';
import { addAbout, addLine, campRank, isInMenu, myRole, useStore, whoIs, type Whispered } from '@/store';

import { statusOf } from './friends';
import { keepsFocus } from './keep-focus';
import { whereIs } from './party';
import { MOST_SUGGESTIONS, optionId, Suggestions } from './suggestions';
import { useKey } from './use-key';

function showHelp() {
  for (const command of commandsFor({ staff: myRole(), inMenu: isInMenu(), owns: campRank() === 'owner' })) {
    const isShorter = command.short && command.short.length < command.name.length;
    addLine(usageOf(command), isShorter ? `${command.about}. Short: /${command.short}` : command.about);
  }
}

const NOW: Record<Weather, string> = {
  clear: "It's clear",
  cloudy: "It's cloudy",
  rain: "It's raining",
  storm: "There's a thunderstorm",
  fog: "It's foggy",
  snow: "It's snowing",
  blizzard: "There's a blizzard",
};
const STAYS = ', and stays that way';

function showFriends() {
  if (!hasAccount()) return;
  const { friends = [], asking = [] } = useStore.getState().friends ?? {};
  if (!friends.length && !asking.length) addLine(null, 'No friends here yet. /friend add @name asks someone');
  for (const { id, name } of asking) addAbout(whoIs(id, name), `{name} wants to be friends: /friend accept ${name}`);
  for (const friend of friends) addAbout(whoIs(friend.id, friend.name), `{name}: ${statusOf(friend)}`);
}

const NO_PARTY = "You aren't in a party. /party create starts one";

function showParty() {
  if (!hasParties()) return;
  const { party, partyInvites } = useStore.getState();
  for (const { id, name } of partyInvites)
    addAbout(whoIs(id, name), `{name} invites you to their party: /party join ${name}`);
  if (!party && !partyInvites.length) addLine(null, NO_PARTY);
  for (const member of party?.members ?? []) {
    const leads = member.id === party?.leader ? ', leads the party' : '';
    const where = member.id === party?.you ? 'You' : whereIs(member);
    addAbout(whoIs(member.id, member.name), `{name}: ${where}${leads}`);
  }
}

/** Changes something about someone, and says how it went. */
async function tell({ id, name }: Whispered, action: Promise<boolean>, done: string) {
  const who = whoIs(id, name);
  if (await action) addAbout(who, done);
  else addLine(null, "That didn't work. Try again in a moment.", 'error');
}

/** The commands that are about someone at the camp. */
const WITH_NAME: readonly Command['name'][] = [
  'whisper',
  'mute',
  'unmute',
  'block',
  'report',
  'camp-moderator',
  'goto',
  'bring',
  'moderate',
];

/** For a label elsewhere to open it. */
export const CHAT_INPUT = 'chat-input';

/** Where messages, whispers and commands are typed. */
export function ChatField({ session }: { session: Session }) {
  const whisperTo = useStore((state) => state.whisperTo);
  const players = useStore((state) => state.players);
  const you = useStore((state) => state.you);
  const lastWhisper = useStore((state) => state.lastWhisper);
  const friends = useStore((state) => state.friends);
  const party = useStore((state) => state.party);
  const invites = useStore((state) => state.partyInvites);
  const toParty = useStore((state) => state.toParty);
  const chatOpened = useStore((state) => state.chatOpened);
  const inMenu = useStore(isInMenu);
  const isTouch = useStore((state) => state.device === 'touch');
  const circle: Circle = {
    ...NOBODY,
    ...friends,
    elsewhere:
      friends?.friends.flatMap(({ id, name, player, isOnline }) =>
        !player && isOnline ? [{ id, name, friend: id }] : [],
      ) ?? [],
    invites,
    party: partyOthers({ party }),
    role: party && (isLeader({ party }) ? 'leader' : 'member'),
    isPublic: party?.isPublic ?? false,
    owns: useStore((state) => campRank(state) === 'owner'),
    staff: useStore(myRole),
    inMenu,
  };
  const [text, setText] = useState('');
  const [cursor, setCursor] = useState(0);
  const [focused, setFocused] = useState(false);
  const [selected, setSelected] = useState(0);
  /** The text for which the suggestions were closed. */
  const [closedFor, setClosedFor] = useState<string | null>(null);
  const input = useRef<HTMLInputElement>(null);
  const listId = useId();

  // Whoever whispered last comes first, so an answer is quick
  const isLast = ({ id, friend }: Whispered) => id === lastWhisper || friend === lastWhisper;
  const others = Object.entries(players)
    .flatMap(([id, { name }]) => (id === you ? [] : [whispered(id, name, friends)]))
    .sort((a, b) => Number(isLast(b)) - Number(isLast(a)));
  /** There's nobody around in the menu to talk to, so it has to be clear first who it's for. */
  const needsReader = inMenu && !whisperTo && !toParty;
  const typed = text.slice(0, cursor);
  const found = needsReader && !typed.startsWith('/') ? suggestReaders(typed, circle) : suggest(typed, others, circle);
  const suggestions = focused && closedFor !== text ? found.slice(0, MOST_SUGGESTIONS) : [];
  const suggestion = suggestions[Math.min(selected, suggestions.length - 1)];

  useEffect(() => {
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        // It's typed into the field, too
        if (event.key === '/' && !isForInterface(event)) input.current?.focus();
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  }, []);

  useKey('chat', () => input.current?.focus());

  /** What it was when this came to be, as that's from before. */
  const openedBefore = useRef(chatOpened);
  useEffect(() => {
    if (chatOpened !== openedBefore.current) input.current?.focus();
  }, [chatOpened]);

  /** Whoever wrote last is who an answer is for. */
  const pickReader = () => {
    if (!needsReader) return;
    const wrote = useStore.getState().chat.findLast(({ tone }) => tone === 'party' || tone === 'whisper');
    const friend = circle.elsewhere.find(isLast) ?? null;
    const isForParty = circle.party.length > 0 && !(wrote?.tone === 'whisper' && friend);
    useStore.setState({ toParty: isForParty, whisperTo: isForParty ? null : friend });
  };

  const isBanned = useStore((state) => state.bars.chat !== undefined);
  /** Who sees that the player is writing. Not for commands, nor for friends elsewhere and the party, whom it isn't above their heads for. */
  const isWriting = focused && text.trim() !== '' && !text.startsWith('/') && !inMenu && !toParty && !isBanned;
  const whisperToId = whisperTo?.id;
  const isHere = whisperToId === undefined || players[whisperToId] !== undefined;
  useEffect(() => {
    const reader = whisperToId === undefined ? 'everyone' : { id: whisperToId };
    session.typing.write(isWriting && isHere ? reader : null);
  }, [session, text, isWriting, isHere, whisperToId]);

  /** Back to the game, which has the same keys. The menu doesn't need them, but phones do need the room. */
  const close = () => {
    if (!inMenu || isTouch) input.current?.blur();
  };

  const write = (next: string, at = next.length) => {
    // At once, as the next letter may already be on its way and has to end up in the right place
    flushSync(() => {
      setText(next);
      setCursor(at);
      setSelected(0);
      setClosedFor(null);
    });
    input.current?.setSelectionRange(at, at);
  };

  /** Whether the player can change the camp, or its sky, which camp moderators can as well. Tells them if they can't. */
  const mayChange = (what: 'camp' | 'sky') => {
    const { camp } = useStore.getState();
    if (camp?.mayChange || (what === 'sky' && campRank() !== null)) return true;
    const who = what === 'sky' ? "Only the camp's owner and its camp moderators" : "Only the camp's owner";
    addLine(null, camp?.about.code ? `${who} can change that` : 'Only owners can, at camps of their own', 'error');
    return false;
  };

  /** Tells the player what time it is, or changes it for everyone. */
  const setTime = (change: TimeChange | null) => {
    write('');
    if (change) {
      if (mayChange('sky')) session.changeTime(change);
      close();
      return;
    }
    const { time } = session;
    if (time)
      addLine(
        null,
        `It's ${clockTime(time.hour)}${time.zone ? `, as in ${placeOf(time.zone)}` : time.moves ? '' : STAYS}`,
      );
  };

  /** The same for the weather. */
  const setWeather = (change: ChangeOf<'weather'> | null) => {
    write('');
    if (change) {
      if (mayChange('sky')) session.changeWeather(change);
      close();
      return;
    }
    const { weather } = session;
    if (weather) addLine(null, `${NOW[weather.kind]}${weather.changes ? '' : STAYS}`);
  };

  /** And for the season. */
  const setSeason = (change: ChangeOf<'season'> | null) => {
    write('');
    if (change) {
      if (mayChange('sky')) session.changeSeason(change);
      close();
      return;
    }
    const { season, moves } = session.season;
    addLine(null, `${SEASON_WORDS[season].now}${moves ? '' : STAYS}`);
  };

  /** Tells the player what the rules are, or changes one for everyone. */
  const setRule = (rule: RuleName | null, change: RuleChange | null) => {
    write('');
    if (change) {
      if (mayChange('sky')) session.changeRule(change);
      close();
      return;
    }
    const { rules } = session;
    if (!rules) return;
    for (const name of rule ? [rule] : RULE_NAMES) addLine(`${name} ${ruleText(rules[name])}`, RULES[name].about);
  };

  /** Tells the player which island this is, or takes everyone to another one. */
  const setSeed = (seed: number | null) => {
    write('');
    const about = useStore.getState().camp?.about;
    if (!about) return;
    if (seed === null) {
      addLine(null, `The seed of this island is ${about.seed}, and its size is ${about.island}`);
      return;
    }
    // Everyone's stays where it is, also on a server without accounts, where anyone can change the rest
    if (!about.code) addLine(null, 'Only owners can, at camps of their own', 'error');
    else if (mayChange('camp')) session.changeDetails({ ...about, seed });
    close();
  };

  /** Friends, and those who shouldn't be. */
  const setFriend = (asked: Extract<Asked, { name: 'friend' | 'block' | 'unblock' }>) => {
    write('');
    if (!('to' in asked)) {
      showFriends();
      return;
    }
    close();
    const { to } = asked;
    if (asked.name === 'block') void blockPlayer(to.id, to.name);
    else if (asked.name !== 'friend') void tell(to, unblock(to), 'You unblocked {name}');
    else if (asked.action === 'add') void askFriend(to.id, to.name);
    else if (asked.action === 'accept') void tell(to, acceptFriend(to), 'You and {name} are friends now');
    else if (asked.action === 'decline') void tell(to, dropFriend(to), 'You said no to {name}');
    else void tell(to, dropFriend(to), 'You removed {name}');
  };

  const setParty = (asked: Extract<Asked, { name: 'party' }>) => {
    write('');
    if (!('to' in asked)) {
      if (asked.action === 'list') {
        showParty();
        return;
      }
      close();
      if (!hasParties()) return;
      const actions = {
        create: createParty,
        leave: leaveParty,
        public: () => setPublic(true),
        private: () => setPublic(false),
        warp: callParty,
        disband: endParty,
      };
      if (asked.action !== 'create' && !party) addLine(null, NO_PARTY, 'error');
      else if (asked.action === 'create' || asked.action === 'leave' || isLeader()) void actions[asked.action]();
      else addLine(null, 'Only the leader of the party can do that', 'error');
      return;
    }
    close();
    if (!hasParties()) return;
    const actions = {
      invite: inviteToParty,
      join: joinPartyOf,
      decline: declineParty,
      promote,
      kick: removeFromParty,
    };
    void actions[asked.action](asked.to);
  };

  /** Writes to the party, or has everything go there from now on if there's nothing to write yet. */
  const writeToParty = (typed: string) => {
    if (!party) {
      addLine(null, NO_PARTY, 'error');
      return;
    }
    const message = cleanText(typed, MAX_CHAT_LENGTH);
    write('');
    if (!message) {
      useStore.setState({ toParty: true, whisperTo: null });
      return;
    }
    if (!isBarred('chat')) session.sayToParty(message);
    close();
  };

  /** What only those who look after the game do, and reporting someone to them. */
  const moderate = (
    asked: Extract<Asked, { name: 'fly' | 'vanish' | 'goto' | 'bring' | 'moderate' | 'report' | 'announce' }>,
  ) => {
    write('');
    close();
    const { ghost } = useStore.getState();
    if (asked.name === 'fly') session.setFlying(!ghost.flying);
    else if (asked.name === 'vanish') session.setHidden(!ghost.hidden);
    else if (asked.name === 'announce') session.announce(asked.text);
    else if ('to' in asked) {
      const { id, name } = asked.to;
      if (asked.name === 'goto') session.goTo(id);
      else if (asked.name === 'bring') session.bring(id);
      else if (asked.name === 'report') useStore.setState({ asking: { about: 'report', id, name } });
      else useStore.setState({ asking: { about: 'measure', target: { player: id }, name, measure: 'warn' } });
    }
  };

  /** Sends what was typed, or keeps it there if something is wrong with it. */
  const submit = () => {
    const asked = readCommand(text, others, circle);
    if (asked && 'error' in asked) {
      addLine(null, asked.error, 'error');
      return;
    }
    if (asked?.name === 'help') {
      showHelp();
      write('');
      return;
    }
    if (asked?.name === 'time') {
      setTime(asked.change);
      return;
    }
    if (asked?.name === 'weather') {
      setWeather(asked.change);
      return;
    }
    if (asked?.name === 'season') {
      setSeason(asked.change);
      return;
    }
    if (asked?.name === 'rule') {
      setRule(asked.rule, asked.change);
      return;
    }
    if (asked?.name === 'seed') {
      setSeed(asked.seed);
      return;
    }
    if (asked?.name === 'respawn') {
      write('');
      close();
      session.respawn();
      return;
    }
    if (asked?.name === 'mute' || asked?.name === 'unmute') {
      write('');
      close();
      void setMuted(asked.to.id, asked.to.name, asked.name === 'mute');
      return;
    }
    if (asked?.name === 'camp-moderator') {
      write('');
      close();
      const { id, name } = asked.to;
      const isHelping = campRank(useStore.getState(), id) === 'camp-moderator';
      useStore.setState({ asking: { about: isHelping ? 'drop-camp-moderator' : 'camp-moderator', id, name } });
      return;
    }
    if (asked?.name === 'party') {
      setParty(asked);
      return;
    }
    if (
      asked?.name === 'fly' ||
      asked?.name === 'vanish' ||
      asked?.name === 'goto' ||
      asked?.name === 'bring' ||
      asked?.name === 'moderate' ||
      asked?.name === 'report' ||
      asked?.name === 'announce'
    ) {
      moderate(asked);
      return;
    }
    if (asked?.name === 'partychat' || (toParty && !asked)) {
      writeToParty(asked?.text ?? text);
      return;
    }
    if (asked && asked.name !== 'whisper') {
      setFriend(asked);
      return;
    }
    const to = asked?.to ?? whisperTo;
    if (to && relationTo(to.id) === 'blocked') {
      addAbout(whoIs(to.id, to.name), 'You blocked {name}. Unblock them first', 'error');
      return;
    }
    if (asked) useStore.setState({ whisperTo: to, toParty: false });
    if (to && !players[to.id] && !to.friend) {
      addAbout(whoIs(to.id, to.name), "{name} isn't here anymore", 'error');
      return;
    }
    if (!to && inMenu) {
      addLine(null, 'Pick who that is for first', 'error');
      return;
    }
    const message = cleanText(asked?.text ?? text, MAX_CHAT_LENGTH);
    write('');
    // Only a name so far, so the message comes next
    if (asked && !message) return;
    if (message && !isBarred('chat')) {
      if (to?.friend && !players[to.id]) session.sayToFriend(message, to.friend);
      else if (to || !useStore.getState().ghost.hidden) session.say(message, to?.id);
      else addLine(null, "Nobody sees you right now, so you can't write to everyone", 'error');
    }
    close();
  };

  const complete = (picked: Suggestion) => {
    const rest = text.slice(cursor);
    if (picked.kind === 'whisper') {
      useStore.setState({ whisperTo: picked.someone, toParty: false });
      write(rest.trimStart(), 0);
    } else if (picked.kind === 'to-party') {
      useStore.setState({ whisperTo: null, toParty: true });
      write('');
    } else if (picked.kind === 'mention') {
      const before = `${text.slice(0, picked.from)}@${picked.someone.name} `;
      write(before + rest.trimStart(), before.length);
    } else if (picked.kind === 'friend') {
      if (picked.word === 'list') setFriend({ name: 'friend', action: 'list' });
      else write(`/friend ${picked.word} @`);
    } else if (picked.kind === 'party') {
      const asked = readCommand(`/party ${picked.word}`, [], circle);
      if (asked && 'action' in asked && asked.name === 'party') setParty(asked);
      else write(`/party ${picked.word} @`);
    } else if (picked.kind === 'person') {
      // Only written, as it's worth another look
      write(`${picked.command}@${picked.someone.name}`);
    } else if (picked.kind === 'time') {
      setTime(TIMES[picked.word].change);
    } else if (picked.kind === 'zone') {
      setTime({ zone: picked.zone });
    } else if (picked.kind === 'weather') {
      setWeather(picked.word);
    } else if (picked.kind === 'season') {
      setSeason(picked.word);
    } else if (picked.kind === 'rule') {
      write(`/gamerules ${picked.rule} `);
    } else if (picked.kind === 'value') {
      const asked = readCommand(`/gamerules ${picked.rule} ${picked.value}`, []);
      if (asked && 'rule' in asked) setRule(asked.rule, asked.change);
    } else if (picked.command.name === 'help') {
      showHelp();
      write('');
    } else {
      write(WITH_NAME.includes(picked.command.name) ? `/${picked.command.name} @` : `/${picked.command.name} `);
    }
  };

  return (
    <>
      {suggestions.length > 0 && (
        <Suggestions id={listId} suggestions={suggestions} selected={selected} onPick={complete} />
      )}
      <form
        // It opens with the chat. Until then it's where it will be on phones, for them not to look for it further down.
        className='relative flex shrink-0 items-center gap-1.5 border-t bg-muted p-1.5 not-focus-within:sr-only touch:border-t-0 touch:border-b touch:not-focus-within:top-0'
        onSubmit={(event) => {
          event.preventDefault();
          submit();
        }}
      >
        {!needsReader && (
          <span
            className={cn(
              'flex h-7 max-w-2/5 shrink-0 items-center gap-1.5 rounded-full bg-accent px-2.5 text-xs font-bold text-accent-foreground has-[button]:pr-0.5',
              // As the messages will be
              toParty && 'bg-party text-party-foreground',
              whisperTo && 'bg-whisper text-whisper-foreground',
            )}
          >
            {whisperTo ? (
              <Lock className='size-3.5 shrink-0' />
            ) : toParty ? (
              <Headset className='size-3.5 shrink-0' />
            ) : (
              <UsersRound className='size-3.5 shrink-0' />
            )}
            <span className='truncate'>{whisperTo ? whisperTo.name : toParty ? 'Party' : 'Everyone'}</span>
            {(whisperTo || toParty) && (
              <Button
                type='button'
                variant='ghost'
                size='icon-xs'
                className='rounded-full hover:bg-card/50 hover:text-inherit'
                aria-label={inMenu ? 'Write to someone else' : 'Talk to everyone again'}
                {...keepsFocus}
                onClick={() => useStore.setState({ whisperTo: null, toParty: false })}
              >
                <X />
              </Button>
            )}
          </span>
        )}
        <Input
          ref={input}
          id={CHAT_INPUT}
          value={text}
          maxLength={MAX_CHAT_LENGTH}
          // The pill says to whom, and there's hardly more room on small phones
          placeholder={
            needsReader ? 'Who is it for?' : whisperTo || toParty ? 'Say something' : 'Say something, or / for more'
          }
          aria-label='Chat message'
          // oxlint-disable-next-line jsx-a11y/prefer-tag-over-role -- it is an input, and says what its list is for
          role='combobox'
          aria-autocomplete='list'
          aria-expanded={suggestions.length > 0}
          aria-controls={listId}
          aria-activedescendant={suggestion && optionId(listId, suggestions.indexOf(suggestion))}
          autoComplete='off'
          // It's part of the panel, which is only there while it has the focus
          className='h-8 border-0 px-1 shadow-none focus-visible:ring-0 dark:bg-transparent'
          onFocus={() => {
            setFocused(true);
            pickReader();
          }}
          onBlur={() => setFocused(false)}
          onChange={({ target }) => {
            setText(target.value);
            setCursor(target.selectionStart ?? target.value.length);
            setSelected(0);
            setClosedFor(null);
          }}
          onSelect={({ currentTarget }) => setCursor(currentTarget.selectionStart ?? 0)}
          onKeyDown={(event) => {
            const { key } = event;
            if (key === 'Backspace' && !text) useStore.setState({ whisperTo: null, toParty: false });
            if (!suggestion || event.nativeEvent.isComposing) return;
            const step = { ArrowDown: 1, ArrowUp: -1 }[key];
            if (step) setSelected((suggestions.indexOf(suggestion) + step + suggestions.length) % suggestions.length);
            else if (key === 'Escape') setClosedFor(text);
            // A name that's already there is ready to be sent
            else if (
              key === 'Enter' &&
              (suggestion.kind === 'mention' || suggestion.kind === 'person') &&
              suggestion.whole
            )
              return;
            // Nothing was picked yet, so it only asks
            else if (key === 'Enter' && selected === 0 && isQuestion(text)) return;
            // Nor is there more to say
            else if (
              key === 'Enter' &&
              suggestion.kind === 'command' &&
              !suggestion.command.needs &&
              text.trim().toLowerCase() === usageOf(suggestion.command)
            )
              return;
            else if ((key === 'Enter' || key === 'Tab') && !event.shiftKey) complete(suggestion);
            else return;
            event.preventDefault();
          }}
        />
        <Button type='submit' size='icon-sm' className='rounded-full' aria-label='Send' {...keepsFocus}>
          <SendHorizontal />
        </Button>
      </form>
    </>
  );
}
