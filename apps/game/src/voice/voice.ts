import type { VoicePass } from '@campfire/shared';

import { relationTo } from '../friends';
import { partyOthers } from '../party';
import { useStore } from '../store';
import { Channel, type ChannelKind } from './channel';
import { closest, GETS, SENDS, whoIsNear, type Ears } from './hearing';
import { microphone } from './microphone';
import type { Heard } from './sound';

/** Where everyone is. */
export interface Places {
  ears: Ears;
  others: Map<string, { x: number; y: number; z: number }>;
}

/** How often it looks who is where, in ms. */
const STEP = 100;
/** How many voices follow whoever they belong to smoothly. With more than that at once, nobody hears that the others don't. */
const SMOOTH = 8;
/** What the microphone has to be opened anew for. */
const OPENS_WITH = ['microphoneId', 'echoCancellation', 'noiseSuppression'] as const;

/**
 * Voices of those who are close, which get quieter the further away they are, and of the player's party, wherever they
 * are. Others aren't even sent.
 */
export class Voice {
  private channels: Record<ChannelKind, Channel>;
  /** The party the player can talk to. */
  private party: string | null = null;
  /** What they go by there. */
  private member: string | null = null;
  /** Whom they hear around them, and who hears them. */
  private near = { from: new Set<string>(), to: new Set<string>() };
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
    this.channels = { near: new Channel('near', microphone), party: new Channel('party', microphone) };
    this.steps = setInterval(() => this.step(), STEP);
    this.unsubscribe = useStore.subscribe(({ settings }, before) => {
      if (settings === before.settings) return;
      if (OPENS_WITH.some((name) => settings[name] !== before.settings[name])) {
        microphone.close();
        for (const channel of Object.values(this.channels)) void channel.renew();
      }
      for (const channel of Object.values(this.channels)) channel.update();
      this.rest();
    });
  }

  /** The player came to a camp, or came back to it. */
  enterCamp(pass: VoicePass) {
    this.channels.near.enter(pass);
  }

  leaveCamp() {
    this.channels.near.leave();
    this.near = { from: new Set(), to: new Set() };
    this.rest();
  }

  /** They are in a party. It goes on while they go from camp to camp. */
  enterParty({ party, member, ...pass }: VoicePass & { party: string; member: string }) {
    if (party === this.party && member === this.member && this.channels.party.isOpen) return;
    this.party = party;
    this.member = member;
    this.channels.party.enter(pass);
  }

  leaveParty() {
    if (this.party === null) return;
    this.party = this.member = null;
    this.channels.party.leave();
    this.rest();
  }

  private rest() {
    if (!Object.values(this.channels).some(({ isOpen }) => isOpen)) microphone.rest();
  }

  private whoIsClose({ ears, others }: Places) {
    const { friends, settings } = useStore.getState();
    const present = [...others].filter(([id]) => relationTo(id, friends) !== 'blocked');
    this.near = {
      from: whoIsNear(ears, present, this.near.from, settings.hearsUntil, GETS),
      to: whoIsNear(ears, present, this.near.to, settings.heardUntil, SENDS),
    };
    return this.near;
  }

  private step() {
    const { near, party } = this.channels;
    const now = performance.now();
    const { you, party: mine } = useStore.getState();
    const places = this.places();
    const { from, to } = this.whoIsClose(places);
    const heard = near.step(from, to, now);
    const talking = [...places.others].filter(([id]) => heard.get(id)?.talks);
    const smooth = closest(places.ears, talking, SMOOTH);
    for (const [id, sound] of near.sounds) {
      const at = places.others.get(id);
      if (at) sound.move(places.ears, at, smooth.has(id));
    }
    const members = new Set(partyOthers().map(({ id }) => id));
    this.inParty = party.step(members, members, now);
    // Those who are here as well
    for (const { id, player } of mine?.members ?? []) {
      const theirs = this.inParty.get(id);
      if (player && theirs && theirs.level >= (heard.get(player)?.level ?? 0)) heard.set(player, theirs);
    }
    if (you && microphone.meter && (near.isOn || party.isOn))
      heard.set(you, { ...microphone.meter.read(now), isSilenced: false });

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
  }
}
