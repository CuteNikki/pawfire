// Leaves out what the graphics card knows already, and what nobody sees. Godot says all of it again for each thing it draws, and in
// browsers every call goes to another process, which takes phones longer than the drawing itself. The picture stays the same.
//
// What only matters once something is drawn is only said by then, so whatever is changed back until then isn't said at all. And where a
// shape's numbers come from (a "vertex array") is kept for everything it's drawn with, as Godot has one for each shape, and says all of it
// again for each square of a crowd and each piece of the interface.

/** Where one of a shape's numbers come from, which place that is, and that in two numbers, which are different for every other source. */
interface Source {
  isOn: boolean;
  divisor: number;
  buffer: WebGLBuffer | null;
  size: number;
  kind: number;
  isShare: boolean;
  isWhole: boolean;
  stride: number;
  from: number;
  one: number;
  two: number;
}
/** What Godot takes for one, and all that it was drawn with so far. */
interface Corners {
  sources: Source[];
  triangles: WebGLBuffer | null;
  /** All of that in two numbers, and whether it's another one than `now` is. */
  one: number;
  two: number;
  isChanged: boolean;
  /** Those that were drawn with more than once. */
  made: Map<number, Made>;
  /** What's changed again and again for all others, which takes fewer calls than a new one for each. */
  passing: Made | null;
  /** All that `passing` was so far. */
  seen: Set<number>;
  now: Made | null;
  /** Godot's own one, until that is taken. */
  own: WebGLVertexArrayObject | null;
}
/** One that the graphics card has. */
interface Made {
  object: WebGLVertexArrayObject | null;
  sources: Source[];
  triangles: WebGLBuffer | null;
  owner: Corners;
  key: number;
  /** When it was last drawn with, counted in draws. */
  used: number;
}
/** A picture that's bound somewhere, or should be. */
interface Place {
  unit: number;
  target: number;
  wanted: WebGLTexture | null;
  bound: WebGLTexture | null;
  isChanged: boolean;
}
/** Something that's said before something is drawn, if it's different by then. */
interface Setting {
  /** What it is until someone says something else, or nothing where only the engine ever does. */
  before: readonly unknown[];
  wanted: readonly unknown[];
  said: readonly unknown[] | null;
  isChanged: boolean;
  say(...args: readonly unknown[]): void;
}
/** Whether the graphics card is done with a frame, which is taken for granted some frames later instead of waiting for it to answer. */
interface Fence {
  frame: number;
}
declare global {
  interface WebGLBuffer {
    number?: number;
    isGone?: boolean;
    /** What takes numbers from it. */
    users?: Set<Made>;
    /** What's in it, for small blocks of numbers. */
    holds?: Uint32Array | null;
  }
  interface WebGLVertexArrayObject {
    corners?: Corners;
  }
  interface WebGLTexture {
    /** What draws into it. */
    owner?: WebGLFramebuffer;
    ways?: Map<number, { wanted: number; said: number | null; isWhole: boolean }>;
    /** Whether nobody looks at it, so it only has to be there. */
    isUnused?: boolean;
  }
  interface WebGLRenderbuffer {
    isSmooth?: boolean;
    isUnused?: boolean;
  }
  interface WebGLFramebuffer {
    /** Whether it has several colors for each pixel, and what else it has than colors. */
    isSmooth?: boolean;
    depths?: Set<number>;
    colors?: WebGLTexture;
    far?: WebGLRenderbuffer;
    draws?: string;
  }
}
/** What turns the page around, which not every browser has. */
interface ClipControl {
  readonly LOWER_LEFT_EXT: number;
  readonly UPPER_LEFT_EXT: number;
  readonly NEGATIVE_ONE_TO_ONE_EXT: number;
  clipControlEXT(origin: number, depth: number): void;
}
type Call = (...args: never[]) => unknown;
type AnyCall = (...args: unknown[]) => unknown;
type Numbers = { readonly length: number; readonly [at: number]: number };

const DRAWS = /^draw(Arrays|Elements|Range)/;
/** These work on the picture of the unit that's active. */
const ON_PICTURES = /^(tex(Image|SubImage|Storage)|copyTex|compressedTex|generateMipmap)/;
const ON_BUFFERS = /^(bufferData|bufferSubData)$/;
/** These on what's drawn into, and the first ones go by what's on or off as well. */
const FILLS = /^(clear$|clearBuffer|blitFramebuffer$|readPixels$)/;
const ON_TARGETS = /^(framebuffer|checkFramebufferStatus|readBuffer|invalidate|copyTex|getFramebufferAttachment)/;
/** Whoever asks for something wants it to be as they left it. */
const ASKS = /^(getParameter|getIndexedParameter|getVertexAttrib|getTexParameter|getBuffer|copyBuffer|isEnabled)/;
/** What sets numbers of a program. */
const SETS_NUMBERS = /^uniform(\d(f|i|ui)v?|Matrix.*)$/;
/** How pictures are looked up, which only matters once something is drawn with them. */
const WAYS: number[] = [
  WebGL2RenderingContext.TEXTURE_WRAP_S,
  WebGL2RenderingContext.TEXTURE_WRAP_T,
  WebGL2RenderingContext.TEXTURE_WRAP_R,
  WebGL2RenderingContext.TEXTURE_MIN_FILTER,
  WebGL2RenderingContext.TEXTURE_MAG_FILTER,
];
/** What some settings are before anyone says anything. */
const BEFORE: Record<string, readonly unknown[]> = {
  blendFuncSeparate: [
    WebGL2RenderingContext.ONE,
    WebGL2RenderingContext.ZERO,
    WebGL2RenderingContext.ONE,
    WebGL2RenderingContext.ZERO,
  ],
  blendEquation: [WebGL2RenderingContext.FUNC_ADD],
  colorMask: [true, true, true, true],
};
/** The most vertex arrays for a single shape. Past that, the one that wasn't drawn with for the longest time is changed. */
const MOST_MADE = 1024;
/** Blocks of numbers up to this size are looked through for changes, in bytes. */
const SMALL = 4096;
/** After so many frames the graphics card is done with one: that many it keeps in the works at most, as browsers wait otherwise. */
const DONE_AFTER = 2;

