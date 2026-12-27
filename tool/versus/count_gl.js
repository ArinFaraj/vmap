// Counts what a page or a worker asks of WebGL, and the bytes it holds.
// Added to every page and worker measured by tool/versus.sh.
(() => {
  if (typeof WebGL2RenderingContext === 'undefined' || self.glCounts) return;
  const gl = WebGL2RenderingContext.prototype;
  const counts = {draws: 0, indices: 0, uniforms: 0, bytes: 0};
  const held = {buffers: new Map(), textures: new Map()};
  const unknown = new Set(), contexts = new Set(), ids = new WeakMap();
  const names = new Map();
  let lastId = 0;
  const freed = new FinalizationRegistry(([kind, id]) => {
    held[kind].delete(id);
    names.delete(id);
  });
  const hold = (kind, object, bytes, level = '', name = '') => {
    if (!object) return;
    if (!ids.has(object)) {
      ids.set(object, ++lastId);
      freed.register(object, [kind, lastId]);
    }
    const id = ids.get(object);
    if (!held[kind].has(id)) held[kind].set(id, new Map());
    held[kind].get(id).set(level, bytes);
    if (name) names.set(id, name);
  };
  const before = (name, run) => {
    const real = gl[name];
    gl[name] = function (...args) {
      run.call(this, args);
      return real.apply(this, args);
    };
  };

  const texel = {
    [gl.R8]: 1, [gl.RED]: 1, [gl.ALPHA]: 1, [gl.LUMINANCE]: 1,
    [gl.RG8]: 2, [gl.LUMINANCE_ALPHA]: 2, [gl.R16F]: 2, [gl.RGB565]: 2,
    [gl.RGBA4]: 2, [gl.DEPTH_COMPONENT16]: 2,
    [gl.RGB]: 4, [gl.RGB8]: 4, [gl.RGBA]: 4, [gl.RGBA8]: 4,
    [gl.SRGB8_ALPHA8]: 4, [gl.RG16F]: 4, [gl.R32F]: 4,
    [gl.R11F_G11F_B10F]: 4, [gl.RGB10_A2]: 4, [gl.DEPTH_COMPONENT24]: 4,
    [gl.DEPTH_COMPONENT32F]: 4, [gl.DEPTH24_STENCIL8]: 4,
    [gl.DEPTH_STENCIL]: 4, [gl.STENCIL_INDEX8]: 1,
    [gl.RGBA16F]: 8, [gl.DEPTH32F_STENCIL8]: 8, [gl.RGBA32F]: 16,
  };
  const nameOf = {};
  for (const name of ['R8', 'RED', 'RG8', 'RGB8', 'RGBA', 'RGBA8', 'RGBA16F',
    'R32F', 'RGBA32F', 'DEPTH_COMPONENT16', 'DEPTH_COMPONENT24',
    'DEPTH24_STENCIL8', 'DEPTH_STENCIL', 'DEPTH32F_STENCIL8', 'STENCIL_INDEX8']) {
    nameOf[gl[name]] = name;
  }
  const label = (format, width, height, depth = 1) =>
    `${width}x${height}${depth > 1 ? `x${depth}` : ''} ${nameOf[format] ?? format}`;
  const size = (format, width, height) => {
    if (!(format in texel)) unknown.add(format);
    return (texel[format] ?? 4) * width * height;
  };
  const bindings = {
    [gl.TEXTURE_2D]: gl.TEXTURE_BINDING_2D,
    [gl.TEXTURE_CUBE_MAP]: gl.TEXTURE_BINDING_CUBE_MAP,
    [gl.TEXTURE_2D_ARRAY]: gl.TEXTURE_BINDING_2D_ARRAY,
    [gl.TEXTURE_3D]: gl.TEXTURE_BINDING_3D,
  };
  const texture = (context, target) => context.getParameter(
    bindings[target] ?? gl.TEXTURE_BINDING_CUBE_MAP);
  const image = (context, target, level, format, width, height, depth = 1) =>
    hold('textures', texture(context, target),
      size(format, width, height) * depth, `${target}/${level}`,
      level === 0 ? label(format, width, height, depth) : '');

  for (const name of ['drawArrays', 'drawElements', 'drawArraysInstanced',
    'drawElementsInstanced', 'drawRangeElements']) {
    before(name, (args) => {
      counts.draws++;
      const count = {drawArrays: 2, drawArraysInstanced: 2, drawRangeElements: 3}[name] ?? 1;
      const copies = {drawArraysInstanced: 3, drawElementsInstanced: 4}[name];
      counts.indices += args[count] * (copies ? args[copies] : 1);
    });
  }
  for (const name of Object.getOwnPropertyNames(gl)) {
    const kind = /^uniform(?:Matrix)?(\d).*?(v?)$/.exec(name);
    if (!kind) continue;
    before(name, (args) => {
      counts.uniforms++;
      const at = args.findIndex((arg) => arg?.length !== undefined);
      counts.bytes += 4 * (kind[2]
        ? args[at + 2] || args[at].length - (args[at + 1] ?? 0)
        : Number(kind[1]));
    });
  }
  for (const name of ['bindBufferBase', 'bindBufferRange']) {
    before(name, () => counts.uniforms++);
  }
  before('bufferData', function ([target, data, , from = 0, length = 0]) {
    const bytes = data === null ? 0 : typeof data === 'number' ? data
      : (length ? length * (data.BYTES_PER_ELEMENT ?? 1)
        : data.byteLength - from * (data.BYTES_PER_ELEMENT ?? 1));
    if (typeof data !== 'number') counts.bytes += bytes;
    const binding = {
      [gl.ARRAY_BUFFER]: gl.ARRAY_BUFFER_BINDING,
      [gl.ELEMENT_ARRAY_BUFFER]: gl.ELEMENT_ARRAY_BUFFER_BINDING,
      [gl.UNIFORM_BUFFER]: gl.UNIFORM_BUFFER_BINDING,
      [gl.COPY_READ_BUFFER]: gl.COPY_READ_BUFFER_BINDING,
      [gl.COPY_WRITE_BUFFER]: gl.COPY_WRITE_BUFFER_BINDING,
      [gl.PIXEL_PACK_BUFFER]: gl.PIXEL_PACK_BUFFER_BINDING,
      [gl.PIXEL_UNPACK_BUFFER]: gl.PIXEL_UNPACK_BUFFER_BINDING,
    }[target];
    if (!binding) unknown.add(target);
    else hold('buffers', this.getParameter(binding), bytes);
  });
  before('bufferSubData', ([, , data, from = 0, length = 0]) => {
    const unit = data.BYTES_PER_ELEMENT ?? 1;
    counts.bytes += length ? length * unit : data.byteLength - from * unit;
  });
  before('texStorage2D', function ([target, levels, format, width, height]) {
    const faces = target === gl.TEXTURE_CUBE_MAP ? 6 : 1;
    for (let i = 0; i < levels; i++) {
      image(this, target, i, format, Math.max(1, width >> i),
        Math.max(1, height >> i), faces);
    }
  });
  before('texStorage3D', function ([target, levels, format, width, height, depth]) {
    for (let i = 0; i < levels; i++) {
      image(this, target, i, format, Math.max(1, width >> i),
        Math.max(1, height >> i), depth);
    }
  });
  before('texImage2D', function (args) {
    const [target, level, format] = args;
    const source = args.at(-1);
    const [width, height] = args.length > 6 ? [args[3], args[4]]
      : [source.videoWidth ?? source.width, source.videoHeight ?? source.height];
    image(this, target, level, format, width, height);
    if (source) counts.bytes += size(format, width, height);
  });
  before('texSubImage2D', (args) => {
    const source = args.at(-1);
    const [format, width, height] = args.length > 7
      ? [args[6], args[4], args[5]] : [args[4], source.width, source.height];
    counts.bytes += size(format, width, height);
  });
  before('generateMipmap', function ([target]) {
    const levels = held.textures.get(ids.get(texture(this, target)));
    if (!levels || levels.size > 1) return;
    levels.set('mipmaps', [...levels.values()][0] / 3);
  });
  const renderbuffer = (context, format, width, height, samples) =>
    hold('textures', context.getParameter(gl.RENDERBUFFER_BINDING),
      size(format, width, height) * Math.max(1, samples), '',
      label(format, width, height, samples));
  before('renderbufferStorage', function ([, format, width, height]) {
    renderbuffer(this, format, width, height, 1);
  });
  before('renderbufferStorageMultisample', function ([, samples, format, width, height]) {
    renderbuffer(this, format, width, height, samples);
  });
  for (const [name, kind] of [['deleteBuffer', 'buffers'],
    ['deleteTexture', 'textures'], ['deleteRenderbuffer', 'textures']]) {
    before(name, ([object]) => {
      if (object) held[kind].delete(ids.get(object));
    });
  }
  for (const canvas of [self.HTMLCanvasElement, self.OffscreenCanvas]) {
    if (!canvas) continue;
    const real = canvas.prototype.getContext;
    canvas.prototype.getContext = function (...args) {
      const context = real.apply(this, args);
      if (context instanceof WebGL2RenderingContext) contexts.add(context);
      return context;
    };
  }

  const sum = (kind) => {
    let total = 0;
    for (const levels of held[kind].values()) {
      for (const bytes of levels.values()) total += bytes;
    }
    return total;
  };
  // The bytes and number of textures alike in size and format.
  const kinds = () => {
    const all = {};
    for (const [id, levels] of held.textures) {
      const one = all[names.get(id) ?? 'other'] ??= {count: 0, bytes: 0};
      one.count++;
      for (const bytes of levels.values()) one.bytes += bytes;
    }
    return all;
  };
  self.glCounts = {
    reset: () => Object.keys(counts).forEach((key) => counts[key] = 0),
    read: () => {
      let canvases = 0;
      const textures = kinds();
      for (const context of contexts) {
        const {depth, stencil, antialias} = context.getContextAttributes() ?? {};
        const {drawingBufferWidth: width, drawingBufferHeight: height} = context;
        const bytes = width * height * (4 + (depth || stencil ? 4 : 0)) *
          (antialias ? context.getParameter(gl.SAMPLES) : 1);
        canvases += bytes;
        const one = textures[`${width}x${height} canvas`] ??= {count: 0, bytes: 0};
        one.count++;
        one.bytes += bytes;
      }
      return {
        ...counts, bufferBytes: sum('buffers'),
        textureBytes: sum('textures') + canvases, contexts: contexts.size, textures,
        unknown: [...unknown],
      };
    },
  };
})();
