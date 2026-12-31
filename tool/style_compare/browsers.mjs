// Opens bench/lib/browsers.dart in each browser, scene by scene, and fails on
// an error of the page, a map that never comes to rest, a picture far from
// Chrome's, or a gesture, a tap, a lost WebGL context or a reopened map that
// does not do what it does there.
//
//     node browsers.mjs <server> <out dir> <browser,browser> [scene,scene]
//
// PART=2/4 opens the second of four parts of the scenes, for as many machines.
//
// Chrome is driven through puppeteer and the others through WebDriver:
// firefox by geckodriver, webkit by WebKitGTK's WebKitWebDriver, safari by
// macOS's safaridriver. FIREFOX, GECKODRIVER, WEBKIT, WEBKITDRIVER and CHROME
// name other files.
import {spawn} from 'node:child_process';
import {createServer} from 'node:net';
import {existsSync, mkdirSync, writeFileSync} from 'node:fs';
import puppeteer from 'puppeteer-core';

const [server, out, names, only = ''] = process.argv.slice(2);
const width = 900, height = 600;
mkdirSync(out, {recursive: true});
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const found = (...paths) => paths.find((path) => path && existsSync(path));

const chromeFile = process.env.CHROME || found(
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  '/usr/bin/google-chrome', '/usr/bin/google-chrome-stable');

// How much of a picture may be nowhere near Chrome's. Text is drawn by each
// browser's own canvas and the odd label stands elsewhere.
const most = 0.03;

// `takes` is about how many seconds, 6 when not said.
const scenes = [
  {name: 'flat'}, {name: 'flat', night: 1},
  // Kurdish names, whose letters come in a font fetched once they are met.
  {name: 'flat', as: 'late-font', at: '35.5613,45.4302,15,0,0'},
  {name: 'tilted'}, {name: 'tilted', night: 1},
  {name: 'hills'}, {name: 'hills', night: 1},
  {name: 'above'}, {name: 'above', night: 1},
  {name: 'globe'}, {name: 'globe', night: 1},
  // Chinese and Hindi names, drawn with the browser's own fonts.
  {name: 'flat', as: 'scripts', at: '27.5,84,4,0,0'}, {name: 'globe', as: 'globe-scripts', at: '30,95,2.6,0,0'},
  {name: 'above', as: 'globe-hills', at: '45.5,8.5,5.4,60,0'},
  {name: 'flat', as: 'globe-edge', at: '35.2,45.5,5.5,60,0', night: 1},
  {name: 'flat', as: 'globe-edge-day', at: '35.2,45.5,5.9,70,0'},
  {name: 'flat', as: 'flat-sky', at: '35.2,45.5,6.8,75,0'},
  {name: 'hills', as: 'globe-edge-hills', at: '45.5,8.5,5.9,65,0'},
  {name: 'box'}, {name: 'moving'}, {name: 'models'},
  {name: 'data', act: tapsData, takes: 14}, {name: 'controls', act: turnsNorth},
  {name: 'two'},
  {name: 'play', act: plays, takes: 36},
  {name: 'flat', as: 'gestures', act: gestures, takes: 26},
  {name: 'tilted', as: 'troubled', act: troubles, takes: 33}, {name: 'hills', as: 'hills-troubled', act: troubles, takes: 33},
  {name: 'tilted', as: 'lost', act: losesContext, takes: 16},
  {name: 'tilted', as: 'reopened', act: reopens, takes: 49},
  {name: 'above', as: 'pictures-lost', lose: 1, act: losesPictures, only: 'chrome'},
];

// What Flutter's own renderer in Chrome says now and then: of a page's element
// that went while its frame was drawn, and in about one start in 25, on a worker
// it has not made yet. The map draws all the same.
const harmless = /^warn: Cannot render platform views|'postMessage'\) at \S+\/skwasm\.js/;

// ---- browsers

