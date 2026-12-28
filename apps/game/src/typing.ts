/** Whoever hasn't changed anything for this long only left it there, in ms. */
const PAUSES = 5000;

/** Who a message is for: everyone at the camp, or someone there by their id. */
export type Reader = 'everyone' | { id: string };

const idOf = (reader: Reader | null) => (reader && reader !== 'everyone' ? reader.id : undefined);

/** Tells the camp that the player writes something, for others to see it above their head, and that they stopped. */
export class Typing {
  private reader: Reader | null = null;
  private timer: ReturnType<typeof setTimeout> | undefined;

  /** `tell` is called when it begins, for someone else or ends, and `to` is whom a whisper is for. */
  constructor(private tell: (on: boolean, to: string | undefined) => void) {}

  /** They wrote something for `reader`, or there's nothing anymore that others could get, with null. */
  write(reader: Reader | null) {
    clearTimeout(this.timer);
    if (reader) this.timer = setTimeout(() => this.write(null), PAUSES);
    if (Boolean(reader) === Boolean(this.reader) && idOf(reader) === idOf(this.reader)) return;
    this.reader = reader;
    this.tell(reader !== null, idOf(reader));
  }
}
