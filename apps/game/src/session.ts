import {
  landOf,
  type CampDetails,
  type DanceMove,
  type Find,
  type Food,
  type GameName,
  type Look,
  type Pace,
  type PickedEmote,
  type Player,
  type Promotion,
  type RuleChange,
  type Season,
  type ServerEvent,
  type SkyChange,
  type TimeChange,
  type Touch,
  type WeatherChange,
} from '@campfire/shared';

import { NO_SUCH_CAMP, setTarget, type Target } from './camps';
import { buzz } from './device';
import { closeOnes, hear, readFriends, relationTo } from './friends';
import { Game } from './game/game';
import { isHere } from './game/here';
import { whileLoading } from './loading';
import { Lobby, SETTLED } from './lobby';
import { LOOKING_INSIDE } from './looking-inside';
import { describeMeasure } from './moderation';
import { Connection, type Handlers, type Line } from './net/connection';
import { hearFromParty } from './party';
import { QualityKeeper, smoothFor } from './quality';
import { levelOf, LEVELS } from './settings';
import { playEvent } from './sound/messages';
import { sounds } from './sound/sounds';
import { readBrowser } from './storage';
import {
  addAbout,
  addDone,
  addLine,
  applyEvent,
  countCatch,
  isInMenu,
  setPortrait,
  setSettings,
  useStore,
  USUAL_SETTINGS,
  whoIs,
  type ChatLine,
  type Sender,
  type Whispered,
} from './store';
import { Typing } from './typing';
import { Voice } from './voice/voice';

const ERRORS = {
  full: 'The camp is full right now. Try again in a bit.',
  gone: NO_SUCH_CAMP,
  blocked: "Those who look after this camp don't let you in.",
  guest: 'This camp is only for players with an account. Sign in to join.',
  banned: "You can't play right now.",
  kicked:
    'The owner or a camp moderator sent you out of the camp. You can come back, if you leave the others in peace.',
  elsewhere: "You're playing in another tab or on another device. Press Play to go on here.",
  unreachable: "Can't reach the camp. Check your connection and try again.",
};

/** The party goes on wherever the player goes, and so does talking to friends. */
const goesAlong = ({ tone }: ChatLine) => tone === 'party' || tone === 'whisper';
/** Whom they still can whisper to from somewhere else. */
const anywhere = (to: Whispered | null) => (to?.friend ? { id: to.friend, name: to.name, friend: to.friend } : null);

/** Ties the world, the connection and the interface together. */
export class Session {
  private connection: Line | null = null;
  /** To the camp the player is on their way to, while they are still at another one. */
  private next: Line | null = null;
  /** Whom they follow there. */
  private following: Sender | null = null;
  /** While the player is in the menu. */
  private lobby: Lobby;
  private game: Game;
  readonly voice: Voice;
  /** Settles once there's something to see. */
  readonly ready: Promise<void>;
  private unsubscribe: () => void;
  /** What was done about the player last, right before the connection ends. */
  private measure: string | null = null;
  /** What the server said while an island is being made. */
  private waiting: (() => void)[] | null = null;
  private settling: ReturnType<typeof setTimeout> | undefined;
  private watching: ReturnType<typeof setInterval> | undefined;