async function chrome() {
  const browser = await puppeteer.launch({
    executablePath: chromeFile,
    headless: true,
    args: ['--ignore-gpu-blocklist', '--enable-unsafe-swiftshader', '--touch-events=enabled',
      ...(process.env.CHROME_ARGS?.split(' ') ?? []),
      ...(process.getuid?.() === 0 ? ['--no-sandbox'] : [])],
    defaultViewport: {width, height, deviceScaleFactor: 1},
  });
  let page;
  return {
    async open(url) {
      await page?.close();
      page = await browser.newPage();
      await page.goto(url);
    },
    run: (script) => page.evaluate(script),
    picture: () => page.screenshot(),
    async mouse(steps) {
      for (const s of steps) {
        if (s.to) await page.mouse.move(...s.to);
        if (s.down) await page.mouse.down();
        if (s.up) await page.mouse.up();
        if (s.wait) await wait(s.wait);
      }
    },
    async wheel(x, y, deltaY) {
      await page.mouse.move(x, y);
      await page.mouse.wheel({deltaY});
    },
    async touch(fingers) {
      const client = await page.createCDPSession();
      const at = (i) => fingers.map((f, id) => ({x: f[i][0], y: f[i][1], id}));
      await client.send('Input.dispatchTouchEvent', {type: 'touchStart', touchPoints: at(0)});
      for (let i = 1; i < fingers[0].length; i++) {
        await wait(16);
        await client.send('Input.dispatchTouchEvent', {type: 'touchMove', touchPoints: at(i)});
      }
      await client.send('Input.dispatchTouchEvent', {type: 'touchEnd', touchPoints: []});
    },
    close: () => browser.close(),
  };
}

// Fingers and a trackpad's pinch for a browser whose driver has none, and the
// wheel for WebKitGTK's, which turns it back when it is let go, and Safari's,
// which turned nothing: events made in the page, which try the map's side of it and not the browser's.
const madeWheel = (b) => (x, y, deltaY) => b.run(`document.elementFromPoint(${x}, ${y})
  .dispatchEvent(new WheelEvent('wheel', {deltaY: ${deltaY}, clientX: ${x}, clientY: ${y},
    bubbles: true, cancelable: true, composed: true}))`);
const madeTouch = (b) => async (fingers) => {
  const event = (type, i, [x, y]) => `document.elementFromPoint(${x}, ${y}).dispatchEvent(
    new PointerEvent('${type}', {pointerId: ${50 + i}, pointerType: 'touch', isPrimary: ${i === 0},
      clientX: ${x}, clientY: ${y}, button: ${type === 'pointermove' ? -1 : 0},
      buttons: ${type === 'pointerup' ? 0 : 1}, bubbles: true, cancelable: true, composed: true}))`;
  const all = (type, step) => b.run(`[${fingers.map((f, i) => event(type, i, f.at(step)))}].length`);
  await all('pointerdown', 0);
  for (let i = 1; i < fingers[0].length; i++) await all('pointermove', i);
  await all('pointerup', -1);
};
const madePinch = (b) => async (x, y, scale) => {
  const event = (type, to) => `document.elementFromPoint(${x}, ${y}).dispatchEvent(Object.assign(
    new Event('${type}', {bubbles: true, cancelable: true}), {clientX: ${x}, clientY: ${y}, scale: ${to}}))`;
  await b.run(event('gesturestart', 1));
  for (let i = 1; i <= 10; i++) await b.run(event('gesturechange', scale ** (i / 10)));
  await b.run(event('gestureend', scale));
};

// One the system has free. Those it hands out are far above the ports `fetch`
// refuses, such as 5060 and 6000.
const freePort = () => new Promise((done, failed) => {
  const server = createServer().once('error', failed).listen(0, '127.0.0.1', () => {
    const {port} = server.address();
    server.close(() => done(port));
  });
});

