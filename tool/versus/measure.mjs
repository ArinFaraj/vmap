// Measures vmap and MapLibre GL JS in Chrome, in turns, over the fixed
// views. Run by tool/versus.sh.
//
//     node measure.mjs <server> <out dir> <rounds> [view,view] [pictures]
import {createRequire} from 'node:module';
import {existsSync, readFileSync, writeFileSync} from 'node:fs';
import {cpus} from 'node:os';

const require = createRequire(new URL('../style_compare/package.json', import.meta.url));
const puppeteer = require('puppeteer-core');
const [server, out, roundsText, only = '', pictures] = process.argv.slice(2);
const rounds = Number(roundsText);
const here = (name) => readFileSync(new URL(name, import.meta.url), 'utf8');
const config = JSON.parse(here('../fixed_views/views.json'));
const wanted = only.split(',').filter(Boolean);
const views = config.views.filter(({name, measured}) =>
  measured !== false && !name.endsWith('-nolabels') &&
  (!wanted.length || wanted.includes(name)));
const {width, height, pixelRatio} = config;
const countGl = here('count_gl.js');
const frames = 60, patience = 30000;

const executablePath = process.env.CHROME ?? [
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  '/usr/bin/google-chrome', '/usr/bin/google-chrome-stable',
].find((path) => existsSync(path));
const browser = await puppeteer.launch({
  executablePath,
  headless: true,
  protocolTimeout: 300000,
  args: ['--ignore-gpu-blocklist', '--enable-unsafe-swiftshader',
    '--hide-scrollbars', '--enable-blink-features=ForceEagerMeasureMemory',
    ...(process.getuid?.() === 0 ? ['--no-sandbox'] : [])],
});
const system = await browser.target().createCDPSession();

// A software driver would be timed instead of the maps, so with one the
// calls that fill pixels are left out, but for the pictures.
const probe = await browser.newPage();
const driver = await probe.evaluate(() => {
  const gl = document.createElement('canvas').getContext('webgl2');
  const info = gl.getExtension('WEBGL_debug_renderer_info');
  return gl.getParameter(info ? info.UNMASKED_RENDERER_WEBGL : gl.RENDERER);
});
await probe.close();
const software = /swiftshader|llvmpipe|softpipe|basic render/i.test(driver);
const withoutPixels = () => {
  if (typeof WebGL2RenderingContext === 'undefined') return;
  for (const name of ['drawElements', 'drawArrays', 'drawElementsInstanced',
    'drawArraysInstanced', 'drawRangeElements', 'clear', 'clearBufferfv',
    'clearBufferfi', 'blitFramebuffer', 'invalidateFramebuffer']) {
    WebGL2RenderingContext.prototype[name] = () => {};
  }
};

const noPixels = software ? withoutPixels : null;

const pages = {vmap: 'index.html', maplibre: 'maplibre.html'};
const open = async (ratio, ...scripts) => {
  const context = await browser.createBrowserContext();
  const page = await context.newPage();
  await page.setViewport({width, height, deviceScaleFactor: ratio});
  for (const script of scripts.filter(Boolean)) {
    await page.evaluateOnNewDocument(script);
    page.on('workercreated', (worker) => worker.evaluate(script).catch(() => {}));
  }
  await page.goto(`${server}/versus.html`);
  return {context, page};
};
const load = (page, map, view, script = false) => {
  const query = new URLSearchParams({
    style: `${server}/style/liberty/${view.style}`,
    lat: view.lat, lng: view.lng, zoom: view.zoom, pitch: view.pitch,
    bearing: view.bearing, early: script ? 1 : 0,
  });
  return page.evaluate((...args) => versus.load(...args),
    map, `${pages[map]}?${query}`, patience);
};

