import type {
  CampDetails,
  Find,
  Look,
  Pace,
  PickedEmote,
  Player,
  RuleChange,
  Season,
  SkyChange,
  TimeChange,
  Touch,
  WeatherChange,
} from '@campfire/shared';

import { NO_SUCH_CAMP, setTarget, type Target } from './camps';
import { buzz } from './device';
import { Game } from './game/game';
import { Connection } from './net/connection';
import { applyEvent, countCatch, setPortrait, setSettings, useStore } from './store';

const ERRORS = {
  full: 'The camp is full right now. Try again in a bit.',
  gone: NO_SUCH_CAMP,
  unreachable: "Can't reach the camp. Check your connection and try again.",
};

/** How long a new look has to stay before the others see it, in ms, as finding one takes a few clicks. */
const SETTLED = 500;

/** Ties the world, the connection and the interface together. */
export class Session {
  private connection: Connection | null = null;
  private game: Game;
  private unsubscribe: () => void;
  private settling: ReturnType<typeof setTimeout> | undefined;

  constructor(container: HTMLElement) {
    this.game = new Game(container, useStore.getState().look, (event) => this.connection?.send(event));
    this.game.setSettings(useStore.getState().settings);
    this.unsubscribe = useStore.subscribe(({ look, settings }, before) => {
      if (look !== before.look) {
        this.game.setLook(look);
        clearTimeout(this.settling);
        this.settling = setTimeout(() => this.showLook(), SETTLED);
      }
      if (settings !== before.settings) this.game.setSettings(settings);
    });
    this.game.onNeighbor = (neighbor) => useStore.setState({ neighbor });
    this.game.onCatch = countCatch;
    this.game.onOffer = (offer) => {
      if (offer?.kind === 'hooked') buzz();
      useStore.setState({ offer });
    };
    if (import.meta.env.DEV) Object.assign(window, { game: this.game });
  }

  /** Goes to a camp, or to everyone's with null. */
  join(target: Target | null = useStore.getState().target) {
    this.connection?.close();
    setTarget(target);
    useStore.setState({ phase: 'joining', error: null, chat: [], whisperTo: null });
    this.connection = new Connection({
      hello: () => {
        const { name, look, phase } = useStore.getState();
        return {
          type: 'join',
          name,
          look,
          camp: target?.code ?? null,
          at: phase === 'reconnecting' ? this.game.pose() : undefined,
        };
      },
      event: (event) => {
        this.game.handle(event);
        applyEvent(event);
        if (event.type === 'welcome') event.players.forEach((player) => this.takePortrait(player));
        // The next time it's this one again, by the name it has now
        if ((event.type === 'welcome' || event.type === 'about') && event.about.code)
          setTarget({ code: event.about.code, name: event.about.name });
        if (event.type === 'joined') this.takePortrait(event.player);
        if (event.type === 'look') this.takePortrait(event);
      },
      lost: () => useStore.setState({ phase: 'reconnecting' }),
      failed: (reason) => {
        if (reason === 'gone') setTarget(null);
        this.leave(ERRORS[reason]);
      },
    });
  }

  leave(error: string | null = null) {
    this.connection?.close();
    this.connection = null;
    this.game.stop();
    useStore.setState({ phase: 'menu', error, players: {}, camp: null, light: false });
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

  /** Tells the camera how much of the screen the menu covers, from the left and the bottom. */
  setMenuSize(left: number, bottom: number) {
    this.game.setMenuSize(left, bottom);
  }

  /** Has the player's cat look into the camera, for as long as they change how it looks. */
  setPosing(on: boolean) {
    this.game.setPosing(on);
  }

  /** To everyone, or only to the player with the id `to`. */
  say(text: string, to?: string) {
    this.connection?.send({ type: 'chat', text, to });
  }

  get currentEmote() {
    return this.game.currentEmote;
  }

  stopEmote() {
    this.game.stopEmote();
  }

  emote(emote: PickedEmote) {
    this.game.emote(emote);
  }

  /** Keeps the neighbor from changing, for as long as there's a choice to make about them. */
  keepNeighbor(keep: boolean) {
    this.game.keepNeighbor = keep;
  }

  /** Dances the same as the neighbor. */
  danceAlong() {
    this.game.danceAlong();
  }

  /** Does what there is to do right here. */
  takeOffer() {
    this.game.takeOffer();
  }

  /** Pats or hugs whoever is next to the player. */
  touch(touch: Touch) {
    this.game.touch(touch);
  }

  /** Frames drawn in the last second. */
  get fps() {
    return this.game.fps;
  }

  dispose() {
    this.unsubscribe();
    clearTimeout(this.settling);
    this.connection?.close();
    this.game.dispose();
    useStore.setState({ phase: 'menu', players: {} });
  }
}
