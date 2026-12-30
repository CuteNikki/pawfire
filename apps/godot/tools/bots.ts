// Players that really connect: every third one walks around the fire, the others dance, sit or stand, and some say something
import { createRandom, EVERYONES_CAMP, Land, landOf, randomLook, SEND_RATE } from '../../../packages/shared/src';

const NAMES = ['Maple', 'Biscuit', 'Pebble', 'Clover', 'Mochi', 'Ember', 'Willow', 'Pumpkin', 'Hazel', 'Noodle'];
const WORDS = ['Hi everyone!', 'Who wants a marshmallow?', 'Look at the lights over there', 'brb', 'haha'];

export function bots(address: string, count: number) {
  const land = new Land(landOf(EVERYONES_CAMP));
  const sockets = Array.from({ length: count }, (_, i) => {
    const socket = new WebSocket(`${address.replace('http', 'ws')}/ws`);
    const say = (event: object) => socket.readyState === WebSocket.OPEN && socket.send(JSON.stringify(event));
    const away = 3.2 + Math.sqrt(i) * 1.1;
    const walks = i % 3 === 0;
    const speed = walks ? 2.2 + (i % 4) * 0.4 : 0;
    const placeAt = (seconds: number) => {
      const turn = i * 2.4 + (seconds * speed) / away;
      const [x, z] = [Math.cos(turn) * away, Math.sin(turn) * away];
      return {
        x,
        y: land.floorHeight(x, z),
        z,
        yaw: walks ? Math.atan2(-Math.sin(turn), Math.cos(turn)) : Math.atan2(-x, -z),
        speed,
        grounded: true,
      };
    };
    let timer: ReturnType<typeof setInterval> | undefined;
    socket.onopen = () => {
      say({
        type: 'join',
        name: `${NAMES[i % NAMES.length]} ${i + 1}`,
        look: randomLook(createRandom(i + 1)),
        camp: null,
        browser: null,
        at: placeAt(0),
      });
      const from = performance.now();
      const move = () => say({ type: 'move', pose: placeAt((performance.now() - from) / 1000) });
      move();
      if (i % 3 === 1) say({ type: 'emote', emote: 'dance', seed: i });
      if (i % 6 === 2) say({ type: 'emote', emote: 'sit' });
      timer = setInterval(() => {
        if (walks) move();
        if (Math.random() < 0.02 / SEND_RATE)
          say({ type: 'chat', text: WORDS[Math.floor(Math.random() * WORDS.length)] });
      }, 1000 / SEND_RATE);
    };
    socket.onclose = () => clearInterval(timer);
    return socket;
  });
  return {
    leave: () => sockets.forEach((socket) => socket.close()),
    /** The first one says something to the server, such as { type: 'time', hour: 22 } or { type: 'season', change: 'summer' }. */
    say: (event: object) => sockets[0]?.send(JSON.stringify(event)),
  };
}