async function webDriver(command, args, capabilities, make = {}) {
  const port = await freePort();
  const driver = spawn(command, args(port), {stdio: 'ignore'});
  const base = `http://127.0.0.1:${port}`;
  const call = async (method, path, body) => {
    const response = await fetch(base + path, {
      method, body: body && JSON.stringify(body),
      headers: {'Content-Type': 'application/json'},
    });
    const {value} = await response.json();
    if (!response.ok) throw new Error(`${path}: ${value?.error}: ${value?.message}`.slice(0, 600));
    return value;
  };
  for (let i = 0; ; i++) {
    try {
      await call('GET', '/status');
      break;
    } catch (e) {
      if (i > 50) throw new Error(`${command} does not answer: ${e.cause?.message ?? e.message}`);
      await wait(200);
    }
  }
  const {sessionId, capabilities: got} = await call('POST', '/session',
    {capabilities: {alwaysMatch: capabilities}});
  const session = `/session/${sessionId}`;
  await call('POST', `${session}/timeouts`, {script: 60000, pageLoad: 120000});
  const run = (script) => call('POST', `${session}/execute/sync`,
    {script: `return (${script});`, args: []});
  const act = async (actions) => {
    await call('POST', `${session}/actions`, {actions});
    await call('DELETE', `${session}/actions`);
  };
  const move = ([x, y], duration = 0) =>
    ({type: 'pointerMove', duration, x: Math.round(x), y: Math.round(y)});
  return {
    version: `${got.browserName} ${got.browserVersion}`,
    // The window gets its size before the page is opened: a page still being
    // told of it can rest, and have its picture taken, at the size before.
    async open(url) {
      for (let i = 0; ; i++) {
        const [w, h] = await run('[innerWidth, innerHeight]');
        if (w === width && h === height) break;
        if (i === 50) throw new Error(`the window stays ${w} by ${h}`);
        if (i % 10 === 0) {
          const rect = await call('GET', `${session}/window/rect`);
          await call('POST', `${session}/window/rect`,
            {width: rect.width + width - w, height: rect.height + height - h});
        }
        await wait(100);
      }
      await call('POST', `${session}/url`, {url});
    },
    run,
    picture: async () => Buffer.from(await call('GET', `${session}/screenshot`), 'base64'),
    mouse: (steps) => act([{
      type: 'pointer', id: 'mouse', parameters: {pointerType: 'mouse'},
      actions: steps.flatMap((s) => [
        ...s.to ? [move(s.to, 16)] : [],
        ...s.down ? [{type: 'pointerDown', button: 0}] : [],
        ...s.up ? [{type: 'pointerUp', button: 0}] : [],
        ...s.wait ? [{type: 'pause', duration: s.wait}] : [],
      ]),
    }]),
    wheel: (x, y, deltaY) => act([{
      type: 'wheel', id: 'wheel',
      actions: [{type: 'scroll', x, y, deltaX: 0, deltaY, duration: 0}],
    }]),
    touch: (fingers) => act(fingers.map((path, i) => ({
      type: 'pointer', id: `finger${i}`, parameters: {pointerType: 'touch'},
      actions: [move(path[0]), {type: 'pointerDown', button: 0},
        ...path.slice(1).map((to) => move(to, 16)), {type: 'pointerUp', button: 0}],
    }))),
    async close() {
      await call('DELETE', session).catch(() => {});
      driver.kill();
    },
    ...Object.fromEntries(Object.entries(make).map(([kind, by]) => [kind, by({run})])),
  };
}

const browsers = {
  chrome,
  firefox: () => webDriver(process.env.GECKODRIVER || 'geckodriver',
    (port) => ['--port', `${port}`], {
      'moz:firefoxOptions': {
        ...process.env.FIREFOX ? {binary: process.env.FIREFOX} : {},
        prefs: {
          'webgl.force-enabled': true,
          'gfx.x11-egl.force-enabled': true,
          'dom.w3c_touch_events.enabled': 1,
        },
      },
    }),
  webkit: () => webDriver(process.env.WEBKITDRIVER || 'WebKitWebDriver',
    (port) => [`--port=${port}`], {
      'webkitgtk:browserOptions': {
        binary: found(process.env.WEBKIT,
          '/usr/lib/x86_64-linux-gnu/webkit2gtk-4.1/MiniBrowser'),
        args: ['--automation'],
      },
    }, {touch: madeTouch, pinch: madePinch, wheel: madeWheel}),
  safari: () => webDriver('safaridriver', (port) => ['-p', `${port}`], {browserName: 'safari'},
    {touch: madeTouch, pinch: madePinch, wheel: madeWheel}),
};