const isSame = (one: readonly unknown[] | null, other: readonly unknown[]) => {
  if (one?.length !== other.length) return false;
  for (let i = 0; i < other.length; i++) if (one[i] !== other[i]) return false;
  return true;
};
const mix = (one: number, other: number) => {
  const mixed = Math.imul(one ^ other, 0x9e3779b1);
  return mixed ^ (mixed >>> 15);
};
const newSource = (): Source => ({
  isOn: false,
  divisor: 0,
  buffer: null,
  size: 0,
  kind: 0,
  isShare: false,
  isWhole: false,
  stride: 0,
  from: 0,
  one: 0,
  two: 0,
});

/** Whether the game does nothing with its finished picture but show it, so it can be drawn right onto the page: see `finished` below. */
export const finishedPicture = { isOnlyShown: false };

export function leaveOutRepeats(gl: WebGL2RenderingContext) {
  const all = gl as unknown as Record<string, Call>;
  const own = <Name extends keyof WebGL2RenderingContext>(name: Name) =>
    (gl[name] as Call).bind(gl) as unknown as WebGL2RenderingContext[Name];
  /** How many frames were shown, and how much was drawn. */
  let frame = 0;
  let draws = 0;

  // --- What's on or off, and how things are drawn
  const changed: Setting[] = [];
  const settleSettings = () => {
    if (!changed.length) return;
    for (const setting of changed) {
      setting.isChanged = false;
      if (isSame(setting.said, setting.wanted)) continue;
      setting.said = setting.wanted;
      setting.say(...setting.wanted);
    }
    changed.length = 0;
  };
  const want = (setting: Setting, wanted: readonly unknown[]) => {
    setting.wanted = wanted;
    if (setting.isChanged) return;
    setting.isChanged = true;
    changed.push(setting);
  };
  const settings: Setting[] = [];
  /** What all corners of a shape have where it has none of some numbers. */
  const same: ({ says: string; again: () => void } | undefined)[] = [];
  const newSetting = (say: AnyCall, before: readonly unknown[] = []): Setting => {
    const setting = { before, wanted: before, said: before.length ? before : null, isChanged: false, say };
    settings.push(setting);
    return setting;
  };
  /** For whatever else is drawn in between: returns what puts all of these back to where they were. */
  const setAside = () => {
    const held = settings.map(({ wanted }) => wanted);
    const numbersHeld = [...same];
    return () => {
      for (const at of same.keys()) (numbersHeld[at]?.again ?? (() => gl.vertexAttrib4f(at, 0, 0, 0, 1)))();
      for (const [i, setting] of settings.entries()) {
        const wanted = held[i] ?? setting.before;
        if (wanted.length && !isSame(setting.wanted, wanted)) want(setting, wanted);
      }
    };
  };
  const switches = new Map<number, Setting>();
  const [enable, disable] = [own('enable'), own('disable')];
  const turn = (what: number, isOn: boolean) => {
    let setting = switches.get(what);
    if (!setting)
      switches.set(what, (setting = newSetting((on) => (on ? enable(what) : disable(what)), [what === gl.DITHER])));
    if (setting.wanted[0] !== isOn) want(setting, [isOn]);
  };
  gl.enable = (what) => turn(what, true);
  gl.disable = (what) => turn(what, false);
  for (const name of [
    'blendFuncSeparate',
    'blendEquation',
    'blendColor',
    'depthMask',
    'depthFunc',
    'cullFace',
    'frontFace',
    'viewport',
    'colorMask',
    'clearColor',
    'clearDepth',
    'clearStencil',
    'stencilMask',
    'stencilFunc',
    'stencilOp',
    'polygonOffset',
  ] as const) {
    const setting = newSetting(all[name]!.bind(gl) as AnyCall, BEFORE[name]);
    all[name] = ((...args: unknown[]) => {
      if (!isSame(setting.wanted, args)) want(setting, args);
    }) as Call;
  }
  // On the page, everything is the other way up
  const cut = own('scissor');
  let isTurned = false;
  const scissor = newSetting(((x: number, y: number, wide: number, high: number) =>
    cut(x, isTurned ? gl.drawingBufferHeight - y - high : y, wide, high)) as AnyCall);
  gl.scissor = (...args) => {
    if (!isSame(scissor.wanted, args)) want(scissor, args);
  };
  const clip = navigator.maxTouchPoints ? (gl.getExtension('EXT_clip_control') as ClipControl | null) : null;
  const upwards = newSetting(
    ((isUp: boolean) =>
      clip?.clipControlEXT(isUp ? clip.LOWER_LEFT_EXT : clip.UPPER_LEFT_EXT, clip.NEGATIVE_ONE_TO_ONE_EXT)) as AnyCall,
    [true],
  );
  const turnPage = (isNow: boolean) => {
    if (isNow === isTurned) return;
    isTurned = isNow;
    want(upwards, [!isNow]);
    scissor.said = null;
    if (scissor.wanted.length) want(scissor, scissor.wanted);
  };
  // The same, for colors and how see-through they are at once
  gl.blendFunc = (from, to) => gl.blendFuncSeparate(from, to, from, to);
  gl.blendEquationSeparate = (colors, see) => {
    if (colors !== see) throw new Error('Two ways to blend at once are not kept apart here');
    gl.blendEquation(colors);
  };
  for (const name of ['stencilMaskSeparate', 'stencilFuncSeparate', 'stencilOpSeparate'] as const)
    all[name] = () => {
      throw new Error('Two sides with other stencils are not kept apart here');
    };

  // --- What it's drawn into. The engine has a picture of its own instead of the page, and copies that to it at the end of each frame:
  // from the second frame on it draws into the page itself.
  const bindTarget = own('bindFramebuffer');
  let drawnTo: WebGLFramebuffer | null = null;
  let readFrom: WebGLFramebuffer | null = null;
  let boundToDraw: WebGLFramebuffer | null = null;
  let boundToRead: WebGLFramebuffer | null = null;
  let page: WebGLFramebuffer | null = null;
  // And Godot has another one, which it draws all of the game into, upside down, to put that onto the page as the last thing it does. Phones
  // write as many pixels as the page has to their memory for that, and get them from there again. So once it's known which one that is, it's
  // the page as well, the other way up.
  let finished: WebGLFramebuffer | null = null;
  const settleDrawnTo = (wanted = drawnTo) => {
    if (wanted === boundToDraw) return;
    if (readFrom === wanted) {
      bindTarget(gl.FRAMEBUFFER, wanted);
      boundToRead = wanted;
    } else bindTarget(gl.DRAW_FRAMEBUFFER, wanted);
    boundToDraw = wanted;
  };
  const settleTargets = () => {
    settleDrawnTo();
    if (readFrom !== boundToRead) bindTarget(gl.READ_FRAMEBUFFER, (boundToRead = readFrom));
  };
  gl.bindFramebuffer = (target, next) => {
    if (!finishedPicture.isOnlyShown) finished = null;
    const to = next === page || next === finished ? null : next;
    if (target !== gl.READ_FRAMEBUFFER) {
      drawnTo = to;
      turnPage(!!next && next === finished);
    }
    if (target !== gl.DRAW_FRAMEBUFFER) readFrom = to;
  };
  const deleteTarget = own('deleteFramebuffer');
  gl.deleteFramebuffer = (which) => {
    if (which) {
      if (which === finished) {
        finished = null;
        turnPage(false);
      }
      if (which === drawnTo) drawnTo = null;
      if (which === readFrom) readFrom = null;
      if (which === boundToDraw) boundToDraw = null;
      if (which === boundToRead) boundToRead = null;
    }
    deleteTarget(which);
  };
  /** For work that draws nothing: with the page as its target, that would be fetched and put back for it. */
  let aside: WebGLFramebuffer | null = null;
  const makeAside = () => {
    aside = gl.createFramebuffer();
    const buffer = gl.createRenderbuffer();
    bindRenderbuffer(gl.RENDERBUFFER, buffer);
    store(gl.RENDERBUFFER, gl.RGBA8, 1, 1);
    bindRenderbuffer(gl.RENDERBUFFER, renderbuffer);
    bindTarget(gl.DRAW_FRAMEBUFFER, (boundToDraw = aside));
    attach(gl.DRAW_FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.RENDERBUFFER, buffer);
    return aside;
  };

  // What's needed to know whether something is smoothed, and what it has besides colors
  let renderbuffer: WebGLRenderbuffer | null = null;
  const bindRenderbuffer = own('bindRenderbuffer');
  gl.bindRenderbuffer = (target, next) => {
    if (next === renderbuffer) return;
    renderbuffer = next;
    bindRenderbuffer(target, next);
  };
  const deleteRenderbuffer = own('deleteRenderbuffer');
  gl.deleteRenderbuffer = (which) => {
    if (which && which === renderbuffer) renderbuffer = null;
    deleteRenderbuffer(which);
  };
  const storeSmooth = own('renderbufferStorageMultisample');
  gl.renderbufferStorageMultisample = (target, samples, ...others) => {
    if (renderbuffer) renderbuffer.isSmooth = samples > 1;
    storeSmooth(target, samples, ...others);
  };
  const store = own('renderbufferStorage');
  gl.renderbufferStorage = (target, kind, wide, high) => {
    if (renderbuffer) renderbuffer.isSmooth = false;
    if (renderbuffer?.isUnused) store(target, kind, 1, 1);
    else store(target, kind, wide, high);
  };
  const targetOf = (target: number) => (target === gl.READ_FRAMEBUFFER ? readFrom : drawnTo);
  const attach = own('framebufferRenderbuffer');
  gl.framebufferRenderbuffer = (target, at, kind, buffer) => {
    settleTargets();
    const to = targetOf(target);
    if (to && at === gl.COLOR_ATTACHMENT0) to.isSmooth = buffer?.isSmooth ?? false;
    else if (to) {
      (to.depths ??= new Set()).add(at);
      to.far = buffer ?? undefined;
    }
    attach(target, at, kind, buffer);
  };
  const attachPicture = own('framebufferTexture2D');
  gl.framebufferTexture2D = (target, at, kind, picture, level) => {
    settleTargets();
    const to = targetOf(target);
    if (to && at === gl.COLOR_ATTACHMENT0) {
      to.colors = picture ?? undefined;
      if (picture) picture.owner = to;
    } else if (to) (to.depths ??= new Set()).add(at);
    attachPicture(target, at, kind, picture, level);
  };
  const drawColors = own('drawBuffers');
  gl.drawBuffers = (which) => {
    const says = [...which].join();
    if (!drawnTo || drawnTo.draws === says) return;
    settleTargets();
    drawnTo.draws = says;
    drawColors(which);
  };

  // --- Copies of whole pictures. Once the world is drawn, Godot copies how far away things are along with the colors, and then again to the size
  // of the page. No shader here looks that up (`hint_depth_texture`), so both are left out, and phones needn't keep what isn't needed anymore.
  const [copy, forget] = [own('blitFramebuffer'), own('invalidateFramebuffer')];
  gl.blitFramebuffer = (fromX, fromY, toX, toY, atX, atY, untilX, untilY, mask, how) => {
    if (!drawnTo && !readFrom) return void frame++;
    if (mask === gl.DEPTH_BUFFER_BIT && !readFrom?.isSmooth) {
      if (!drawnTo?.depths) return;
      settleDrawnTo();
      return forget(gl.DRAW_FRAMEBUFFER, [...drawnTo.depths]);
    }
    const isLast = !!readFrom?.isSmooth && mask === (gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    settleSettings();
    settleTargets();
    if (isLast && readFrom?.depths) forget(gl.READ_FRAMEBUFFER, [...readFrom.depths]);
    copy(fromX, fromY, toX, toY, atX, atY, untilX, untilY, mask & gl.COLOR_BUFFER_BIT || mask, how);
    if (isLast) forget(gl.READ_FRAMEBUFFER, [gl.COLOR_ATTACHMENT0]);
    if (drawnTo || !readFrom) return;
    // That was the engine's own one
    frame++;
    page = readFrom;
    drawnTo = readFrom = null;
    const [{ colors, far }, held, before] = [page, renderbuffer, placeOf(gl.TEXTURE_2D).wanted];
    if (colors) {
      colors.isUnused = true;
      gl.bindTexture(gl.TEXTURE_2D, colors);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
      gl.bindTexture(gl.TEXTURE_2D, before);
    }
    if (!far) return;
    far.isUnused = true;
    gl.bindRenderbuffer(gl.RENDERBUFFER, far);
    gl.renderbufferStorage(gl.RENDERBUFFER, gl.DEPTH_COMPONENT24, 1, 1);
    gl.bindRenderbuffer(gl.RENDERBUFFER, held);
  };

  // --- Which program, and its numbers, which each of them keeps
  const use = own('useProgram');
  let program: WebGLProgram | null = null;
  let usedProgram: WebGLProgram | null = null;
  const settleProgram = () => {
    if (program !== usedProgram) use((usedProgram = program));
  };
  gl.useProgram = (next) => void (program = next);
  const said = new WeakMap<WebGLUniformLocation, number[]>();
  for (const name in gl) {
    if (!SETS_NUMBERS.test(name)) continue;
    const before = all[name]!.bind(gl) as (...args: unknown[]) => void;
    const isMatrix = name.startsWith('uniformMatrix');
    if (isMatrix || name.endsWith('v'))
      all[name] = ((place: WebGLUniformLocation | null, ...args: unknown[]) => {
        if (!place) return;
        const [numbers, from = 0, count = 0] = (isMatrix ? args.slice(1) : args) as [Numbers, number?, number?];
        const size = count || numbers.length - from;
        const last = said.get(place);
        if (last?.length === size) {
          let i = 0;
          while (i < size && last[i] === numbers[from + i]) i++;
          if (i === size) return;
          for (; i < size; i++) last[i] = numbers[from + i]!;
        } else {
          const kept = new Array<number>(size);
          for (let i = 0; i < size; i++) kept[i] = numbers[from + i]!;
          said.set(place, kept);
        }
        settleProgram();
        before(place, ...args);
      }) as Call;
    else
      all[name] = ((place: WebGLUniformLocation | null, ...numbers: number[]) => {
        if (!place || isSame(said.get(place) ?? null, numbers)) return;
        said.set(place, numbers);
        settleProgram();
        before(place, ...numbers);
      }) as Call;
  }

  // --- Buffers
  const bindBuffer = own('bindBuffer');
  let numbers: WebGLBuffer | null = null;
  let boundNumbers: WebGLBuffer | null = null;
  let block: WebGLBuffer | null = null;
  let boundBlock: WebGLBuffer | null = null;
  const settleNumbers = (wanted = numbers) => {
    if (wanted !== boundNumbers) bindBuffer(gl.ARRAY_BUFFER, (boundNumbers = wanted));
  };
  const settleBlock = () => {
    if (block !== boundBlock) bindBuffer(gl.UNIFORM_BUFFER, (boundBlock = block));
  };
  gl.bindBuffer = (target, next) => {
    if (target === gl.ARRAY_BUFFER) numbers = next;
    else if (target === gl.UNIFORM_BUFFER) block = next;
    else if (target === gl.ELEMENT_ARRAY_BUFFER) {
      if (next === corners.triangles) return;
      mixInTriangles(corners);
      corners.triangles = next;
      mixInTriangles(corners);
    } else bindBuffer(target, next);
  };
  /** Before something is done with what's in a buffer. */
  const settleBuffer = (target: number) => {
    if (target === gl.ARRAY_BUFFER) settleNumbers();
    else if (target === gl.UNIFORM_BUFFER) settleBlock();
    else if (target === gl.ELEMENT_ARRAY_BUFFER) {
      // It would belong to the shape that's bound, so there's none
      if (boundCorners) bindCorners((boundCorners = null));
      bindBuffer(target, corners.triangles);
    }
  };

  /** What's in the memory of the game, which moves when that grows. */
  let words: Uint32Array = new Uint32Array(0);
  /** Whether a small block has these numbers already. They're kept if not. */
  const holdsAlready = (buffer: WebGLBuffer, data: unknown, from: number, size: number) => {
    if (
      !ArrayBuffer.isView(data) ||
      !size ||
      size > SMALL ||
      size % 4 ||
      (data.byteOffset + from) % 4 ||
      !(data instanceof Uint8Array)
    ) {
      buffer.holds = null;
      return false;
    }
    if (words.buffer !== data.buffer) words = new Uint32Array(data.buffer, 0, data.buffer.byteLength >> 2);
    const [first, count] = [(data.byteOffset + from) >> 2, size >> 2];
    const { holds } = buffer;
    if (holds?.length !== count) {
      buffer.holds = words.slice(first, first + count);
      return false;
    }
    let i = 0;
    while (i < count && holds[i] === words[first + i]) i++;
    if (i === count) return true;
    for (; i < count; i++) holds[i] = words[first + i]!;
    return false;
  };
  const putAll = own('bufferData') as AnyCall;
  all.bufferData = ((target: number, data: unknown, usage: number, from = 0, size = 0) => {
    if (target === gl.UNIFORM_BUFFER && block && holdsAlready(block, data, from, size)) return;
    settleBuffer(target);
    if (ArrayBuffer.isView(data)) putAll(target, data, usage, from, size);
    else putAll(target, data, usage);
  }) as Call;
  const put = own('bufferSubData') as AnyCall;
  all.bufferSubData = ((target: number, ...others: unknown[]) => {
    if (target === gl.UNIFORM_BUFFER && block) block.holds = null;
    settleBuffer(target);
    put(target, ...others);
  }) as Call;

  // Which block of numbers is where
  const blocks: { wanted: WebGLBuffer | null; bound: WebGLBuffer | null }[] = [];
  let areBlocksChanged = false;
  const bindBase = own('bindBufferBase');
  const settleBlocks = () => {
    if (!areBlocksChanged) return;
    areBlocksChanged = false;
    for (let at = 0; at < blocks.length; at++) {
      const one = blocks[at];
      if (!one || one.wanted === one.bound) continue;
      bindBase(gl.UNIFORM_BUFFER, at, (one.bound = boundBlock = one.wanted));
    }
  };
  gl.bindBufferBase = (target, at, next) => {
    if (target !== gl.UNIFORM_BUFFER) return bindBase(target, at, next);
    block = next;
    const one = (blocks[at] ??= { wanted: null, bound: null });
    one.wanted = next;
    if (one.wanted !== one.bound) areBlocksChanged = true;
  };
  const bindRange = own('bindBufferRange');
  gl.bindBufferRange = (target, at, next, from, size) => {
    if (target === gl.UNIFORM_BUFFER) {
      delete blocks[at];
      block = boundBlock = next;
    }
    bindRange(target, at, next, from, size);
  };

  // --- Shapes
  const [bindCorners, createCorners, deleteCorners] = [
    own('bindVertexArray'),
    own('createVertexArray'),
    own('deleteVertexArray'),
  ];
  const newCorners = (object: WebGLVertexArrayObject | null): Corners => ({
    sources: [],
    triangles: null,
    one: 0,
    two: 0,
    isChanged: true,
    made: new Map(),
    passing: null,
    seen: new Set(),
    now: null,
    own: object,
  });
  const none = newCorners(null);
  let corners = none;
  let wantedCorners: WebGLVertexArrayObject | null = null;
  let boundCorners: WebGLVertexArrayObject | null = null;
  let count = 0;
  const numberOf = (buffer: WebGLBuffer | null) => (buffer ? (buffer.number ??= ++count) : 0);
  /** Takes it out of the numbers for all of them if it's in there, and the other way around. */
  const mixIn = (to: Corners, one: number, two: number) => {
    to.one ^= one;
    to.two ^= two;
    to.isChanged = true;
  };
  const mixInTriangles = (to: Corners) => {
    const number = numberOf(to.triangles);
    mixIn(to, mix(0x1b873593, number), mix(0x85ebca6b, number));
  };
  const mixSource = (at: number, source: Source) => {
    const [number, shape, step] = [
      numberOf(source.buffer),
      source.kind * 8 + source.size,
      source.stride * 1024 + source.divisor * 4 + Number(source.isShare) * 2 + Number(source.isWhole),
    ];
    source.one = mix(mix(mix(mix(0x2545f491 + at, number), source.from), shape), step);
    source.two = mix(mix(mix(mix(0x5bd1e995 - at, step), shape), number), source.from);
  };
  /** Before a source is changed, and once it is. */
  const takeOut = (source: Source) => {
    if (source.isOn) mixIn(corners, source.one, source.two);
  };
  const putBack = (at: number, source: Source) => {
    mixSource(at, source);
    if (source.isOn) mixIn(corners, source.one, source.two);
  };
  const sourceAt = (at: number) => (corners.sources[at] ??= newSource());

  const [turnOn, turnOff] = [own('enableVertexAttribArray'), own('disableVertexAttribArray')];
  const [point, pointWhole] = [own('vertexAttribPointer'), own('vertexAttribIPointer')];
  const divide = own('vertexAttribDivisor');
  /** Takes one that's there apart from what it takes its numbers from. */
  const letGo = (made: Made) => {
    made.triangles?.users?.delete(made);
    for (const source of made.sources) source?.buffer?.users?.delete(made);
  };
  /** Says what's different about one that's there. */
  const tell = (made: Made) => {
    const { sources, triangles } = made.owner;
    letGo(made);
    bindCorners((boundCorners = made.object));
    if (made.triangles !== triangles) bindBuffer(gl.ELEMENT_ARRAY_BUFFER, (made.triangles = triangles));
    for (let at = 0; at < sources.length; at++) {
      const source = sources[at];
      if (!source) continue;
      const its = (made.sources[at] ??= newSource());
      const isOn = source.isOn && !source.buffer?.isGone;
      if (its.isOn !== isOn) (isOn ? turnOn : turnOff)(at);
      its.isOn = isOn;
      if (!isOn) continue;
      const { buffer, size, kind, isShare, isWhole, stride, from, divisor } = source;
      if (
        its.buffer !== buffer ||
        its.from !== from ||
        its.size !== size ||
        its.kind !== kind ||
        its.stride !== stride ||
        its.isShare !== isShare ||
        its.isWhole !== isWhole
      ) {
        settleNumbers(buffer);
        if (isWhole) pointWhole(at, size, kind, stride, from);
        else point(at, size, kind, isShare, stride, from);
      }
      if (its.divisor !== divisor) divide(at, divisor);
      Object.assign(its, source);
    }
    if (triangles) (triangles.users ??= new Set()).add(made);
    for (const source of made.sources) if (source?.buffer) (source.buffer.users ??= new Set()).add(made);
  };
  const settleCorners = () => {
    if (corners.isChanged) {
      corners.isChanged = false;
      const key = (corners.one >>> 0) * 0x200000 + (corners.two >>> 11);
      const { passing } = corners;
      let made = passing?.key === key ? passing : corners.made.get(key);
      if (!made) {
        const newMade = () => {
          const object = corners.own ?? createCorners();
          corners.own = null;
          return { object, sources: [], triangles: null, owner: corners, key, used: 0 };
        };
        if (!corners.seen.has(key)) {
          if (corners.seen.size >= MOST_MADE) corners.seen.clear();
          corners.seen.add(key);
          made = corners.passing ??= newMade();
        } else if (corners.made.size < MOST_MADE) corners.made.set(key, (made = newMade()));
        else {
          for (const one of corners.made.values()) if (!made || one.used < made.used) made = one;
          corners.made.delete(made!.key);
          corners.made.set(key, made!);
        }
        made!.key = key;
        tell(made!);
      }
      corners.now = made!;
    }
    const now = corners.now!;
    now.used = draws;
    if (now.object !== boundCorners) bindCorners((boundCorners = now.object));
  };
  const drop = (made: Made) => {
    letGo(made);
    if (made.object === boundCorners) boundCorners = null;
    deleteCorners(made.object);
    if (made.owner.passing === made) made.owner.passing = null;
    else made.owner.made.delete(made.key);
    if (made.owner.now !== made) return;
    made.owner.now = null;
    made.owner.isChanged = true;
  };

  gl.bindVertexArray = (next) => {
    wantedCorners = next;
    corners = next ? (next.corners ??= newCorners(next)) : none;
  };
  gl.deleteVertexArray = (which) => {
    if (!which) return;
    if (which === wantedCorners) gl.bindVertexArray(null);
    if (!which.corners) return deleteCorners(which);
    if (which.corners.own) deleteCorners(which);
    const { made, passing } = which.corners;
    for (const one of [...made.values(), ...(passing ? [passing] : [])]) drop(one);
    which.corners = undefined;
  };
  gl.enableVertexAttribArray = (at) => {
    const source = sourceAt(at);
    if (source.isOn) return;
    source.isOn = true;
    mixSource(at, source);
    mixIn(corners, source.one, source.two);
  };
  gl.disableVertexAttribArray = (at) => {
    const source = sourceAt(at);
    if (!source.isOn) return;
    source.isOn = false;
    mixIn(corners, source.one, source.two);
  };
  gl.vertexAttribDivisor = (at, divisor) => {
    const source = sourceAt(at);
    if (source.divisor === divisor) return;
    takeOut(source);
    source.divisor = divisor;
    putBack(at, source);
  };
  const pointTo = (
    at: number,
    size: number,
    kind: number,
    isShare: boolean,
    isWhole: boolean,
    stride: number,
    from: number,
  ) => {
    const source = sourceAt(at);
    if (
      source.buffer === numbers &&
      source.from === from &&
      source.size === size &&
      source.kind === kind &&
      source.stride === stride &&
      source.isShare === isShare &&
      source.isWhole === isWhole
    )
      return;
    takeOut(source);
    source.buffer = numbers;
    source.from = from;
    source.size = size;
    source.kind = kind;
    source.stride = stride;
    source.isShare = isShare;
    source.isWhole = isWhole;
    putBack(at, source);
  };
  gl.vertexAttribPointer = (at, size, kind, isShare, stride, from) =>
    pointTo(at, size, kind, !!isShare, false, stride, from);
  gl.vertexAttribIPointer = (at, size, kind, stride, from) => pointTo(at, size, kind, false, true, stride, from);
  const deleteBuffer = own('deleteBuffer');
  gl.deleteBuffer = (which) => {
    if (which) {
      which.isGone = true;
      which.holds = null;
      // They would keep it for as long as they are there
      for (const made of [...(which.users ?? [])]) drop(made);
      if (which === numbers) numbers = null;
      if (which === boundNumbers) boundNumbers = null;
      if (which === block) block = null;
      if (which === boundBlock) boundBlock = null;
      for (const one of blocks) {
        if (one?.wanted === which) one.wanted = null;
        if (one?.bound === which) one.bound = null;
      }
      if (which === corners.triangles) gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, null);
    }
    deleteBuffer(which);
  };
  // Where a shape has none of some numbers, all of its corners have these
  for (const name in gl) {
    if (!/^vertexAttribI?\d/.test(name)) continue;
    const before = all[name]!.bind(gl) as AnyCall;
    all[name] = ((at: number, ...others: unknown[]) => {
      const says = [
        name,
        ...others.map((one) => (typeof one === 'object' ? [...(one as Iterable<number>)].join() : one)),
      ].join();
      if (same[at]?.says === says) return;
      // What it's said with may be in the memory of the game, which has something else there later
      const kept = others.map((one) => (typeof one === 'object' ? [...(one as Iterable<number>)] : one));
      same[at] = { says, again: () => all[name]!(...([at, ...kept] as never[])) };
      before(at, ...others);
    }) as Call;
  }

  // --- Pictures
  const activate = own('activeTexture');
  const bindPicture = own('bindTexture');
  const setWay = { whole: own('texParameteri'), other: own('texParameterf') };
  const places = new Map<number, Place>();
  const changedPlaces: Place[] = [];
  /** Those that are looked up in another way than the graphics card knows, and where they are. */
  const changedWays = new Map<WebGLTexture, Place>();
  let unit: number = gl.TEXTURE0;
  let activeUnit: number = gl.TEXTURE0;
  const settleUnit = (wanted: number) => {
    if (wanted !== activeUnit) activate((activeUnit = wanted));
  };
  const placeOf = (target: number) => {
    // All six sides of one are the same picture
    const whole =
      target >= gl.TEXTURE_CUBE_MAP_POSITIVE_X && target <= gl.TEXTURE_CUBE_MAP_NEGATIVE_Z
        ? gl.TEXTURE_CUBE_MAP
        : target;
    const key = unit * 0x10000 + whole;
    let place = places.get(key);
    if (!place) places.set(key, (place = { unit, target: whole, wanted: null, bound: null, isChanged: false }));
    return place;
  };
  const settlePlace = (place: Place) => {
    if (place.wanted === place.bound) return;
    settleUnit(place.unit);
    bindPicture(place.target, (place.bound = place.wanted));
  };
  const settleWays = (picture: WebGLTexture, { unit: at, target }: Place) => {
    for (const [about, way] of picture.ways!) {
      if (way.wanted === way.said) continue;
      settleUnit(at);
      (way.isWhole ? setWay.whole : setWay.other)(target, about, (way.said = way.wanted));
    }
  };
  const settlePictures = () => {
    if (changedPlaces.length) {
      for (const place of changedPlaces) {
        place.isChanged = false;
        settlePlace(place);
      }
      changedPlaces.length = 0;
    }
    if (!changedWays.size) return;
    for (const [picture, place] of changedWays) settleWays(picture, place);
    changedWays.clear();
  };
  gl.activeTexture = (next) => void (unit = next);
  gl.bindTexture = (target, next) => {
    const place = placeOf(target);
    const { wanted } = place;
    if (wanted === next) return;
    if (wanted && changedWays.get(wanted) === place) {
      // It may be somewhere else as well
      settlePlace(place);
      settleWays(wanted, place);
      changedWays.delete(wanted);
    }
    place.wanted = next;
    if (place.isChanged) return;
    place.isChanged = true;
    changedPlaces.push(place);
  };
  const deletePicture = own('deleteTexture');
  gl.deleteTexture = (which) => {
    if (which) {
      changedWays.delete(which);
      for (const place of places.values()) {
        if (place.wanted === which) place.wanted = null;
        if (place.bound === which) place.bound = null;
      }
    }
    deletePicture(which);
  };
  const lookUp = (isWhole: boolean) => (target: number, about: number, wanted: number) => {
    const place = placeOf(target);
    const picture = place.wanted;
    if (!picture) return;
    const ways = (picture.ways ??= new Map());
    const way = ways.get(about);
    if (way?.wanted === wanted) return;
    if (way) way.wanted = wanted;
    else ways.set(about, { wanted, said: null, isWhole });
    changedWays.set(picture, place);
    if (WAYS.includes(about)) return;
    // The others say which sizes there are of it, which is also needed to make those
    settlePlace(place);
    settleWays(picture, place);
    changedWays.delete(picture);
  };
  gl.texParameteri = lookUp(true);
  gl.texParameterf = lookUp(false);

  // --- Whether the graphics card is done, which phones can only tell by stopping everything until it is
  const isFence = (one: unknown): one is Fence => !!one && !(one instanceof WebGLSync);
  const isDone = (one: Fence) => frame - one.frame >= DONE_AFTER;
  const [askFence, forgetFence, awaitFence] = [own('getSyncParameter'), own('deleteSync'), own('clientWaitSync')];
  gl.fenceSync = () => ({ frame }) as unknown as WebGLSync;
  gl.getSyncParameter = (fence: WebGLSync, about: number) =>
    !isFence(fence)
      ? askFence(fence, about)
      : about !== gl.SYNC_STATUS
        ? null
        : isDone(fence)
          ? gl.SIGNALED
          : gl.UNSIGNALED;
  gl.deleteSync = (fence) => void (isFence(fence) || forgetFence(fence));
  gl.clientWaitSync = (fence, flags, longest) =>
    !isFence(fence) ? awaitFence(fence, flags, longest) : isDone(fence) ? gl.ALREADY_SIGNALED : gl.TIMEOUT_EXPIRED;

  // --- Before anything is done with all of that
  const settleToDraw = () => {
    draws++;
    if (!drawnTo && switches.get(gl.RASTERIZER_DISCARD)?.wanted[0]) settleDrawnTo(aside ?? makeAside());
    else settleDrawnTo();
    settleSettings();
    settleProgram();
    settleBlocks();
    settlePictures();
    settleCorners();
  };
  const settleAll = () => {
    settleTargets();
    settleSettings();
    settleProgram();
    settleBlocks();
    settleBlock();
    settleNumbers();
    settlePictures();
    settleUnit(unit);
    settleCorners();
  };
  const done = new Set(['bindFramebuffer', 'blitFramebuffer', 'framebufferRenderbuffer', 'framebufferTexture2D']);
  const settleBy = (name: string): ((target: number) => void) | null => {
    if (DRAWS.test(name)) return settleToDraw;
    // What's written to must not be bound elsewhere
    if (name === 'beginTransformFeedback') return () => (settleNumbers(), settleToDraw());
    if (FILLS.test(name)) return () => (settleTargets(), settleSettings());
    if (ON_PICTURES.test(name))
      return (target) => {
        if (name.startsWith('copy')) settleTargets();
        settlePlace(placeOf(target));
        settleUnit(unit);
      };
    if (ON_TARGETS.test(name)) return settleTargets;
    if (ASKS.test(name)) return settleAll;
    return null;
  };
  for (const name in gl) {
    if (typeof all[name] !== 'function' || done.has(name) || ON_BUFFERS.test(name)) continue;
    const settle = settleBy(name);
    if (!settle) continue;
    const before = all[name].bind(gl) as AnyCall;
    all[name] = ((...args: unknown[]) => {
      settle(args[0] as number);
      return before(...args);
    }) as Call;
  }
  // The last thing there is to a frame: the finished picture, put onto the page
  const drawCorners = gl.drawArrays.bind(gl);
  gl.drawArrays = (kind, first, count) => {
    if (
      clip &&
      finishedPicture.isOnlyShown &&
      !drawnTo &&
      !isTurned &&
      !switches.get(gl.RASTERIZER_DISCARD)?.wanted[0]
    ) {
      const shown = places.get(gl.TEXTURE0 * 0x10000 + gl.TEXTURE_2D)?.wanted?.owner;
      if (shown && shown === finished) return;
      finished = shown ?? null;
    }
    drawCorners(kind, first, count);
  };
  const setPicture = all.texImage2D as unknown as AnyCall;
  all.texImage2D = ((target: number, level: number, kind: number, wide: number, high: number, ...others: unknown[]) => {
    const isUnused = placeOf(target).wanted?.isUnused;
    return setPicture(target, level, kind, isUnused ? 1 : wide, isUnused ? 1 : high, ...others);
  }) as Call;

  // What's known here doesn't have to be asked, which would mean to wait for the graphics card
  const ask = gl.getParameter.bind(gl) as (what: number) => unknown;
  const known = new Map<number, () => unknown>([
    [gl.DRAW_FRAMEBUFFER_BINDING, () => drawnTo ?? page],
    [gl.READ_FRAMEBUFFER_BINDING, () => readFrom ?? page],
    [gl.RENDERBUFFER_BINDING, () => renderbuffer],
    [gl.CURRENT_PROGRAM, () => program],
    [gl.VERTEX_ARRAY_BINDING, () => wantedCorners],
    [gl.ELEMENT_ARRAY_BUFFER_BINDING, () => corners.triangles],
    [gl.ARRAY_BUFFER_BINDING, () => numbers],
    [gl.UNIFORM_BUFFER_BINDING, () => block],
    [gl.TEXTURE_BINDING_2D, () => placeOf(gl.TEXTURE_2D).wanted],
    [gl.ACTIVE_TEXTURE, () => unit],
  ]);
  gl.getParameter = (what: number) => {
    const isOn = switches.get(what)?.wanted[0];
    if (isOn !== undefined) return isOn;
    const its = known.get(what);
    return its ? its() : ask(what);
  };
  return setAside;
}
