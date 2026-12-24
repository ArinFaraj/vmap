// Plays camera moves in vmap frame by frame, the page's clock and frames
// stepped by hand, and fails when much of the picture changes from one frame
// to the next. A part of it changed when its colour is nowhere near it in the
// frame before, which leaves out what the camera's own motion changes.
//
//     node steady.mjs <server> <out dir> [name,name]
import {existsSync, mkdirSync, readFileSync, writeFileSync} from 'node:fs';
import puppeteer from 'puppeteer-core';

const [server, out, only = ''] = process.argv.slice(2);
const {width, height, most, moves} = JSON.parse(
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
    return changed / (w * h);
  };
});

const report = {};
let bad = 0;
for (const move of moves) {
  if (only && !only.split(',').includes(move.name)) continue;
  const tab = await browser.newPage();
  tab.on('pageerror', (e) => console.log(move.name, 'error', String(e).slice(0, 300)));
  await tab.evaluateOnNewDocument(holdable);
  await tab.goto(`${server}/race.html`);
  const query = new URLSearchParams({...move.style, ...cameraAt(move.keys, 0)});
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
  await map().evaluate(() => window.steady.hold());
  const changes = [], pngs = [];
  for (let frame = 0; frame <= frames; frame++) {
    await go(cameraAt(move.keys, frame));
    await wait(5);
    await map().evaluate(() => window.steady.step(1000 / 60));
    await wait(120);
    const png = await tab.screenshot({encoding: 'base64'});
    pngs.push(png);
    const change = await compare.evaluate((p) => window.change(p), png);
    if (frame > 0) changes.push(change);
  }
  report[move.name] = changes;
  const jumps = changes.flatMap((c, i) => c > most ? [i + 1] : []);
  for (const at of new Set(jumps.flatMap((j) => [j - 1, j]))) {
    writeFileSync(`${out}/${move.name}-${String(at).padStart(3, '0')}.png`,
      Buffer.from(pngs[at], 'base64'));
  }
  bad += jumps.length;
  console.log(`${move.name}: at most ${(100 * Math.max(...changes)).toFixed(1)}% of the picture`
    + ` changes in a frame, ${jumps.length ? `jumps at ${jumps.join(', ')}` : 'steady'}`);
  await tab.close();
}
writeFileSync(`${out}/changes.json`, JSON.stringify(report));
await browser.close();
process.exit(bad ? 1 : 0);
