/** Someone in a voice chat, by its name and what they go by there. */
export interface Speaker {
  room: string;
  identity: string;
}

/** What the game asks for: what someone said around a report about them. */
export interface Asked {
  report: string;
  whom: Speaker[];
}

/** What it gets for it a minute later, as a sound file. Null if nothing was said. */
export interface Recorded {
  report: string;
  sound: Uint8Array | null;
}

export const nameOf = ({ room, identity }: Speaker) => `${room} ${identity}`;