  /** `open` is for playing without a server, against something that acts like one. */
  constructor(
    container: HTMLElement,
    private open: (handlers: Handlers) => Line = (handlers) => new Connection(handlers),
  ) {
    this.game = new Game(container, useStore.getState().look, (event) => this.connection?.send(event));
    this.game.setSettings(useStore.getState().settings);
    this.game.closeOnes = closeOnes();
    this.voice = new Voice(
      () => this.game.places(),
      (id, heard) => this.game.showVoice(id, heard),
    );
    this.unsubscribe = useStore.subscribe((state, before) => {
      const { look, settings, friends, party } = state;
      if (look !== before.look) {
        this.game.setLook(look);
        clearTimeout(this.settling);
        this.settling = setTimeout(() => this.showLook(), SETTLED);
      }
      if (settings !== before.settings) this.game.setSettings(settings);
      if (friends !== before.friends || party !== before.party) this.game.closeOnes = closeOnes(state);
    });
    this.game.onNeighbor = (neighbor) => {
      if (neighbor?.treat && !useStore.getState().neighbor?.treat) buzz();
      useStore.setState({ neighbor });
    };
    this.game.onCatch = countCatch;
    this.game.onOffer = (offer) => {
      if (offer?.kind === 'hooked') buzz();
      useStore.setState({ offer });
    };
    this.game.onBoard = (board) => {
      const before = useStore.getState().board;
      if (board?.turn === 'mine' && before?.turn === 'theirs') buzz();
      useStore.setState({ board });
    };
    this.game.onSnowball = (snowball) => useStore.setState({ snowball });
    this.lobby = new Lobby(({ name, look, camp: { code, name: camp } }) => {
      this.join(code === null ? null : { code, name: camp });
      this.following = whoIs(null, name, look);
    });
    this.ready = this.game.start();
    this.keepQuality();
    if (LOOKING_INSIDE) Object.assign(window, { game: this.game, voice: this.voice, sounds });
  }

  /** Changes the quality along with how well the game runs, unless the player picked one. */
  private keepQuality() {
    const best = levelOf(USUAL_SETTINGS) ?? 0;
    let keeper: QualityKeeper | null = null;
    this.watching = setInterval(() => {
      const { phase, settings } = useStore.getState();
      if (!settings.autoQuality) {
        keeper = null;
        return;
      }
      keeper ??= new QualityKeeper(levelOf(settings) ?? best, best);
      if (document.hidden || phase !== 'playing') return keeper.pause();
      const level = keeper.add(this.game.fps, smoothFor(settings.frames));
      if (level !== null) setSettings(LEVELS[level] ?? {});
    }, 1000);
  }

  /** Goes to a camp, or to everyone's with null. */
  join(target: Target | null = useStore.getState().target) {
    this.disconnect();
    this.following = null;
    setTarget(target);
    useStore.setState(({ chat }) => ({
      phase: 'joining',
      error: null,
      chat: chat.filter(goesAlong),
      // At a camp, everyone is there to talk to
      whisperTo: null,
      toParty: false,
    }));
    this.connection = this.connect(target);
  }

  /** Goes where the leader of the party went. */
  private follow({ name, look, camp: { code, name: camp } }: Extract<ServerEvent, { type: 'follow' }>) {
    this.move(code === null ? null : { code, name: camp });
    this.following = whoIs(null, name, look);
  }

  /** Goes from this camp to another one. The player stays here until they are let in there. */
  move(target: Target | null) {
    this.next?.close();
    this.following = null;
    useStore.setState({ moving: true, error: null });
    this.next = this.connect(target);
  }

