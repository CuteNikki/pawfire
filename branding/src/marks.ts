// The marks, each drawn on a 512 x 512 field, in the game's look: plum ink lines and two flat tones.
/** Darker than the dark menus, for the line to be seen on those too. */
export const INK = '#110b14';
export const CREAM = '#fff6ea';
export const C = {
  ember: '#e2502f',
  fire: '#f5852f',
  glow: '#ffb83f',
  light: '#ffe08a',
  coral: '#ef7f74',
  blush: '#f58a6b',
  night: '#2f2a52',
  dusk: '#453a6b',
  plum: '#5b4079',
  pine: '#24384a',
  toast: '#c97b3d',
  char: '#8a4b2a',
  wood: '#8a5a3c',
} as const;

export const line = (width = 14) =>
  `stroke="${INK}" stroke-width="${width}" stroke-linejoin="round" stroke-linecap="round"`;
export const shape = (d: string, fill: string, more = '') => `<path d="${d}" fill="${fill}" ${more}/>`;
export const oval = (x: number, y: number, rx: number, ry: number, fill: string, more = '') =>
  `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" fill="${fill}" ${more}/>`;
const group = (transform: string, ...inside: string[]) => `<g transform="${transform}">${inside.join('')}</g>`;

/** A drop of fire around 0,0: 1.4 wide, 2.25 high, its tip leaning over. */
const DROP = 'M.12-1.25C.16-.72.72-.4.72.28.72.74.4 1 0 1-.4 1-.72.74-.72.28-.72-.22-.12-.5.12-1.25Z';
export function drop(x: number, y: number, size: number, turn = 0, width = 14, flip = 1) {
  const at = (s: number, dy: number) =>
    `translate(${x} ${y}) rotate(${turn}) translate(0 ${dy}) scale(${s * flip} ${s})`;
  return (
    group(
      at(size, 0),
      `<path d="${DROP}" fill="${C.fire}" stroke="${INK}" stroke-width="${width / size}" stroke-linejoin="round"/>`,
    ) + group(at(size * 0.55, size * 0.36), `<path d="${DROP}" fill="${C.light}"/>`)
  );
}

/** Eyes, nose, mouth and cheeks as the characters have them, around the nose at x, y. */
export function face(x: number, y: number, s: number, nose: string = C.ember) {
  const eye = (side: number) =>
    group(
      `translate(${side * 62} -14)`,
      oval(0, 0, 25, 31, INK),
      `<path d="M-17 10a18 20 0 0 0 34 0a26 26 0 0 1-34 0Z" fill="#a5552f"/>`,
      oval(-8, -11, 9.5, 11, '#fff'),
      oval(9, 9, 4.5, 5, '#fff'),
    );
  return group(
    `translate(${x} ${y}) scale(${s})`,
    oval(-104, 26, 22, 13, C.blush, 'opacity=".75"'),
    oval(104, 26, 22, 13, C.blush, 'opacity=".75"'),
    eye(-1),
    eye(1),
    `<path d="M-10 8h20q3 0 1 3l-8 9q-3 3-6 0l-8-9q-2-3 1-3Z" fill="${nose}"/>`,
    `<path d="M-21 27q2 13 12 12 9-1 9-13 0 12 9 13 10 1 12-12" fill="none" ${line(6.5)}/>`,
  );
}

const tinyEyes = () =>
  [-1, 1]
    .map((side) => oval(256 + side * 74, 340, 36, 50, INK) + oval(256 + side * 74 - 11, 320, 14, 17, '#fff'))
    .join('');

/** The logo: a little flame that is a cat. `tiny` is for where it's only a few pixels big. */
export function flame({ tiny = false } = {}) {
  const body =
    'M256 470C146 470 76 402 76 304 76 236 98 196 100 104 146 118 176 144 194 176 214 144 244 106 246 30 300 70 328 126 330 176 346 146 372 118 412 104 414 196 436 236 436 304 436 402 366 470 256 470Z';
  return [
    shape(body, C.fire, line(tiny ? 26 : 15)),
    shape('M122 148C146 160 162 176 172 196 150 206 134 220 122 238 118 208 120 180 122 148Z', C.ember),
    shape('M390 148C366 160 350 176 340 196 362 206 378 220 390 238 394 208 392 180 390 148Z', C.ember),
    shape(
      'M256 452C166 452 106 398 106 326 106 262 162 248 200 226 232 206 256 176 264 128 292 168 298 206 330 226 366 248 406 262 406 326 406 398 346 452 256 452Z',
      C.glow,
    ),
    shape(
      'M256 452C188 452 146 420 146 378 146 346 180 342 212 330 236 320 246 304 256 280 266 304 276 320 300 330 332 342 366 346 366 378 366 420 324 452 256 452Z',
      C.light,
    ),
    tiny ? tinyEyes() : face(256, 344, 1.12),
  ].join('');
}

