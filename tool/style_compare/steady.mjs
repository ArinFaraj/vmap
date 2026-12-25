// Plays camera moves in vmap frame by frame, the page's clock and frames
// stepped by hand, and fails when much of the picture changes from one frame
// to the next. A part of it changed when its colour is nowhere near it in the
// frame before, which leaves out what the camera's own motion changes. A move
// with a "fine" limit also fails when more single pixels than that change to a
// colour nowhere within two pixels in the frame before: walls or windows that
// swap or sparkle.
//
// A move that is "played" runs by the browser's own clock instead, with every
// frame the browser shows recorded: Flutter fills its canvases a frame after
// it changes the page, which waiting for each frame hides.
//
// A move also fails when a shader starts compiling after the map first came to
// rest: the frame that draws with it waits for it, 100 ms or more on a device.
// The time of a frame itself says nothing on a software GPU.
//
// Any error of the page or in its console fails its move.
//
// Any frame of any move fails when nearly all of it is one colour, or when
// Flutter's buttons over the map are gone.
//
//     node steady.mjs <server> <out dir> [name,name]
import {existsSync, mkdirSync, readFileSync, writeFileSync} from 'node:fs';
import puppeteer from 'puppeteer-core';

const [server, out, only = ''] = process.argv.slice(2);
const {width, height, most, flat, moves} = JSON.parse(
  readFileSync(new URL('steady.json', import.meta.url)));
const executablePath = process.env.CHROME ?? [
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  '/usr/bin/google-chrome', '/usr/bin/google-chrome-stable',
].find((path) => existsSync(path));
mkdirSync(out, {recursive: true});

const browser = await puppeteer.launch({
  executablePath,
  headless: true,
  protocolTimeout: 600000,
  args: ['--ignore-gpu-blocklist', '--enable-unsafe-swiftshader',
    ...(process.getuid?.() === 0 ? ['--no-sandbox'] : [])],
  defaultViewport: {width, height, deviceScaleFactor: 1},
});

// The page's frames and clock run by themselves until held.
const holdable = () => {
  const ask = window.requestAnimationFrame.bind(window);
  const now = performance.now.bind(performance);
  const link = WebGL2RenderingContext.prototype.linkProgram;
  let links = 0;
  WebGL2RenderingContext.prototype.linkProgram = function (program) {
    links++;
    return link.call(this, program);
  };
  let held = false, at = 0, waiting = new Map(), next = 1;
  window.requestAnimationFrame = (f) => {
    const id = next++;
    waiting.set(id, f);
    if (!held) ask(() => { if (!held) run(id); });
    return id;
  };
  window.cancelAnimationFrame = (id) => waiting.delete(id);
  const run = (id) => {
    const f = waiting.get(id);
    waiting.delete(id);
    f?.(performance.now());
  };
  performance.now = () => held ? at : now();
  window.steady = {
    links: () => links,
    hold() { at = now(); held = true; },
    step(ms) {
      at += ms;
      for (const id of [...waiting.keys()]) run(id);
    },
  };
};

const mix = (a, b, t) => a + (b - a) * t;
const cameraAt = (keys, frame) => {
  let i = 0;
  while (i < keys.length - 2 && frame > keys[i + 1].frame) i++;
  const a = keys[i], b = keys[i + 1];
  const t = Math.min(1, Math.max(0, (frame - a.frame) / (b.frame - a.frame)));
  return Object.fromEntries(['lat', 'lng', 'zoom', 'pitch', 'bearing']
    .map((k) => [k, mix(a[k], b[k], t)]));
};