  private connect(target: Target | null) {
    const connection = this.open({
      hello: (again) => {
        const { name, look, ghost, you } = useStore.getState();
        const at = again ? this.game.pose() : undefined;
        const was = again ? (you ?? undefined) : undefined;
        const hidden = ghost.hidden || undefined;
        return { type: 'join', name, look, camp: target?.code ?? null, browser: readBrowser(), at, hidden, was };
      },
      event: (event) =>
        this.inTurn(connection, event, (arrived) => {
          // Whoever is blocked talks to everyone else. That they stopped writing still counts, as they may have begun before.
          if ((event.type === 'chat' || (event.type === 'typing' && event.on)) && relationTo(event.id) === 'blocked')
            return;
          playEvent(event);
          // Before they are even there, if they don't get in
          if (event.type === 'measure') {
            const { lifted, measure } = event;
            const text = describeMeasure(event);
            if (!lifted && (measure === 'game' || measure === 'kick')) this.measure = text;
            else addLine(null, text, lifted ? 'news' : 'error');
            return;
          }
          if (event.type === 'friends') {
            hear(event.news);
            return;
          }
          if (connection === this.next) this.arrive();
          if (event.type === 'voice') {
            this.voice.enterCamp(event);
            return;
          }
          if (event.type === 'party-voice') {
            this.voice.enterParty(event);
            return;
          }
          if (event.type === 'whisper-closed') {
            this.stopWhispering(event.to);
            return;
          }
          if (event.type === 'follow') {
            this.follow(event);
            return;
          }
          this.game.handle(event, arrived);
          applyEvent(event);
          if (event.type === 'ghost')
            useStore.setState({ ghost: { hidden: event.hidden, flying: this.game.isFlying } });
          if (event.type === 'party') {
            if (!event.party) this.voice.leaveParty();
            // It says who of them is in it
            void readFriends();
            if (event.news) hearFromParty(event.news);
          }
          if (event.type === 'welcome') {
            event.players.forEach((player) => this.takePortrait(player));
            this.tellFollowed();
          }
          // The next time it's this one again, by the name it has now
          if (event.type === 'welcome' || event.type === 'about') {
            const { code, name } = event.about;
            setTarget(code === null ? null : { code, name });
            if (!event.about.voice) this.voice.leaveCamp();
          }
          if (event.type === 'joined') this.takePortrait(event.player);
          if (event.type === 'look') this.takePortrait(event);
        }),
      lost: () => connection === this.connection && useStore.setState({ phase: 'reconnecting' }),
      failed: (reason) => {
        // It's the player themselves who got in at the next camp
        if (reason === 'elsewhere' && connection === this.connection && this.next) return;
        const error = (reason === 'banned' || reason === 'kicked') && this.measure ? this.measure : ERRORS[reason];
        this.measure = null;
        if (connection === this.next) {
          this.next = null;
          useStore.setState({ moving: false, error });
          this.tellFollowed(error);
          return;
        }
        if (reason === 'gone' || reason === 'blocked') setTarget(null);
        this.leave(error);
      },
    });
    return connection;
  }

  /** Handles what the server says one after the other. Another island takes a moment to make, and the rest waits for it. */
  private inTurn(connection: Line, event: ServerEvent, handle: (arrived: number) => void) {
    const arrived = performance.now();
    const run = () => {
      // Not from a camp that the player has left in the meantime
      if (connection === this.connection || connection === this.next) handle(arrived);
    };
    if (this.waiting) this.waiting.push(run);
    else if ('about' in event && !isHere(landOf(event.about))) {
      const waiting = (this.waiting = [run]);
      void whileLoading(() => {
        this.waiting = null;
        for (const each of waiting) each();
      });
    } else run();
  }

  /** The other camp has let the player in, so they leave this one. */
  private arrive() {
    this.voice.leaveCamp();
    this.connection?.close();
    this.connection = this.next;
    this.next = null;
    this.game.stop();
    useStore.setState(({ chat, whisperTo }) => ({
      phase: 'playing',
      moving: false,
      chat: chat.filter(goesAlong),
      whisperTo: anywhere(whisperTo),
      lastWhisper: null,
      light: false,
    }));
    this.tellFollowed();
  }

  /** Tells the player whom they went along with, or why they couldn't. */
  private tellFollowed(error?: string) {
    if (!this.following) return;
    if (error) addAbout(this.following, `You couldn't go along with {name}. ${error}`, 'error');
    else addAbout(this.following, 'You went along with {name}');
    this.following = null;
  }

  private disconnect() {
    this.voice.leaveCamp();
    this.voice.leaveParty();
    this.connection?.close();
    this.next?.close();
    this.connection = this.next = null;
    useStore.setState({ moving: false });
  }

  leave(error: string | null = null) {
    this.disconnect();
    this.game.stop();
    useStore.setState(({ chat, whisperTo }) => ({
      phase: 'menu',
      error,
      chat: chat.filter(goesAlong),
      whisperTo: anywhere(whisperTo),
      players: {},
      camp: null,
      light: false,
      ghost: { hidden: false, flying: false },
      reports: 0,
    }));
  }