// ---- what is done in a scene

const state = async (b) => JSON.parse(await b.run('window.vmapAsk ? vmapAsk("state") : "{}"'));

async function rests(b, after = 0) {
  const end = Date.now() + 90000;
  let still = 0, frames;
  for (;;) {
    const s = await state(b);
    const quiet = s.idles > after && !s.busy && s.loading === 0 && s.frames === frames;
    still = quiet ? still + 1 : 0;
    frames = s.frames;
    if (still === 3) return s;
    if (Date.now() > end) throw new Error(`not at rest after 90 s: ${JSON.stringify(s).slice(0, 700)}`);
    await wait(150);
  }
}

const middle = [width / 2, height / 2];
const check = (right, what) => { if (!right) throw new Error(what); };
const path = (from, to, steps = 12) => Array.from({length: steps + 1}, (_, i) =>
  [0, 1].map((c) => from[c] + (to[c] - from[c]) * i / steps));

// Does something and tells how the camera changed once the map rests.
async function moved(b, act) {
  const before = (await rests(b)).camera;
  await act();
  await wait(400);
  const after = (await rests(b)).camera;
  return {before, after, zoomed: after[2] - before[2],
    east: after[1] - before[1], north: after[0] - before[0],
    tilted: after[3] - before[3], turned: after[4] - before[4]};
}

async function gestures(b, say) {
  const [x, y] = middle;
  const did = {};
  const attempt = async (name, act, right) => {
    try {
      const change = await moved(b, act);
      did[name] = [change.zoomed, change.east, change.north].map((v) => +v.toFixed(4));
      if (!right(change)) say(`${name} moved the camera from ${change.before} to ${change.after}`);
    } catch (e) {
      say(`${name}: ${e.message}`);
    }
  };
  await attempt('drag', () => b.mouse([{to: [x, y], down: 1},
    ...path([x, y], [x - 200, y]).map((to) => ({to})), {wait: 300, up: 1}]),
  (c) => c.east > 0.005 && Math.abs(c.zoomed) < 0.01);
  await attempt('wheel in', () => b.wheel(x, y, -300), (c) => c.zoomed > 0.3);
  await attempt('wheel out', () => b.wheel(x, y, 300), (c) => c.zoomed < -0.3);
  await attempt('double click', () => b.mouse([{to: [x, y], down: 1}, {up: 1}, {wait: 60},
    {down: 1}, {up: 1}]), (c) => c.zoomed > 0.5);
  await attempt('one finger', () => b.touch([path([x, y], [x + 200, y])]),
    (c) => c.east < -0.002 && Math.abs(c.zoomed) < 0.01);
  await attempt('pinch', () => b.touch([path([x - 40, y], [x - 160, y]), path([x + 40, y], [x + 160, y])]),
    (c) => c.zoomed > 1);
  await attempt('two fingers up', () => b.touch([path([x - 60, y + 80], [x - 60, y - 60]),
    path([x + 60, y + 80], [x + 60, y - 60])]), (c) => c.tilted > 10);
  if (b.pinch) await attempt('trackpad pinch', () => b.pinch(x, y, 2), (c) => c.zoomed > 0.3);
  return did;
}

async function tapsData(b) {
  // A cluster opens on a tap: the camera goes in.
  const change = await moved(b, () => b.mouse([{to: middle, down: 1}, {up: 1}]));
  check(change.zoomed > 0.3, `a tap on a cluster zoomed by ${change.zoomed}`);
  for (let i = 0; i < 8 && !(await state(b)).taps.some((t) => t.startsWith('data')); i++) {
    const to = JSON.parse(await b.run('vmapAsk("shop")'));
    await b.mouse([{to, down: 1}, {up: 1}]);
    await wait(700);
    await rests(b);
  }
  const {taps} = await state(b);
  check(taps.includes('data middle'), `taps told of ${JSON.stringify(taps)}`);
}

async function turnsNorth(b) {
  const change = await moved(b, () => b.mouse([{to: [width - 36, 36], down: 1}, {up: 1}]));
  check(change.after[4] === 0, `the compass left the map turned by ${change.after[4]}`);
}

