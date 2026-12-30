// How fast the device itself is, from second to second, whatever the game does: for finding out why some get slower along the way.
// pulse.gd runs this in the page as it is, once.
(() => {
  // The same work for the game's own thread and for another one, in millions of steps a second. Browsers may only tell whole
  // milliseconds, so it begins and ends with a new one.
  const WORK = `
    const STEPS = 2000;
    let kept = 1;
    function edge() {
      const before = performance.now();
      let now = before;
      while (now === before) now = performance.now();
      return now;
    }
    function rate(least, work) {
      const from = edge();
      let times = 0;
      let now = from;
      do {
        work();
        times++;
        now = performance.now();
      } while (now < from + least);
      return times / (now - from);
    }
    function count() {
      for (let i = 0; i < STEPS; i++) kept = Math.sqrt(kept * 1.0001 + i) % 1000;
    }
    const speed = (least) => (rate(least, count) * STEPS) / 1000;
  `;
  const { speed, rate } = new Function(`${WORK}; return { speed, rate };`)();

  // The other thread: how fast it is, how fast it copies memory in GB a second, and how much later than it should be its clock comes
  const OTHER = `${WORK}
    const EVERY = 1000;
    const LONG = 6;
    const MANY = 1 << 20;
    const [from, to] = [new Float64Array(MANY), new Float64Array(MANY)];
    let due = performance.now() + EVERY;
    let isBusy = false;
    let isOver = false;
    function look() {
      const late = performance.now() - due;
      const copies = rate(LONG, () => to.set(from));
      postMessage({ other: speed(LONG), copy: (copies * MANY * 8) / 1e6, late });
      due = performance.now() + EVERY;
      setTimeout(look, EVERY);
    }
    // Never rests, but hears when it may
    const heard = new MessageChannel();
    heard.port1.onmessage = () => {
      if (!isBusy) return;
      speed(20);
      heard.port2.postMessage(0);
    };
    onmessage = ({ data }) => {
      if (data === isBusy) return;
      isBusy = data;
      if (isBusy) heard.port2.postMessage(0);
    };
    setTimeout(look, EVERY);
  `;

  const canvas = document.querySelector('canvas');
  const gl = canvas.getContext('webgl2');
  let latest = {};
  const events = [];
  const say = (what) => events.push(what);
  let worker = null;
  try {
    const url = URL.createObjectURL(new Blob([OTHER], { type: 'text/javascript' }));
    worker = new Worker(url);
    worker.onmessage = ({ data }) => (latest = data);
    worker.onerror = ({ message }) => say(`the second thread failed: ${message}`);
    URL.revokeObjectURL(url);
  } catch (error) {
    say(`no second thread: ${error}`);
  }

  // How much later than the browser meant to each picture is begun with
  let frames = 0;
  let waited = 0;
  let asked = 0;
  let more = null;
  function frame(meant) {
    more?.();
    frames++;
    waited += Math.max(0, performance.now() - meant);
    asked = requestAnimationFrame(frame);
  }
  asked = requestAnimationFrame(frame);

  // Those from before are nothing that happened meanwhile
  window.pawfireShaders?.late();

  // What else happens to the page
  const stops = [];
  const listen = (on, type, words) => {
    const hear = () => say(typeof words === 'string' ? words : words());
    on.addEventListener(type, hear);
    stops.push(() => on.removeEventListener(type, hear));
  };
  listen(document, 'visibilitychange', () => `the page is ${document.visibilityState}`);
  listen(window, 'blur', 'someone went to another window or bar');
  listen(window, 'focus', 'someone came back to the page');
  listen(window, 'resize', () => `the page is ${innerWidth}x${innerHeight} now`);
  listen(window, 'online', 'the network is back');
  listen(window, 'offline', 'the network is gone');
  listen(canvas, 'webglcontextlost', 'the graphics card took everything back');
  listen(window, 'pointerdown', 'the screen was touched');
  // The browser takes a moment for that, and the screen may go dark if it ends
  let awake = null;
  function lookAwake() {
    if (awake || !window.pawfireAwake) return;
    awake = window.pawfireAwake;
    listen(awake, 'release', 'the screen may turn off again');
  }

  // Only some browsers tell, none of them Safari
  let battery = null;
  navigator.getBattery?.().then(
    (found) => {
      battery = found;
      listen(found, 'chargingchange', () => (found.charging ? 'it was plugged in' : 'it was unplugged'));
    },
    () => {},
  );
  let pressure = '';
  let presses = null;
  try {
    presses = new PressureObserver((found) => (pressure = found.at(-1).state));
    presses.observe('cpu', { sampleInterval: 1000 }).catch(() => {});
  } catch {
    // Then nobody knows
  }

  // A small picture of its own that is always the same, for how fast the graphics card and the way to it are
  const small = document.createElement('canvas');
  small.width = small.height = 256;
  const own = small.getContext('webgl2', { antialias: false });
  const THINGS = 300;
  let draw = null;
  if (own) {
    const program = own.createProgram();
    for (const [kind, text] of [
      [
        own.VERTEX_SHADER,
        'uniform vec4 a; uniform vec4 b; void main() { vec2 p = vec2(gl_VertexID & 1, gl_VertexID >> 1); gl_Position = vec4(p * b.xy + a.xy, 0, 1); }',
      ],
      [
        own.FRAGMENT_SHADER,
        'precision highp float; uniform vec4 b; out vec4 c; void main() { c = vec4(fract(sin(gl_FragCoord.x * b.z) * 43758.5), b.w, 0.5, 1); }',
      ],
    ]) {
      const shader = own.createShader(kind);
      own.shaderSource(shader, `#version 300 es\n${text}`);
      own.compileShader(shader);
      own.attachShader(program, shader);
    }
    own.linkProgram(program);
    own.useProgram(program);
    const [a, b] = ['a', 'b'].map((name) => own.getUniformLocation(program, name));
    const pixel = new Uint8Array(4);
    draw = () => {
      for (let i = 0; i < THINGS; i++) {
        own.uniform4f(a, (i % 20) / 10 - 1, i / 150 - 1, 0, 0);
        own.uniform4f(b, 0.4, 0.4, i, i / THINGS);
        own.drawArrays(own.TRIANGLE_STRIP, 0, 4);
      }
      // Only there once all of it is drawn
      own.readPixels(0, 0, 1, 1, own.RGBA, own.UNSIGNED_BYTE, pixel);
    };
    draw();
  }

  // And one that is almost only arithmetic for the graphics card, all in a single call: how fast its chip runs, which phones turn
  // down without a word. As much of it as takes this one at least so long, in ms, but never more than a slow one can bear.
  const CARD_LEAST = 3;
  const CARD_MOST = 1 << 15;
  let rounds = 16;
  let work = null;
  const sum = document.createElement('canvas');
  sum.width = sum.height = 256;
  const chip = sum.getContext('webgl2', { antialias: false, powerPreference: 'high-performance' });
  if (chip) {
    const program = chip.createProgram();
    for (const [kind, text] of [
      [
        chip.VERTEX_SHADER,
        'void main() { gl_Position = vec4(vec2(gl_VertexID & 1, gl_VertexID >> 1) * 4.0 - 1.0, 0, 1); }',
      ],
      [
        chip.FRAGMENT_SHADER,
        'precision highp float; uniform int rounds; out vec4 c; void main() { vec4 a = gl_FragCoord.xyxy * 0.001; for (int i = 0; i < rounds; i++) a = a * a.yzwx * 0.5 + 0.3; c = a; }',
      ],
    ]) {
      const shader = chip.createShader(kind);
      chip.shaderSource(shader, `#version 300 es\n${text}`);
      chip.compileShader(shader);
      chip.attachShader(program, shader);
    }
    chip.linkProgram(program);
    chip.useProgram(program);
    const told = chip.getUniformLocation(program, 'rounds');
    const pixel = new Uint8Array(4);
    work = () => {
      chip.uniform1i(told, rounds);
      chip.drawArrays(chip.TRIANGLES, 0, 3);
      chip.readPixels(0, 0, 1, 1, chip.RGBA, chip.UNSIGNED_BYTE, pixel);
    };
    work();
    while (rounds < CARD_MOST && 1 / rate(4, work) < CARD_LEAST) rounds *= 2;
  }
  // The same amount again with every picture, without waiting for it: some chips run slowly when they have little to do
  const keep = () => {
    chip.uniform1i(chip.getUniformLocation(chip.getParameter(chip.CURRENT_PROGRAM), 'rounds'), rounds);
    chip.drawArrays(chip.TRIANGLES, 0, 3);
    chip.flush();
  };
  // Until the browser has made all of this as fast as it can, it would seem to get faster
  speed(60);

  // With these left out, what a frame takes is all but what's drawn
  const DRAWS = ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced', 'drawRangeElements'];
  let left = null;

  window.pawfirePulse = {
    main: () => speed(3),
    // How long it takes to get an answer from where the pictures are made, and until everything asked for before is drawn, in ms
    asks() {
      const behind = performance.now();
      gl.finish();
      const until = performance.now();
      return JSON.stringify({ asks: 1 / rate(3, () => gl.getError()), behind: until - behind });
    },
    // In thousand million rounds a second, once the game's own pictures are out of the way
    card() {
      if (!work) return 0;
      gl.finish();
      return (rate(8, work) * rounds * sum.width * sum.height) / 1e6;
    },
    picture: () => (draw ? 1 / rate(12, draw) : 0),
    keepBusy: (on) => worker?.postMessage(on),
    canKeepCardBusy: () => Boolean(chip),
    keepCardBusy: (on) => (more = on && chip ? keep : null),
    leaveOutDraws(on) {
      if (on && !left) {
        left = DRAWS.map((name) => [name, Object.getOwnPropertyDescriptor(gl, name)]);
        for (const name of DRAWS) gl[name] = () => {};
      } else if (!on && left) {
        for (const [name, before] of left) {
          if (before) Object.defineProperty(gl, name, before);
          else delete gl[name];
        }
        left = null;
      }
    },
    // What came since the last time
    news() {
      lookAwake();
      for (const name of window.pawfireShaders?.late() ?? []) say(`a shader was only made now: ${name}`);
      const found = {
        ...latest,
        waits: frames ? waited / frames : 0,
        frames,
        events: events.splice(0),
        pressure,
        battery: battery?.level ?? -1,
      };
      frames = waited = 0;
      return JSON.stringify(found);
    },
    about() {
      let least = Infinity;
      for (let i = 0, last = performance.now(); i < 5; i++) {
        let now = last;
        while (now === last) now = performance.now();
        least = Math.min(least, now - last);
        last = now;
      }
      return JSON.stringify({
        clock: Math.round(least * 1000) / 1000,
        isolated: crossOriginIsolated,
        awake: Boolean(awake && !awake.released),
        installed: matchMedia('(display-mode: standalone)').matches || navigator.standalone === true,
        network: navigator.connection?.effectiveType ?? '',
        saves: navigator.connection?.saveData ?? false,
        charging: battery ? battery.charging : null,
        battery: battery?.level ?? -1,
        bright: matchMedia('(dynamic-range: high)').matches,
        still: matchMedia('(prefers-reduced-motion: reduce)').matches,
        pages: history.length,
        open: Math.round(performance.now() / 1000),
        largest: gl.getParameter(gl.MAX_TEXTURE_SIZE),
        smooth: gl.getContextAttributes()?.antialias ?? false,
      });
    },
    stop() {
      this.leaveOutDraws(false);
      more = null;
      cancelAnimationFrame(asked);
      worker?.terminate();
      presses?.disconnect();
      for (const stop of stops) stop();
      for (const one of [own, chip]) one?.getExtension('WEBGL_lose_context')?.loseContext();
      delete window.pawfirePulse;
    },
  };
})();