const compare = await browser.newPage();
await compare.evaluate(() => {
  // The least and the most of each colour within two pixels, one axis after
  // the other.
  const around = (data, w, h) => {
    const spread = (from, pick) => {
      const pass = (source, step, line, length) => {
        const to = new Uint8ClampedArray(source.length);
        for (let i = 0; i < to.length; i++) {
          const place = Math.floor(i / line) % length;
          let v = source[i];
          for (let k = -2; k <= 2; k++) {
            if (place + k >= 0 && place + k < length) v = pick(v, source[i + k * step]);
          }
          to[i] = v;
        }
        return to;
      };
      return pass(pass(from, 4, 4, w), w * 4, w * 4, h);
    };
    return [spread(data, (a, b) => a < b ? a : b), spread(data, (a, b) => a > b ? a : b)];
  };
  let near;
  const fine = (bitmap) => {
    const {width: w, height: h} = bitmap;
    const context = new OffscreenCanvas(w, h).getContext('2d', {willReadFrequently: true});
    context.drawImage(bitmap, 0, 0);
    const {data} = context.getImageData(0, 0, w, h);
    let changed = 0;
    for (let at = 0; near && at < data.length; at += 4) {
      for (let c = at; c < at + 3; c++) {
        if (data[c] < near[0][c] - 24 || data[c] > near[1][c] + 24) {
          changed++;
          break;
        }
      }
    }
    near = around(data, w, h);
    return changed;
  };
  // How much of the picture its most common colour covers, and whether the
  // buttons in its top corners are there.
  const seen = (bitmap) => {
    const {width: w, height: h} = bitmap;
    const context = new OffscreenCanvas(w, h).getContext('2d', {willReadFrequently: true});
    context.drawImage(bitmap, 0, 0);
    const {data} = context.getImageData(0, 0, w, h);
    const colours = new Uint32Array(1 << 15);
    for (let at = 0; at < data.length; at += 4) {
      colours[data[at] >> 3 << 10 | data[at + 1] >> 3 << 5 | data[at + 2] >> 3]++;
    }
    const button = (x) => {
      const at = (40 * w + x) * 4;
      return data[at] > 150 && data[at + 1] < 50 && data[at + 2] < 110;
    };
    return {one: Math.max(...colours) / (w * h), buttons: button(76) && button(w - 76)};
  };
  window.look = async (png) => seen(await createImageBitmap(
    await (await fetch(`data:image/png;base64,${png}`)).blob()));
  let last;
  window.change = async (png) => {
    const bitmap = await createImageBitmap(
      await (await fetch(`data:image/png;base64,${png}`)).blob());
    const w = 64, h = Math.round(64 * bitmap.height / bitmap.width);
    const canvas = new OffscreenCanvas(w, h);
    const context = canvas.getContext('2d');
    context.imageSmoothingQuality = 'high';
    context.drawImage(bitmap, 0, 0, w, h);
    const {data} = context.getImageData(0, 0, w, h);
    let changed = 0;
    for (let y = 0; last && y < h; y++) {
      for (let x = 0; x < w; x++) {
        const low = [255, 255, 255], high = [0, 0, 0];
        for (let j = Math.max(0, y - 2); j <= Math.min(h - 1, y + 2); j++) {
          for (let i = Math.max(0, x - 2); i <= Math.min(w - 1, x + 2); i++) {
            for (let c = 0; c < 3; c++) {
              const v = last[(j * w + i) * 4 + c];
              low[c] = Math.min(low[c], v);
              high[c] = Math.max(high[c], v);
            }
          }
        }
        const at = (y * w + x) * 4;
        if (low.some((v, c) => data[at + c] < v - 12 || data[at + c] > high[c] + 12)) changed++;
      }
    }
    last = data;
    return {part: changed / (w * h), pixels: fine(bitmap), ...seen(bitmap)};
  };
});

