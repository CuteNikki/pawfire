// Leaves out what the graphics card knows already. Godot says all of it again for each thing it draws, and in browsers every call goes to
// another process, which takes phones longer than the drawing itself. What's left out changes nothing, so the picture stays the same.

/** Where one of a shape's numbers come from. */
interface Source {
  isOn: boolean;
  /** Whether it should be, which is only said before something is drawn: Godot turns most of them off after each draw, and on for the next. */
  isWanted: boolean;
  divisor: number;
  buffer: WebGLBuffer | null;
  /** Size, kind and so on, and whether they are whole numbers. */
  how: readonly [number, number, boolean, number, number] | null;
}
interface Corners {
  sources: Source[];
  /** Whether any of them may not be as it should. */
  areChanged: boolean;
  triangles: WebGLBuffer | null | undefined;
}
type Call = (...args: never[]) => unknown;
type Numbers = { readonly length: number; readonly [at: number]: number };

/** These work on the picture of the unit that's active, so that has to be the right one by then. */
const ON_PICTURES = /^(tex|copyTex|compressedTex|generateMipmap|framebufferTexture)/;
/** And these on the corners that are bound. */
const ON_CORNERS = /^(draw|multiDraw|vertexAttrib|beginTransformFeedback)/;
/** And these on the buffers that are. */
const ON_BUFFERS = /^(bufferData|bufferSubData|copyBuffer)/;
const DRAWS = /^(draw(Arrays|Elements|Range)|beginTransformFeedback)/;
/** Whoever asks for something wants it to be as they left it. */
const ASKS = /^(get|is[A-Z])/;
/** What sets numbers of a program, with how many places there are before the numbers. */
const SETS_NUMBERS = /^uniform(\d(f|i|ui)v?|Matrix.*)$/;