/** Its sidekick: a toasted marshmallow with ears, on its stick. */
export function mallow() {
  const ear = (side: number) =>
    group(
      `translate(${256 + side * 66} 126) scale(${side} 1)`,
      shape('M-46 34C-40-8-6-52 34-70 48-30 54 14 44 58Z', C.toast, line(15)),
      shape('M-12 22C-6-4 8-22 24-34 30-10 32 14 28 34Z', C.coral),
    );
  const body =
    'M134 170C134 122 184 104 256 104 328 104 378 122 378 170L390 346C390 398 334 414 256 414 178 414 122 398 122 346Z';
  return group(
    'rotate(9 256 256)',
    shape('M256 404L256 478', 'none', `stroke="${INK}" stroke-width="42" stroke-linecap="round"`),
    shape('M256 404L256 478', 'none', `stroke="${C.wood}" stroke-width="16" stroke-linecap="round"`),
    ear(-1),
    ear(1),
    shape(body, CREAM),
    `<clipPath id="mallow"><path d="${body}"/></clipPath>`,
    `<g clip-path="url(#mallow)">`,
    shape('M100 330C150 362 330 372 410 322L410 430 100 430Z', '#f3dcc4'),
    shape(
      'M100 80H410V196C396 222 372 220 362 200 350 178 326 186 318 204 306 232 276 226 268 204 260 186 236 186 228 202 216 224 190 222 180 202 168 182 150 236 100 210Z',
      C.toast,
    ),
    shape('M100 80H410V146C360 134 330 152 290 146 240 136 200 156 100 146Z', C.char, 'opacity=".55"'),
    `</g>`,
    shape(body, 'none', line(15)),
    face(256, 304, 0.98, C.coral),
  );
}

/** A shape as a marshmallow gets it over a fire: brown along its upper edges, and lighter further in. */
export const toasted = (one: string, id: string, brown: number, light: number, more = '') =>
  `<clipPath id="${id}">${one}</clipPath><g clip-path="url(#${id})"><g fill="${C.toast}">${one}</g><g fill="#eebd80" transform="translate(0 ${brown})">${one}</g><g fill="${CREAM}" transform="translate(0 ${light})">${one}</g>${more}</g>`;

export const PAD =
  'M256 262C312 262 344 306 372 342 402 380 384 440 332 440 302 440 284 428 256 428 228 428 210 440 180 440 128 440 110 380 140 342 168 306 200 262 256 262Z';
export const TOES = [
  [110, 246, 45, 60, -24],
  [195, 152, 51, 69, -8],
  [317, 152, 51, 69, 8],
  [402, 246, 45, 60, 24],
] as const;
/** The logo: a plain paw, or one that glows like a fire. Its line goes around the outside, `edge` wide and `deep` lower, as the letters have it. */
export function paw({ edge = 0, deep = 0, lit = false } = {}) {
  const parts = [
    ...TOES.map(
      ([x, y, w, h, turn]) =>
        `<ellipse cx="${x}" cy="${y}" rx="${w}" ry="${h}" transform="rotate(${turn} ${x} ${y})"/>`,
    ),
    `<path d="${PAD}"/>`,
  ];
  const all = parts.join('');
  // Nothing may shine through between the toes and the pad, however thin the line is
  const dark = edge
    ? `${oval(256, 240, 112, 46, INK)}<g fill="${INK}" ${line(edge * 2)}>${all}${deep ? `<g transform="translate(0 ${deep})">${all}</g>` : ''}</g>`
    : '';
  if (!lit) return `${dark}<g fill="${CREAM}">${all}</g>`;
  // Brightest at the bottom
  const glowing = parts.map((one, i) => {
    const share = i < TOES.length ? 0.72 : 1;
    const layer = (color: string, down: number) =>
      `<g fill="${color}" transform="translate(0 ${down * share})">${one}</g>`;
    return `<clipPath id="lit${i}">${one}</clipPath><g clip-path="url(#lit${i})">${layer(C.fire, 0)}${layer(C.glow, 34)}${layer(C.light, 74)}</g>`;
  });
  return dark + glowing.join('');
}
/** The middle of the paw, and how wide and high it is without its line. */
export const PAW = { x: 256, y: 262, width: 388, height: 360 };