const report = {};
let bad = 0;
for (const move of moves) {
  if (only && !only.split(',').includes(move.name)) continue;
  const tab = await browser.newPage();
  const errors = [];
  const failed = (text) => {
    if (errors.push(text) <= 5) console.log(`${move.name}: error: ${text.slice(0, 1000)}`);
  };
  tab.on('pageerror', (e) => failed(String(e?.stack ?? e)));
  tab.on('error', (e) => failed(String(e)));
  tab.on('console', (m) => {
    const url = m.location().url ?? '';
    // The browser asks for the page's icon by itself, and there is none.
    if (url.endsWith('/favicon.ico')) return;
    if (['error', 'assert'].includes(m.type())) failed(`${m.text()} ${url}`);
  });
  await tab.evaluateOnNewDocument(holdable);
  await tab.goto(`${server}/race.html`);
  const query = new URLSearchParams({buttons: 1, ...move.style, ...cameraAt(move.keys, 0)});
  await tab.evaluate((src) => {
    window.idles = 0;
    addEventListener('message', (e) => { if (e.data?.type === 'idle') window.idles++; });
    document.getElementById('map').src = src;
  }, `index.html?${query}`);
  const map = () => tab.frames().find((f) => f.url().includes('index.html'));
  const go = (camera) => tab.evaluate((c) => document.getElementById('map')
    .contentWindow.postMessage({type: 'camera', ...c}, '*'), camera);
  const wait = (ms) => new Promise((r) => setTimeout(r, ms));
  const idle = async (since) => {
    const end = Date.now() + 120000;
    while (await tab.evaluate(() => window.idles) <= since) {
      if (Date.now() > end) throw new Error(`${move.name}: not drawn after two minutes`);
      await wait(50);
    }
  };
  await idle(0);
  await wait(1000);
  const links = await map().evaluate(() => window.steady.links());
  const frames = move.keys.at(-1).frame;
  // Loads the tiles of the whole way first.
  for (let at = 0; at <= frames; at += 6) {
    const before = await tab.evaluate(() => window.idles);
    await go(cameraAt(move.keys, at));
    await Promise.race([idle(before), wait(8000)]);
  }
  const before = await tab.evaluate(() => window.idles);
  await go(cameraAt(move.keys, 0));
  await Promise.race([idle(before), wait(8000)]);
  await wait(1000);
  const changes = [], pngs = [];
  if (move.played) {
    const client = await tab.createCDPSession();
    client.on('Page.screencastFrame', ({data, sessionId}) => {
      pngs.push(data);
      client.send('Page.screencastFrameAck', {sessionId}).catch(() => {});
    });
    await client.send('Page.startScreencast', {format: 'png', everyNthFrame: 1});
    for (let frame = 0; frame <= frames; frame++) {
      await go(cameraAt(move.keys, frame));
      await wait(40);
    }
    await wait(1500);
    await client.send('Page.stopScreencast');
    for (const png of pngs) changes.push(await compare.evaluate((p) => window.look(p), png));
  } else {
    await map().evaluate(() => window.steady.hold());
  }
  for (let frame = 0; !move.played && frame <= frames; frame++) {
    await go(cameraAt(move.keys, frame));
    await wait(5);
    await map().evaluate(() => window.steady.step(1000 / 60));
    await wait(120);
    const png = await tab.screenshot({encoding: 'base64'});
    pngs.push(png);
    const change = await compare.evaluate((p) => window.change(p), png);
    changes.push(frame > 0 ? change : {...change, part: 0, pixels: 0});
  }
  report[move.name] = changes;
  const where = (wrong) => changes.flatMap((c, i) => wrong(c) ? [i] : []);
  const jumps = where(({part, pixels}) =>
    part > (move.most ?? most) || pixels > (move.fine ?? Infinity));
  const empty = where(({one}) => one > flat);
  const bare = where(({buttons}) => !buttons);
  const wrong = new Set([...jumps, ...empty, ...bare]);
  const late = await map().evaluate(() => window.steady.links()) - links;
  for (const at of new Set([...wrong].flatMap((j) => j > 0 ? [j - 1, j] : [j]))) {
    writeFileSync(`${out}/${move.name}-${String(at).padStart(3, '0')}.png`,
      Buffer.from(pngs[at], 'base64'));
  }
  bad += wrong.size + late + errors.length;
  const top = (of) => Math.max(...changes.map(of));
  const at = (what, list) => list.length ? [`${what} at ${list.join(', ')}`] : [];
  console.log(`${move.name}: ${changes.length} frames, one colour covers at most ${(100 * top((c) => c.one)).toFixed(0)}%`
    + (move.played ? '' : `, at most ${(100 * top((c) => c.part)).toFixed(1)}% of the picture`
      + ` and ${top((c) => c.pixels)} single pixels change in a frame`)
    + `, ${[...at('jumps', jumps), ...at('one colour', empty), ...at('no buttons', bare),
      ...errors.length ? [`${errors.length} errors`] : [],
      ...late ? [`${late} shaders compiled in mid move`] : []].join(', ') || 'steady'}`);
  await tab.close();
}
writeFileSync(`${out}/changes.json`, JSON.stringify(report));
await browser.close();
process.exit(bad ? 1 : 0);
