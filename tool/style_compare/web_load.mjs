// Loads flat Paris in vmap and in MapLibre GL JS, each time in a fresh
// browser context, and writes how long each took to draw everything.
//
//     node web_load.mjs <server> <out.json> <loads of each>
import {existsSync, readFileSync, writeFileSync} from 'node:fs';
import puppeteer from 'puppeteer-core';

const [server, out, loads] = process.argv.slice(2);
const {views, width, height} = JSON.parse(
  readFileSync(new URL('../fixed_views/views.json', import.meta.url)));
const view = views.find((v) => v.name === 'paris-flat');
const executablePath = process.env.CHROME ?? [
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  '/usr/bin/google-chrome', '/usr/bin/google-chrome-stable',
].find((path) => existsSync(path));

const browser = await puppeteer.launch({
  executablePath,
  headless: true,
  args: ['--ignore-gpu-blocklist', '--enable-unsafe-swiftshader',
    ...(process.getuid?.() === 0 ? ['--no-sandbox'] : [])],
  defaultViewport: {width, height, deviceScaleFactor: 1},
});
const load = async (page) => {
  const context = await browser.createBrowserContext();
  const tab = await context.newPage();
  await tab.evaluateOnNewDocument(() => {
    if (typeof WebGL2RenderingContext === 'undefined') return;
    for (const name of ['drawElements', 'drawArrays', 'drawElementsInstanced',
      'drawArraysInstanced']) {
      WebGL2RenderingContext.prototype[name] = () => {};
    }
  });
  await tab.goto(`${server}/race.html`);
  const query = new URLSearchParams({
    style: `${server}/style/liberty/${view.style}`,
    lat: view.lat, lng: view.lng, zoom: view.zoom, pitch: view.pitch,
    bearing: view.bearing,
  });
  const ms = await tab.evaluate((src) => new Promise((done, fail) => {
    const start = performance.now();
    let styled = false;
    addEventListener('message', (e) => {
      if (e.data?.type === 'style') styled = true;
      if (e.data?.type === 'idle' && styled) done(performance.now() - start);
    });
    setTimeout(() => fail(new Error('not drawn after a minute')), 60000);
    document.getElementById('map').src = src;
  }), `${page}?${query}`);
  await context.close();
  return Math.round(ms);
};

const pages = {vmap: 'index.html', maplibre: 'maplibre.html'};
const times = {vmap: [], maplibre: []};
for (const page of Object.values(pages)) await load(page);
for (let i = 0; i < Number(loads); i++) {
  for (const [name, page] of Object.entries(pages)) times[name].push(await load(page));
}
await browser.close();
const median = (list) => [...list].sort((a, b) => a - b)[list.length >> 1];
const ratio = median(times.vmap) / median(times.maplibre);
writeFileSync(out, JSON.stringify({...times, ratio}));
for (const [name, list] of Object.entries(times)) {
  console.log(`${name}: ${median(list)} ms, of ${list.join(', ')}`);
}
console.log(`first full picture: ${ratio.toFixed(2)} times MapLibre's`);