// Takes the map's WebGL context away for good, as a browser does.
async function losesContext(b) {
  await rests(b);
  const lost = await b.run(`(() => {
    const live = seen.map.filter((c) => !c.isContextLost());
    for (const c of live) c.getExtension('WEBGL_lose_context').loseContext();
    return live.length;
  })()`);
  check(lost === 1, `${lost} contexts drew the map`);
  await wait(1500);
  await rests(b);
  const live = await b.run('seen.map.filter((c) => !c.isContextLost()).length');
  check(live === 1, `${live} contexts draw the map after its own was lost`);
}

// The page drops what a worker drew, and the map has to ask for it again. Only
// Chrome's renderer is sent such pictures from the start.
async function losesPictures(b) {
  check(await b.run('seen.pictures') > 0, 'no picture was lost');
}

// Flies from hills to a city, the globe and back while markers come and go.
async function plays(b) {
  await rests(b);
  await b.run('vmapAsk("play")');
  const end = Date.now() + 90000;
  while (await b.run('vmapAsk("played")') !== 'true') {
    check(Date.now() < end, 'the flight did not end');
    await wait(300);
  }
}

// Jumps, wheels and drags, and swaps day, night and hills, none of it waited
// for. Back where it was the map has to show what it showed.
async function troubles(b) {
  const before = (await rests(b)).camera;
  const first = Buffer.from(await b.picture());
  let seed = Number(process.env.SEED ?? 1);
  const random = () => (seed = seed * 16807 % 2147483647) / 2147483647;
  const spot = () => [width, height].map((side) => Math.floor(random() * side));
  const places = [[36.191, 44.009], [40.706, -74.01], [45.98, 7.66], [48.858, 2.294], [30, 20], [-16.8, 179.99]];
  const swapped = {night: false, raise: false};
  for (let i = 0; i < 40; i++) {
    const at = random();
    if (at < .5) {
      const [lat, lng] = places[Math.floor(random() * places.length)];
      await b.run(`vmapAsk("jump ${lat},${lng},${random() * 17},${random() < .5 ? 0 : random() * 85},${random() * 360}")`);
    } else if (at < .7) {
      const what = random() < .5 ? 'night' : 'raise';
      swapped[what] = !swapped[what];
      await b.run(`vmapAsk("${what}")`);
    } else if (at < .85) {
      await b.wheel(...spot(), Math.floor(random() * 600) - 300);
    } else {
      const from = spot();
      await b.mouse([{to: from, down: 1}, ...path(from, middle, 5).map((to) => ({to: to.map(Math.round)})), {up: 1}]);
    }
    await wait(random() * 250);
  }
  for (const what of ['night', 'raise']) if (swapped[what]) await b.run(`vmapAsk("${what}")`);
  // A wheel turned just before goes on for a moment.
  await wait(600);
  await b.run(`vmapAsk("jump ${before.join(',')}")`);
  await wait(400);
  await rests(b);
  const apart = await judge.apart(first, Buffer.from(await b.picture()));
  check(apart <= .015, `the picture is ${(100 * apart).toFixed(2)}% apart from the first`);
  return {again: +(100 * apart).toFixed(2)};
}

async function reopens(b) {
  for (let i = 0; i < 20; i++) {
    const {idles} = await state(b);
    await b.run('vmapAsk("close")');
    await wait(150);
    await b.run('vmapAsk("open")');
    if (i % 5 === 4) await rests(b, idles);
    else await wait(150);
  }
}

// ---- the run

// Whether a scene is in this machine's part. Each goes to the part with the
// least to do, the longest first, and a scene compared with another's picture
// goes where that one is.
function inPart() {
  const [part, parts] = (process.env.PART ?? '1/1').split('/').map(Number);
  const sums = Array(parts).fill(0), of = new Map();
  for (const {name, as, takes = 6, lose} of [...scenes].sort((a, b) => (b.takes ?? 6) - (a.takes ?? 6))) {
    const least = sums.indexOf(Math.min(...sums));
    const to = lose ? of.get(name) : of.get(as ?? name) ?? least;
    sums[to] += takes;
    of.set(as ?? name, to);
  }
  return ({title, name}) => of.get(title.replace(/-night$/, '')) === part - 1;
}

