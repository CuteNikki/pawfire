import { relationTo } from '../friends';
import { useStore } from '../store';
import { Channel, type ChannelKind, type Company, type Pass } from './channel';
import { whoIsNear, type Ears } from './hearing';
import { Microphone } from './microphone';
import type { Heard } from './sound';

/** Where everyone is. */
export interface Places {
  ears: Ears;
  others: Map<string, { x: number; y: number; z: number }>;
}

/** How often it looks who is where, in ms. */
const STEP = 100;

/**
 * Voices of those who are close, which get quieter the further away they are, and of the player's party, wherever they
 * are. Others aren't even sent.
 */
export class Voice {
  private context: AudioContext | null = null;
  private microphone: Microphone;
  private channels: Record<ChannelKind, Channel>;
  /** The party the player can talk to. */
  private party: string | null = null;
  private near: ReadonlySet<string> = new Set();
  /** Whose microphone was on, by their ids at the camp. */
  private shown = new Set<string>();
  /** The same by their ids in the party. */
  private inParty = new Map<string, Heard>();
  private steps: ReturnType<typeof setInterval>;
  private unsubscribe: () => void;

  constructor(
    private places: () => Places,
    /** Shows whose microphone is on, by their ids, and what comes out of it. */
    private show: (id: string, heard: Heard | null) => void,
  ) {
    const context = () => (this.context ??= new AudioContext());
    this.microphone = new Microphone(context);
    this.channels = {
      near: new Channel('near', this.microphone, context),
      party: new Channel('party', this.microphone, context),
    };
    this.steps = setInterval(() => this.step(), STEP);
    this.unsubscribe = useStore.subscribe(({ settings }, before) => {
      if (settings === before.settings) return;
      for (const channel of Object.values(this.channels)) channel.update();
      this.rest();
    });
  }

  /** The player came to a camp, or came back to it. */
  enterCamp(pass: Pass) {
    this.channels.near.enter(pass);
  }

  leaveCamp() {
    this.channels.near.leave();
    this.near = new Set();
    this.rest();
  }

  /** They are in a party. It goes on while they go from camp to camp. */
  enterParty(party: string, pass: Pass) {
    if (party === this.party && this.channels.party.isOpen) return;
    this.party = party;
    this.channels.party.enter(pass);
  }

  leaveParty() {
    if (this.party === null) return;
    this.party = null;
    this.channels.party.leave();
    this.rest();
  }

  /** Nobody listens anymore, so the microphone goes off for good. */
  private rest() {
    if (!Object.values(this.channels).some(({ isOpen }) => isOpen)) this.microphone.close();
  }

  private whoIsClose({ ears, others }: Places): Company {
    const { friends, muted } = useStore.getState();
    const present = [...others].filter(([id]) => relationTo(id, friends) !== 'blocked');
    this.near = whoIsNear(ears, present, this.near);
    return { talksTo: this.near, hears: new Set([...this.near].filter((id) => !muted[id])) };
  }

  private whoIsInParty(): Company {
    const { party, muted } = useStore.getState();
    const others = party?.members.filter(({ id }) => id !== party.you) ?? [];
    return {
      talksTo: new Set(others.map(({ id }) => id)),
      hears: new Set(others.flatMap(({ id }) => (muted[id] ? [] : [id]))),
    };
  }

  private step() {
    const { near, party } = this.channels;
    const now = performance.now();
    const { you, party: mine } = useStore.getState();
    const places = this.places();
    const heard = near.step(this.whoIsClose(places), now);
    for (const [id, sound] of near.sounds) {
      const at = places.others.get(id);
      if (at) sound.move(places.ears, at);
    }
    this.inParty = party.step(this.whoIsInParty(), now);
    // Those who are here as well
    for (const { id, player } of mine?.members ?? []) {
      const theirs = this.inParty.get(id);
      if (player && theirs && theirs.level >= (heard.get(player)?.level ?? 0)) heard.set(player, theirs);
    }
    if (you && this.microphone.meter && (near.isOn || party.isOn)) heard.set(you, this.microphone.meter.read(now));

    for (const [id, what] of heard) this.show(id, what);
    for (const id of this.shown) if (!heard.has(id)) this.show(id, null);
    this.shown = new Set(heard.keys());
  }

  /** What comes from someone in the party, by their id there. */
  heardInParty(id: string) {
    return this.inParty.get(id) ?? null;
  }

  press(kind: ChannelKind, down: boolean) {
    this.channels[kind].press(down);
  }

  toggle(kind: ChannelKind) {
    this.channels[kind].toggle();
  }

  dispose() {
    this.leaveCamp();
    this.leaveParty();
    clearInterval(this.steps);
    this.unsubscribe();
    void this.context?.close();
  }
}