export function leaveOutRepeats(gl: WebGL2RenderingContext) {
  const all = gl as unknown as Record<string, Call>;
  const own = <Name extends keyof WebGL2RenderingContext>(name: Name) =>
    (gl[name] as Call).bind(gl) as unknown as WebGL2RenderingContext[Name];
  const newCorners = (): Corners => ({ sources: [], areChanged: false, triangles: undefined });

  // --- Which corners. Godot lets go of them after each draw, only to take the next ones, so they are bound once they are needed.
  const bindCorners = own('bindVertexArray');
  const none = newCorners();
  const known = new WeakMap<WebGLVertexArrayObject, Corners>();
  let corners = none;
  let wantedCorners: WebGLVertexArrayObject | null = null;
  let boundCorners: WebGLVertexArrayObject | null = null;
  const settleCorners = () => {
    if (wantedCorners !== boundCorners) bindCorners((boundCorners = wantedCorners));
  };

  const [turnOn, turnOff] = [own('enableVertexAttribArray'), own('disableVertexAttribArray')];
  const settleSources = () => {
    settleCorners();
    if (!corners.areChanged) return;
    corners.areChanged = false;
    const { sources } = corners;
    for (let at = 0; at < sources.length; at++) {
      const source = sources[at];
      if (!source || source.isOn === source.isWanted) continue;
      source.isOn = source.isWanted;
      if (source.isOn) turnOn(at);
      else turnOff(at);
    }
  };

  // --- Which unit, which is only said once something is done with it
  const activate = own('activeTexture');
  let wantedUnit: number = gl.TEXTURE0;
  let activeUnit: number = gl.TEXTURE0;
  const settleUnit = () => {
    if (wantedUnit !== activeUnit) activate((activeUnit = wantedUnit));
  };

  // --- Which block of numbers, which binding it to a place also does, but only whoever writes to it needs
  const bindBuffer = own('bindBuffer');
  let wantedBlock: WebGLBuffer | null = null;
  let boundBlock: WebGLBuffer | null = null;
  const settleBlock = () => {
    if (wantedBlock !== boundBlock) bindBuffer(gl.UNIFORM_BUFFER, (boundBlock = wantedBlock));
  };

  for (const name in gl) {
    if (typeof all[name] !== 'function') continue;
    const before = all[name].bind(gl) as (...args: unknown[]) => unknown;
    const settle = ON_PICTURES.test(name)
      ? settleUnit
      : DRAWS.test(name) || name === 'getVertexAttrib'
        ? settleSources
        : ON_CORNERS.test(name)
          ? settleCorners
          : ON_BUFFERS.test(name)
            ? () => (settleCorners(), settleBlock())
            : ASKS.test(name)
              ? () => (settleUnit(), settleCorners(), settleBlock())
              : null;
    if (!settle) continue;
    all[name] = ((...args: unknown[]) => {
      settle();
      return before(...args);
    }) as Call;
  }

  gl.bindVertexArray = (next) => {
    wantedCorners = next;
    if (!next) corners = none;
    else {
      corners = known.get(next) ?? newCorners();
      known.set(next, corners);
    }
  };
  const deleteCorners = own('deleteVertexArray');
  gl.deleteVertexArray = (which) => {
    if (which && which === wantedCorners) gl.bindVertexArray(null);
    if (which && which === boundCorners) boundCorners = null;
    deleteCorners(which);
  };

  // --- Buffers
  let buffer: WebGLBuffer | null | undefined;
  gl.bindBuffer = (target, next) => {
    if (target === gl.ARRAY_BUFFER) {
      if (next === buffer) return;
      buffer = next;
    } else if (target === gl.ELEMENT_ARRAY_BUFFER) {
      if (next === corners.triangles) return;
      settleCorners();
      corners.triangles = next;
    } else if (target === gl.UNIFORM_BUFFER) return void (wantedBlock = next);
    bindBuffer(target, next);
  };
  const deleteBuffer = own('deleteBuffer');
  gl.deleteBuffer = (which) => {
    if (which) {
      // It's gone from whatever is bound right now, which therefore has to be the right one
      settleCorners();
      if (which === buffer) buffer = null;
      if (which === corners.triangles) corners.triangles = null;
      for (const source of corners.sources) if (source?.buffer === which) source.how = null;
      if (which === wantedBlock) wantedBlock = null;
      if (which === boundBlock) boundBlock = null;
      blocks.forEach((one, at) => one === which && blocks.delete(at));
    }
    deleteBuffer(which);
  };
  const blocks = new Map<number, WebGLBuffer | null>();
  const bindBase = own('bindBufferBase');
  gl.bindBufferBase = (target, at, next) => {
    if (target === gl.UNIFORM_BUFFER) {
      wantedBlock = next;
      if (blocks.get(at) === next && next) return;
      blocks.set(at, next);
      boundBlock = next;
    }
    bindBase(target, at, next);
  };
  const bindRange = own('bindBufferRange');
  gl.bindBufferRange = (target, at, next, from, size) => {
    if (target === gl.UNIFORM_BUFFER) {
      blocks.delete(at);
      wantedBlock = boundBlock = next;
    }
    bindRange(target, at, next, from, size);
  };

  // --- What the corners are made of
  const sourceAt = (at: number) =>
    (corners.sources[at] ??= { isOn: false, isWanted: false, divisor: 0, buffer: null, how: null });
  const divide = own('vertexAttribDivisor');
  const want = (at: number, isOn: boolean) => {
    const source = sourceAt(at);
    if (source.isWanted === isOn) return;
    source.isWanted = isOn;
    corners.areChanged = true;
  };
  gl.enableVertexAttribArray = (at) => want(at, true);
  gl.disableVertexAttribArray = (at) => want(at, false);
  gl.vertexAttribDivisor = (at, divisor) => {
    const source = sourceAt(at);
    if (source.divisor === divisor) return;
    source.divisor = divisor;
    divide(at, divisor);
  };
  const isFrom = (source: Source, isWhole: boolean, size: number, kind: number, stride: number, from: number) => {
    const { how } = source;
    const is =
      how &&
      source.buffer === buffer &&
      how[0] === size &&
      how[1] === kind &&
      how[2] === isWhole &&
      how[3] === stride &&
      how[4] === from;
    if (!is) {
      source.buffer = buffer ?? null;
      source.how = [size, kind, isWhole, stride, from];
    }
    return is;
  };
  const [point, pointWhole] = [own('vertexAttribPointer'), own('vertexAttribIPointer')];
  gl.vertexAttribPointer = (at, size, kind, isShare, stride, from) => {
    // Whether they are shares is part of the kind, which leaves room for that
    if (!isFrom(sourceAt(at), false, size, isShare ? -kind : kind, stride, from))
      point(at, size, kind, isShare, stride, from);
  };
  gl.vertexAttribIPointer = (at, size, kind, stride, from) => {
    if (!isFrom(sourceAt(at), true, size, kind, stride, from)) pointWhole(at, size, kind, stride, from);
  };

  // --- Pictures
  const units = new Map<number, Map<number, WebGLTexture | null>>();
  const bindPicture = own('bindTexture');
  gl.activeTexture = (unit) => void (wantedUnit = unit);
  gl.bindTexture = (target, next) => {
    let unit = units.get(wantedUnit);
    if (!unit) units.set(wantedUnit, (unit = new Map()));
    if (unit.get(target) === next) return;
    settleUnit();
    unit.set(target, next);
    bindPicture(target, next);
  };
  const deletePicture = own('deleteTexture');
  gl.deleteTexture = (which) => {
    if (which)
      for (const unit of units.values()) unit.forEach((one, target) => one === which && unit.set(target, null));
    deletePicture(which);
  };
  const ways = new WeakMap<WebGLTexture, Map<number, number>>();
  const setWay = own('texParameteri');
  gl.texParameteri = (target, about, way) => {
    const picture = units.get(wantedUnit)?.get(target);
    if (picture) {
      let its = ways.get(picture);
      if (!its) ways.set(picture, (its = new Map()));
      if (its.get(about) === way) return;
      its.set(about, way);
    }
    setWay(target, about, way);
  };

  // --- Programs and their numbers, which each of them keeps
  const use = own('useProgram');
  let program: WebGLProgram | null | undefined;
  gl.useProgram = (next) => {
    if (next === program) return;
    program = next;
    use(next);
  };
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
        before(place, ...args);
      }) as Call;
    else
      all[name] = ((place: WebGLUniformLocation | null, ...numbers: number[]) => {
        if (!place) return;
        const last = said.get(place);
        if (last?.length === numbers.length && last.every((one, i) => one === numbers[i])) return;
        said.set(place, numbers);
        before(place, ...numbers);
      }) as Call;
  }

  // --- What's on or off, and how things are drawn
  const switches = new Map<number, boolean>();
  const [enable, disable] = [own('enable'), own('disable')];
  gl.enable = (what) => {
    if (switches.get(what) === true) return;
    switches.set(what, true);
    enable(what);
  };
  gl.disable = (what) => {
    if (switches.get(what) === false) return;
    switches.set(what, false);
    disable(what);
  };
  for (const name of [
    'blendFuncSeparate',
    'blendEquation',
    'depthMask',
    'depthFunc',
    'cullFace',
    'frontFace',
    'viewport',
    'scissor',
    'colorMask',
  ] as const) {
    const before = all[name]!.bind(gl) as (...args: unknown[]) => void;
    let last: unknown[] = [];
    all[name] = ((...args: unknown[]) => {
      if (last.length === args.length && last.every((one, i) => one === args[i])) return;
      last = args;
      before(...args);
    }) as Call;
  }
  // The same, for colors and how see-through they are at once
  gl.blendFunc = (from, to) => gl.blendFuncSeparate(from, to, from, to);
  gl.blendEquationSeparate = (colors, see) => {
    if (colors !== see) throw new Error('Two ways to blend at once are not kept apart here');
    gl.blendEquation(colors);
  };
}
