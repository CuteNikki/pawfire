/** How many bytes a pixel takes, for all that isn't four. Those with three colors are kept with room for a fourth. */
const BYTES = {
  R8: 1,
  RG8: 2,
  R16F: 2,
  DEPTH_COMPONENT16: 2,
  RGBA16F: 8,
  RGB16F: 8,
  RG32F: 8,
  DEPTH32F_STENCIL8: 8,
  RGB32F: 16,
  RGBA32F: 16,
} as const satisfies Partial<Record<keyof WebGL2RenderingContext, number>>;
const USUAL = 4;
const CUBE_SIDES = 6;

/**
 * Adds up what the game keeps on the graphics card: pictures, shapes, shadows and the canvas. No browser tells, but all of
 * it goes through a few functions. The card may need some more to make room for it, and shaders aren't in there.
 */
export class CardMemory {
  private kept = 0;
  private sizes = new WeakMap<object, number>();
  private bytes: ReadonlyMap<GLenum, number>;
  /** How many samples each pixel of the canvas has, for smooth edges. */
  private samples: number;

  constructor(private gl: WebGL2RenderingContext) {
    this.bytes = new Map(Object.entries(BYTES).map(([name, size]) => [gl[name as keyof typeof BYTES], size]));
    this.samples = Math.max(1, gl.getParameter(gl.SAMPLES) as number);
    this.listen();
  }

  /** In bytes. */
  get total() {
    const { gl, samples } = this;
    // Each sample has a color and a depth, and what's shown is made from those
    const canvas = gl.drawingBufferWidth * gl.drawingBufferHeight * USUAL * (samples * 2 + 1);
    return this.kept + canvas;
  }

  private keep(what: object | null, size: number) {
    if (!what) return;
    this.forget(what);
    this.sizes.set(what, size);
    this.kept += size;
  }

  private forget(what: object | null) {
    if (!what) return;
    this.kept -= this.sizes.get(what) ?? 0;
    this.sizes.delete(what);
  }

  private listen() {
    const { gl } = this;
    const before = {
      texStorage2D: gl.texStorage2D.bind(gl),
      texStorage3D: gl.texStorage3D.bind(gl),
      renderbufferStorage: gl.renderbufferStorage.bind(gl),
      renderbufferStorageMultisample: gl.renderbufferStorageMultisample.bind(gl),
      bufferData: gl.bufferData.bind(gl) as (...all: unknown[]) => void,
      deleteTexture: gl.deleteTexture.bind(gl),
      deleteRenderbuffer: gl.deleteRenderbuffer.bind(gl),
      deleteBuffer: gl.deleteBuffer.bind(gl),
    };
    const boundTo = (binding: GLenum) => gl.getParameter(binding) as object | null;
    const textures = new Map<GLenum, GLenum>([
      [gl.TEXTURE_2D, gl.TEXTURE_BINDING_2D],
      [gl.TEXTURE_CUBE_MAP, gl.TEXTURE_BINDING_CUBE_MAP],
      [gl.TEXTURE_3D, gl.TEXTURE_BINDING_3D],
      [gl.TEXTURE_2D_ARRAY, gl.TEXTURE_BINDING_2D_ARRAY],
    ]);
    const buffers = new Map<GLenum, GLenum>([
      [gl.ARRAY_BUFFER, gl.ARRAY_BUFFER_BINDING],
      [gl.ELEMENT_ARRAY_BUFFER, gl.ELEMENT_ARRAY_BUFFER_BINDING],
      [gl.UNIFORM_BUFFER, gl.UNIFORM_BUFFER_BINDING],
      [gl.PIXEL_PACK_BUFFER, gl.PIXEL_PACK_BUFFER_BINDING],
    ]);
    const keepTexture = (
      target: GLenum,
      levels: number,
      format: GLenum,
      width: number,
      height: number,
      deep: number,
    ) => {
      const binding = textures.get(target);
      if (binding === undefined) return;
      let pixels = 0;
      for (let level = 0; level < levels; level++) {
        const deepHere = target === gl.TEXTURE_3D ? Math.max(1, deep >> level) : deep;
        pixels += Math.max(1, width >> level) * Math.max(1, height >> level) * deepHere;
      }
      this.keep(boundTo(binding), pixels * this.bytesOf(format));
    };

    Object.assign(gl, {
      texStorage2D: (target, levels, format, width, height) => {
        before.texStorage2D(target, levels, format, width, height);
        keepTexture(target, levels, format, width, height, target === gl.TEXTURE_CUBE_MAP ? CUBE_SIDES : 1);
      },
      texStorage3D: (target, levels, format, width, height, depth) => {
        before.texStorage3D(target, levels, format, width, height, depth);
        keepTexture(target, levels, format, width, height, depth);
      },
      renderbufferStorage: (target, format, width, height) => {
        before.renderbufferStorage(target, format, width, height);
        this.keep(boundTo(gl.RENDERBUFFER_BINDING), width * height * this.bytesOf(format));
      },
      renderbufferStorageMultisample: (target, samples, format, width, height) => {
        before.renderbufferStorageMultisample(target, samples, format, width, height);
        this.keep(boundTo(gl.RENDERBUFFER_BINDING), width * height * Math.max(1, samples) * this.bytesOf(format));
      },
      bufferData: (...all: unknown[]) => {
        before.bufferData(...all);
        const [target, data] = all;
        const binding = buffers.get(target as GLenum);
        const size = typeof data === 'number' ? data : (data as ArrayBufferView | null)?.byteLength;
        if (binding !== undefined && size) this.keep(boundTo(binding), size);
      },
      deleteTexture: (texture) => {
        this.forget(texture);
        before.deleteTexture(texture);
      },
      deleteRenderbuffer: (buffer) => {
        this.forget(buffer);
        before.deleteRenderbuffer(buffer);
      },
      deleteBuffer: (buffer) => {
        this.forget(buffer);
        before.deleteBuffer(buffer);
      },
    } satisfies Partial<WebGL2RenderingContext>);
  }

  private bytesOf(format: GLenum) {
    return this.bytes.get(format) ?? USUAL;
  }
}