  /** To everyone at the camp. */
  private showLook() {
    const { look, you } = useStore.getState();
    if (!this.connection || !you) return;
    this.connection.send({ type: 'look', look });
    this.takePortrait({ id: you, look });
  }

  /** A picture of a cat with this look, as a data URL. */
  takePicture(look: Look) {
    return this.game.portraits.take(look);
  }

  /** A picture of something to catch, or only its shape. */
  takeFindPicture(find: Find, known: boolean) {
    return this.game.findPictures.take(find, known);
  }

  private takePortrait({ id, look }: Pick<Player, 'id' | 'look'>) {
    void this.game.portraits.take(look).then((picture) => setPortrait(id, picture));
  }

  jump() {
    this.game.jump();
  }

  /** Makes a snowball, or throws it. */
  snowball() {
    this.game.snowball();
  }

  /** Shows the player's floatie on their cat, for as long as they pick its color. */
  tryFloatie(on: boolean) {
    this.game.tryFloatie(on);
  }

  /** Takes out the player's lantern or torch, or puts it away. */
  setLight(on: boolean) {
    this.game.setLight(on);
    useStore.setState({ light: on });
  }

  /** The same, only for the player to see, for as long as they pick one. */
  tryLight(on: boolean) {
    this.game.tryLight(on);
  }

  /** The camp's clock, in ms. */
  get now() {
    return this.game.now;
  }

  /** What the camp is called, who can come, and how many. */
  changeDetails(details: CampDetails) {
    this.connection?.send({ type: 'details', details });
  }

  /** Changes the time, the weather, the season or how they go on, for everyone. */
  changeSky(change: SkyChange) {
    this.connection?.send(change);
    // Whoever changes the sky for everyone wants to see that, instead of one of their own
    if (change.type === 'time') setSettings({ time: 'camp' });
    if (change.type === 'weather')
      setSettings({ weather: 'camp', ...(change.change === 'aurora' && { time: 'camp', aurora: 'camp' }) });
    if (change.type === 'rule' && change.rule === 'auroras') setSettings({ aurora: 'camp' });
  }

  /** What time it is at the camp, and whether it goes on. */
  get time() {
    return this.game.time;
  }

  /** Changes that for everyone. */
  changeTime(change: TimeChange) {
    this.changeSky({ type: 'time', ...change });
  }

  /** What the weather is like at the camp, and whether it changes by itself. */
  get weather() {
    return this.game.weather;
  }

  /** Picks it for everyone, stops it or lets it go on. */
  changeWeather(change: WeatherChange) {
    this.changeSky({ type: 'weather', change });
  }

  /** Which season it is at the camp, and whether it changes by itself. */
  get season() {
    return this.game.season;
  }

  /** Picks it for everyone, stops it or lets it go on. */
  changeSeason(change: Season | Pace) {
    this.changeSky({ type: 'season', change });
  }

  /** What goes on by itself at the camp, and how fast. */
  get rules() {
    return this.game.rules;
  }

  changeRule(change: RuleChange) {
    this.changeSky({ type: 'rule', ...change });
  }

  /** Tells the camera how much of the screen the menu covers, from the left, the bottom and the top. */
  setMenuSize(left: number, bottom: number, top: number) {
    this.game.setMenuSize(left, bottom, top);
  }

  /** Has the player's cat look into the camera, for as long as they change how it looks. */
  setPosing(on: boolean) {
    this.game.setPosing(on);
  }

  /** Has nobody see the player, or everyone again. Only for those who look after the game, as is everything up to `announce`. */
  setHidden(hidden: boolean) {
    this.connection?.send({ type: 'ghost', hidden });
  }

  setFlying(on: boolean) {
    this.game.fly(on);
    // Taking off has to wait for the server, but not coming down, or going up again before that
    useStore.setState(({ ghost }) => ({ ghost: { ...ghost, flying: this.game.isFlying } }));
  }

  respawn() {
    this.game.respawn();
  }

  /** Goes to someone, wherever they are. */
  goTo(to: string) {
    this.connection?.send({ type: 'go-to', to });
  }