const countOne = async (map, view) => {
  const {context, page} = await open(pixelRatio, noPixels, countGl);
  const result = {settled: await load(page, map, view) !== null};
  await page.evaluate(() => versus.watch());
  await page.evaluate(() => versus.drawn());
  await page.evaluate(() => versus.wait(2000));
  result.framesAtRest = (await page.evaluate(() => versus.drawn())).frames;
  await page.evaluate((v, ms) => versus.visit(v, ms), view, patience);
  const everywhere = async (run) => {
    const all = [];
    for (const target of [...page.frames(), ...page.workers()]) {
      const value = await target.evaluate(run).catch(() => null);
      if (value) all.push(value);
    }
    return all;
  };
  await everywhere(() => self.glCounts?.reset());
  await page.evaluate(() => versus.drawn());
  await page.evaluate((v, n) => versus.fly(v, n), view, frames);
  const moved = await everywhere(() => self.glCounts?.read());
  Object.assign(result, await page.evaluate(() => versus.drawn()));
  const memory = await page.evaluate(
    async () => (await performance.measureUserAgentSpecificMemory()).bytes);
  const held = await everywhere(() => self.glCounts?.read());
  const total = (list, key) => list.reduce((sum, one) => sum + one[key], 0);
  for (const key of ['draws', 'indices', 'uniforms', 'bytes']) {
    result[key] = total(moved, key) / result.frames;
  }
  result.bufferBytes = total(held, 'bufferBytes');
  result.textureBytes = total(held, 'textureBytes');
  result.pageBytes = memory;
  result.contexts = total(held, 'contexts');
  result.textures = {};
  for (const one of held) {
    for (const [name, {count, bytes}] of Object.entries(one.textures)) {
      const sum = result.textures[name] ??= {count: 0, bytes: 0};
      sum.count += count;
      sum.bytes += bytes;
    }
  }
  const unknown = held.flatMap((one) => one.unknown);
  if (unknown.length) result.unknown = unknown;
  await context.close();
  return result;
};

const processorMs = async () => {
  const {processInfo} = await system.send('SystemInfo.getProcessInfo');
  return processInfo.filter(({type}) => type === 'renderer')
    .reduce((sum, {cpuTime}) => sum + cpuTime * 1000, 0);
};
const timeOne = async (map, view) => {
  const {context, page} = await open(1, noPixels);
  const firstMs = await load(page, map, view);
  const client = await page.createCDPSession();
  await client.send('Performance.enable');
  const taskMs = async () => (await client.send('Performance.getMetrics'))
    .metrics.find(({name}) => name === 'TaskDuration').value * 1000;
  await page.evaluate(() => versus.watch());
  await page.evaluate((v, ms) => versus.visit(v, ms), view, patience);
  await page.evaluate(() => versus.drawn());
  const [task, processor] = [await taskMs(), await processorMs()];
  await page.evaluate((v, n) => versus.fly(v, n), view, frames);
  const [taskAfter, processorAfter] = [await taskMs(), await processorMs()];
  const own = await page.evaluate(() => versus.drawn());
  await context.close();
  return {
    firstMs,
    frames: own.frames,
    reused: own.reused,
    ownMs: own.ms / own.frames,
    pageMs: (taskAfter - task) / own.frames,
    processorMs: (processorAfter - processor) / own.frames,
  };
};
const firstWithScript = async (view) => {
  const {context, page} = await open(1, noPixels);
  const ms = await load(page, 'vmap', view, true);
  await context.close();
  return ms;
};
const pictureOne = async (map, view) => {
  const {context, page} = await open(1);
  await load(page, map, view);
  await page.screenshot({path: `${out}/${view.name}-${map}.png`});
  await context.close();
};

const median = (list) => {
  const sorted = [...list].sort((a, b) => a - b);
  return sorted.length % 2 ? sorted[sorted.length >> 1]
    : (sorted[sorted.length / 2 - 1] + sorted[sorted.length / 2]) / 2;
};
const maps = Object.keys(pages);
const results = {
  driver, software, rounds, width, height, pixelRatio,
  browser: await browser.version(), processor: cpus()[0].model,
  cores: cpus().length, views: {},
};
for (const view of views) {
  const row = results.views[view.name] = {};
  await Promise.all(maps.map(async (map) => {
    row[map] = {...await countOne(map, view), runs: []};
  }));
  if (pictures) for (const map of maps) await pictureOne(map, view);
  for (let round = 0; round < rounds; round++) {
    for (const map of round % 2 ? [...maps].reverse() : maps) {
      row[map].runs.push(await timeOne(map, view));
    }
    row.vmap.runs.at(-1).scriptMs = await firstWithScript(view);
    row.maplibre.runs.at(-1).scriptMs = row.maplibre.runs.at(-1).firstMs;
  }
  for (const map of maps) {
    for (const key of ['ownMs', 'pageMs', 'processorMs', 'firstMs', 'scriptMs']) {
      const times = row[map].runs.map((run) => run[key]);
      row[map][key] = times.includes(null) || !times.length ? null : median(times);
    }
  }
  writeFileSync(`${out}/web.json`, JSON.stringify(results, null, 1));
  console.log(`measured ${view.name}`);
}
await browser.close();