const judge = await (async () => {
  const browser = await puppeteer.launch({
    executablePath: chromeFile, headless: true,
    args: process.getuid?.() === 0 ? ['--no-sandbox'] : [],
  });
  const page = await browser.newPage();
  // The part of the picture whose colours are nowhere within four pixels in
  // the other.
  await page.evaluate(() => {
    const read = async (png) => {
      const bitmap = await createImageBitmap(await (await fetch(`data:image/png;base64,${png}`)).blob());
      const context = new OffscreenCanvas(bitmap.width, bitmap.height).getContext('2d');
      context.drawImage(bitmap, 0, 0);
      return context.getImageData(0, 0, bitmap.width, bitmap.height);
    };
    window.apart = async (a, b) => {
      const [p, q] = [await read(a), await read(b)];
      if (p.width !== q.width || p.height !== q.height) return `${p.width}x${p.height} against ${q.width}x${q.height}`;
      const {width: w, height: h} = p;
      const missing = (from, to) => {
        let count = 0;
        for (let y = 4; y < h - 4; y++) {
          for (let x = 4; x < w - 4; x++) {
            const at = (y * w + x) * 4;
            let near = false;
            for (let j = -4; j <= 4 && !near; j++) {
              for (let i = -4; i <= 4 && !near; i++) {
                const o = at + (j * w + i) * 4;
                near = Math.abs(from[at] - to[o]) < 20 && Math.abs(from[at + 1] - to[o + 1]) < 20
                  && Math.abs(from[at + 2] - to[o + 2]) < 20;
              }
            }
            if (!near) count++;
          }
        }
        return count / (w * h);
      };
      return Math.max(missing(p.data, q.data), missing(q.data, p.data));
    };
  });
  return {
    apart: (a, b) => page.evaluate((p, q) => window.apart(p, q), a.toString('base64'), b.toString('base64')),
    close: () => browser.close(),
  };
})();

const chosen = scenes.map((s) => ({...s, title: s.as ?? `${s.name}${s.night ? '-night' : ''}`}))
  .filter((s) => !only || only.split(',').includes(s.title))
  .filter(inPart());
const pictures = {};
let bad = 0;
for (const name of names.split(',')) {
  const b = await browsers[name]();
  console.log(b.version ?? name);
  for (const {title, name: scene, night, lose, at, act, only} of chosen) {
    if (only && only !== name) continue;
    const wrong = [];
    const began = Date.now();
    let did;
    try {
      await b.open(`${server}/browsers.html?scene=${scene}&night=${night ?? 0}&lose=${lose ?? 0}${at ? `&at=${at}` : ''}`);
      await rests(b);
      did = await act?.(b, (what) => wrong.push(what));
      await rests(b);
    } catch (e) {
      wrong.push(e.message);
    }
    try {
      const png = Buffer.from(await b.picture());
      writeFileSync(`${out}/${title}-${name}.png`, png);
      const other = pictures[title] ?? (lose && pictures[scene]);
      pictures[title] ??= png;
      if (other && title !== 'gestures') {
        const apart = await judge.apart(other, png);
        did = {...did, apart: typeof apart === 'number' ? +(100 * apart).toFixed(2) : apart};
        if (!(apart <= most)) wrong.push(`the picture is ${did.apart}% apart`);
      }
      const errors = await b.run('seen.errors');
      wrong.push(...errors.filter((e, i) => errors.indexOf(e) === i && !harmless.test(e)).slice(0, 5));
    } catch (e) {
      wrong.push(e.message);
    }
    bad += wrong.length;
    console.log(`  ${wrong.length ? 'FAIL' : 'ok  '} ${title} ${((Date.now() - began) / 1000).toFixed(0)} s`
      + `${did ? ` ${JSON.stringify(did)}` : ''}${wrong.map((w) => `\n       ${w.slice(0, 900)}`).join('')}`);
  }
  await b.close();
}
await judge.close();
process.exit(bad ? 1 : 0);
