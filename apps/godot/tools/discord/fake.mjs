// ADDRESS LOG: a made-up Discord that listens there, answers like the real one, and writes what it gets into a file. For Node and Bun, on
// any system, as Discord makes its socket or pipe with Node as well.
import { appendFileSync } from 'node:fs';
import { createServer } from 'node:net';

const [path, log] = process.argv.slice(2);
const note = (what) => appendFileSync(log, `${JSON.stringify(what)}\n`);
const say = (socket, kind, about) => {
  const words = Buffer.from(JSON.stringify(about));
  const head = Buffer.alloc(8);
  head.writeUInt32LE(kind, 0);
  head.writeUInt32LE(words.length, 4);
  socket.write(Buffer.concat([head, words]));
};
const server = createServer((socket) => {
  let came = Buffer.alloc(0);
  socket.on('data', (chunk) => {
    came = Buffer.concat([came, chunk]);
    while (came.length >= 8 && came.length >= 8 + came.readUInt32LE(4)) {
      const kind = came.readUInt32LE(0);
      const about = JSON.parse(came.subarray(8, 8 + came.readUInt32LE(4)).toString());
      came = came.subarray(8 + came.readUInt32LE(4));
      note({ kind, about });
      if (kind === 0) say(socket, 1, { cmd: 'DISPATCH', evt: 'READY', data: { v: 1 } });
      if (kind === 1) say(socket, 1, { cmd: about.cmd, nonce: about.nonce, evt: null, data: about.args.activity });
      if (kind === 3) say(socket, 4, about);
    }
  });
  socket.on('error', () => {});
  socket.on('close', () => came.length || note({ kind: 'gone' }));
});
server.on('error', ({ code }) => note({ kind: 'error', about: code }));
server.listen(path, () => note({ kind: 'listens' }));