  /** Goes to whom a report is about, without anyone seeing that. */
  lookInto(report: string) {
    this.connection?.send({ type: 'look-into', report });
  }

  /** Has someone at the same camp come. */
  bring(who: string) {
    this.connection?.send({ type: 'bring', who });
  }

  /** Tells something to everyone who plays. */
  announce(text: string) {
    this.connection?.send({ type: 'announce', text });
  }

  /** For everyone to see that the player writes something. */
  readonly typing = new Typing((on, to) => {
    this.connection?.send({ type: 'typing', on, to });
    this.game.isTyping = on;
  });

  /** To everyone, or only to the player with the id `to`. */
  say(text: string, to?: string) {
    this.connection?.send({ type: 'chat', text, to });
  }

  /** What goes to friends and the party goes through this, as the menu has a connection of its own. */
  private get line() {
    return isInMenu() ? this.lobby : this.connection;
  }

  /** To a friend, wherever they are. */
  sayToFriend(text: string, friend: string) {
    this.line?.send({ type: 'friend-chat', to: friend, text });
  }

  /** Someone didn't get a whisper, as they don't want it. */
  private stopWhispering(to: string) {
    if (useStore.getState().whisperTo?.id === to) useStore.setState({ whisperTo: null });
    addDone(to, "doesn't take whispers right now, so they didn't get that", 'error');
  }

  /** To the player's party, wherever they are. */
  sayToParty(text: string) {
    this.line?.send({ type: 'party-chat', text });
  }

  /** Where the player and everyone else are, and which way the player looks. */
  get whereabouts() {
    const { ears, others } = this.game.places();
    return { me: { ...ears, yaw: this.game.direction }, others };
  }

  get currentEmote() {
    return this.game.currentEmote;
  }

  stopEmote() {
    this.game.stopEmote();
  }

  emote(emote: PickedEmote, move?: DanceMove) {
    this.game.emote(emote, move);
  }

  /** Keeps the neighbor from changing, for as long as there's a choice to make about them. */
  keepNeighbor(keep: boolean) {
    this.game.keepNeighbor = keep;
  }

  /** Puts something on a stick and holds it over the fire. */
  cook(food: Food) {
    this.game.cook(food);
  }

  /** Offers what's on the stick to the neighbor. */
  offerFood() {
    this.game.offerFood();
  }

  /** Takes what the neighbor offers. */
  acceptFood() {
    this.game.acceptFood();
  }

  /** Dances the same as the neighbor. */
  danceAlong() {
    this.game.danceAlong();
  }

  /** Does what there is to do right here. */
  takeOffer() {
    this.game.takeOffer();
  }

  /** What a pawn becomes, or null to leave it where it was. */
  promote(into: Promotion | null) {
    this.game.promote(into);
  }

  /** Plays that at the table close by, or next at the one where they sit. */
  playGame(game: GameName) {
    this.game.playGame(game);
  }

  /** Looks at the board or around, or plays once more when it's over. */
  nextAtTable() {
    this.game.nextAtTable();
  }

  /** Loses the game, but stays at the table. */
  giveUp() {
    this.connection?.send({ type: 'give-up' });
  }

  /** Leaves the table. */
  getUp() {
    this.connection?.send({ type: 'get-up' });
  }

  /** Pats or hugs whoever is next to the player. */
  touch(touch: Touch) {
    this.game.touch(touch);
  }

  /** How well it runs: the frames, what's in them, and how long the graphics card takes for them. */
  get performance() {
    const { frames, card, drawn } = this.game;
    return { frames, card, drawn };
  }

  /** How long it takes to the server and back, in ms, once that's known. */
  get delay() {
    return this.connection?.delay ?? null;
  }
  measureDelay() {
    this.connection?.ping();
  }

  dispose() {
    this.unsubscribe();
    this.lobby.dispose();
    clearTimeout(this.settling);
    clearInterval(this.watching);
    this.disconnect();
    this.voice.dispose();
    this.game.dispose();
    useStore.setState({ phase: 'menu', players: {} });
  }
}
