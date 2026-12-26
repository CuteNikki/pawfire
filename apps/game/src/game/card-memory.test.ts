import { expect, test } from 'bun:test';

import { CardMemory } from './card-memory';

/** Only as much of a graphics card as there is to count, with every name as its own number. */
function makeCard() {
  const numbers = new Map<string | symbol, number>();
  const bound = new Map<number, object | null>();
  const nothing = () => undefined;
  const own: Record<string | symbol, unknown> = {
    drawingBufferWidth: 10,
    drawingBufferHeight: 10,
    getParameter: (name: number) => (name === numbers.get('SAMPLES') ? 4 : (bound.get(name) ?? null)),
  };
  const card = new Proxy(own, {
    get: (_, name) => {
      if (name in own) return own[name];
      if (typeof name === 'string' && /^[a-z]/.test(name)) return nothing;
      if (!numbers.has(name)) numbers.set(name, numbers.size + 1);
      return numbers.get(name);
    },
  });
  return { gl: card as unknown as WebGL2RenderingContext, bind: (to: number, what: object) => bound.set(to, what) };
}

test('counts what is kept on the graphics card until it is given back', () => {
  const { gl, bind } = makeCard();
  const memory = new CardMemory(gl);
  // A color and a depth for each of the four samples, and what's shown
  const canvas = 10 * 10 * 4 * 9;
  expect(memory.total).toBe(canvas);

  const [picture, cube, shape] = [{}, {}, {}];
  bind(gl.TEXTURE_BINDING_2D, picture);
  gl.texStorage2D(gl.TEXTURE_2D, 3, gl.RGBA8, 4, 2);
  expect(memory.total - canvas).toBe((8 + 2 + 1) * 4);
  bind(gl.TEXTURE_BINDING_CUBE_MAP, cube);
  gl.texStorage2D(gl.TEXTURE_CUBE_MAP, 1, gl.DEPTH_COMPONENT16, 4, 4);
  expect(memory.total - canvas).toBe(44 + 16 * 6 * 2);
  gl.deleteTexture(cube);
  gl.deleteTexture(cube);
  expect(memory.total - canvas).toBe(44);

  bind(gl.ARRAY_BUFFER_BINDING, shape);
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(10), gl.STATIC_DRAW);
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(5), gl.STATIC_DRAW);
  expect(memory.total - canvas).toBe(44 + 20);
  gl.deleteBuffer(shape);
  gl.deleteTexture(picture);
  expect(memory.total).toBe(canvas);
});
