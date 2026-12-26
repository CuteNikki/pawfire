import { isLasting, type Player, type ServerEvent } from '@campfire/shared';

/**
 * Players who are at the camp, but whose cats aren't made yet: with many of them that takes a moment, and only a few fit
 * into one frame. Meanwhile it keeps track of what they do.
 */
export class Waiting {
  private players: Player[] = [];

  /** Those closest to where the player starts come first. */
  add(players: readonly Player[], { x, z }: { x: number; z: number }) {
    const far = ({ pose }: Player) => Math.hypot(pose.x - x, pose.z - z);
    this.players = players.toSorted((a, b) => far(a) - far(b));
  }

  take() {
    return this.players.shift();
  }

  get isEmpty() {
    return !this.players.length;
  }

  clear() {
    this.players = [];
  }

  handle(event: ServerEvent) {
    if (!this.players.length) return;
    if (event.type === 'left') {
      this.players = this.players.filter(({ id }) => id !== event.id);
      return;
    }
    if (event.type === 'moves') {
      for (const [number, pose] of event.moves) {
        const player = this.players.find((one) => one.number === number);
        if (player) Object.assign(player, { pose, ...(pose.speed > 0 && { emote: null, dance: null }) });
      }
      return;
    }
    const player = 'id' in event && this.players.find(({ id }) => id === event.id);
    if (!player) return;
    if (event.type === 'look') player.look = event.look;
    else if (event.type === 'floatie' || event.type === 'light') player[event.type] = event.on;
    else if (event.type === 'snowball') player.snowball = event.on;
    else if (event.type === 'throw') player.snowball = false;
    else if (event.type === 'fishing') player.fishing = event.at;
    else if (event.type === 'catch') Object.assign(player, { fishing: null, carries: event.catch });
    else if (event.type === 'release') player.carries = null;
    else if (event.type === 'snack')
      Object.assign(player, { snack: event.snack, ...(event.how === 'cook' && { carries: null }) });
    else if (event.type === 'emote')
      Object.assign(player, { emote: isLasting(event.emote) ? event.emote : null, dance: event.dance });
  }
}
