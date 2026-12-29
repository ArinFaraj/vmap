// Writes the comparison of vmap and MapLibre GL JS from what tool/versus.sh
// left in a directory.
//
//     node table.mjs <out dir> <page.md>
import {existsSync, readFileSync, writeFileSync} from 'node:fs';

const [out, target] = process.argv.slice(2);
const read = (name) => existsSync(`${out}/${name}`)
  ? JSON.parse(readFileSync(`${out}/${name}`, 'utf8')) : null;
const tool = (name) => readFileSync(new URL(`../${name}`, import.meta.url), 'utf8');
const version = JSON.parse(tool('style_compare/package.json')).dependencies['maplibre-gl'];
const web = read('web.json'), suite = read('suite/results.json');

const measures = [
  ['First full picture, ms', 'firstMs', 1, 0],
  ['The same, with vmap_start.js in vmap\'s page, ms', 'scriptMs', 1, 0],
  ["Moving frame, the map's own code, ms", 'ownMs', 1, 1],
  ['Moving frame, all work on the page\'s thread, ms', 'pageMs', 1, 1],
  ['Moving frame, processor time of all the page\'s threads, ms', 'processorMs', 1, 1],
  ['Draw calls a moving frame', 'draws', 1, 0],
  ['Uniform calls a moving frame', 'uniforms', 1, 0],
  ['Thousand indices a moving frame', 'indices', 1e3, 0],
  ['KB sent to the GPU a moving frame', 'bytes', 1e3, 0],
  ['GPU buffers, MB', 'bufferBytes', 1e6, 0],
  ['GPU textures and frame buffers, MB', 'textureBytes', 1e6, 0],
  ['Memory of the page and its workers, MB', 'pageBytes', 1e6, 0],
  ['Frames drawn in two seconds at rest', 'framesAtRest', 1, 0],
];
const lines = [];
const table = (head, rows) => lines.push(
  `| ${head.join(' | ')} |`, `|${' --- |'.repeat(head.length)}`,
  ...rows.map((row) => `| ${row.join(' | ')} |`), '');

lines.push('# vmap beside MapLibre', '',
  '<!-- Written by tool/versus.sh. Change that, not this page. -->', '',
  '## In a browser: MapLibre GL JS', '',
  `The same views, style (OpenFreeMap Liberty) and tiles in vmap and in`,
  `MapLibre GL JS ${version}, in the same browser. Each cell is vmap / MapLibre`,
  'and the better one is bold. Less is better in every row but the suite.', '');

if (web) {
  const views = Object.entries(web.views);
  const wins = [], losses = [], even = [];
  table(['', ...views.map(([name]) => name)], measures.filter(([, key]) =>
    views.some(([, {vmap}]) => key in vmap)).map(([title, key, unit, digits]) => {
    const shown = views.map(([, {vmap, maplibre}]) =>
      [vmap[key], maplibre[key]].map((value) =>
        value == null ? null : Number((value / unit).toFixed(digits))));
    const ratios = shown.filter(([a, b]) => a != null && b).map(([a, b]) => a / b);
    const more = shown.filter(([a, b]) => a == null ? b != null : a > b).length;
    const less = shown.filter(([a, b]) => b == null ? a != null : a < b).length;
    const range = ratios.length
      ? `${Math.min(...ratios).toFixed(2)} to ${Math.max(...ratios).toFixed(2)} times MapLibre's` : 'no ratio';
    const line = `- ${title}: worse in ${more} and better in ${less} of ${shown.length} views, ${range}.`;
    (more ? losses : less ? wins : even).push(line);
    return [title, ...shown.map(([a, b]) => {
      const text = (value) => value == null ? 'never' : value.toLocaleString('en', {
        minimumFractionDigits: digits, maximumFractionDigits: digits});
      const better = a === b ? '' : b == null || (a != null && a < b) ? 'a' : 'b';
      return `${better === 'a' ? `**${text(a)}**` : text(a)} / ${better === 'b' ? `**${text(b)}**` : text(b)}`;
    })];
  }));
  if (losses.length) lines.push('### Where vmap loses in at least one view', '', ...losses, '');
  if (wins.length) lines.push('### Where vmap wins in every view that differs', '', ...wins, '');
  if (even.length) lines.push('### Where the two are even', '', ...even, '');
}
if (suite) {
  const outside = new Set(tool('render_suite_out_of_scope.tsv').split('\n')
    .filter((line) => line.includes('\t')).map((line) => line.split('\t')[0]));
  const passed = suite.filter(({ok}) => ok).length;
  const scoped = suite.filter(({id}) => !outside.has(id));
  const all = suite.length;
  lines.push('### MapLibre\'s render tests', '');
  table(['', 'vmap', 'MapLibre'], [
    ['All tests', `${passed.toLocaleString('en')} of ${all.toLocaleString('en')}`, 'its own tests'],
    ['Tests of what vmap sets out to draw',
      `${scoped.filter(({ok}) => ok).length.toLocaleString('en')} of ${scoped.length.toLocaleString('en')}`,
      'its own tests'],
  ]);
  lines.push('The expected pictures are drawn by MapLibre, so a test can show vmap',
    'equal or behind, never ahead.', '');
}
if (web) {
  lines.push('### How it was measured', '',
    `${web.browser}, ${web.cores} cores, WebGL by`, `\`${web.driver}\`.`, '',
    `- ${web.width} by ${web.height}. Counts and memory at pixel ratio ${web.pixelRatio}, times at 1.`,
    `- Times are the median of ${web.rounds} runs, each in a fresh browser context, the`,
    '  two maps in turns. Tiles come from a cache on the same machine.',
    ...(web.software ? [
      '- This machine has no GPU. Draws, clears and blits were left out wherever',
      '  something was timed or counted, so the times are the maps\' own work and',
      '  say nothing about frame rates.'] : []),
    '- A full picture is the time from opening the page to the map saying it is idle.',
    '  vmap\'s page is a Flutter app and starts Flutter first. `vmap_start.js` is a',
    '  script an app may add to its page; MapLibre has the same times in both rows.',
    '- The moving camera goes along a short path in 60 steps, one a browser frame,',
    '  after the tiles of the whole path were loaded.',
    '- vmap\'s own code is its paint, MapLibre\'s is its render call. The page\'s',
    '  thread also holds Flutter\'s frame, and all threads Flutter\'s drawing worker',
    '  and the tile workers of both.',
    '- GPU memory is counted from the sizes given to WebGL, with each canvas\'s own',
    '  buffer. Copies the browser keeps are not in it. Neither map multisamples here.',
    '- vmap draws buildings farther away than MapLibre, which adds draws and indices.', '',
    '`tool/versus.sh` measures again and writes this page.', '');
}

const {rival, runs, processor, others, later, joined} = JSON.parse(tool('versus/flutter_package.json'));
lines.push(`## In a Flutter app: the package ${rival}`, '',
  'Measured by hand, not by `tool/versus.sh`: macOS with a real GPU, 120 Hz,',
  'profile mode, the Liberty style, a window of 2550 by 2196 pixels. These',
  `numbers do not compare with those above. They are means of ${runs} runs taken in`,
  'turns, and single runs of one build differ by up to a third.', '',
  `### With the steps of round 2 joined, at ${joined.commit}`, '',
  'Processor time of the whole app while moving, ms a second:', '');
const mean = (values) => Math.round(values.reduce((sum, v) => sum + v, 0) / values.length);
const beside = (name, ours, theirs) => {
  const least = Math.min(mean(ours), mean(theirs));
  return [`${name} (single runs)`, ...[ours, theirs].map((values) =>
    `${mean(values) === least ? `**${least}**` : mean(values)} (${values.join(', ')})`)];
};
const bold = (values) => values.map((v) => v === Math.min(...values) ? `**${v}**` : v);
table(['', 'vmap', 'maplibre'], joined.moves.map(([move, ...values]) => [move, ...bold(values)]));
lines.push('The rest:', '');
table(['', 'vmap', 'maplibre'],
  [beside('Memory footprint of the app, MB', ...joined.footprint), ...joined.others]);
lines.push('- vmap takes less processor time on all three moves and less memory, and is behind',
  '  on the UI thread, where `maplibre` does little, as it works on threads of its own.', '',
  'The first full picture of a flat Paris in browsers on the same machine, beside',
  'MapLibre GL JS, ms:', '');
table(['', 'vmap before round 2', 'vmap', 'vmap with vmap_start.js', 'MapLibre GL JS'],
  joined.browsers.map(([name, ...values]) => [name, ...bold(values)]));
lines.push('vmap is sooner in Chrome and Firefox, with and without the script, and slower in',
  'WebKit, where Flutter runs its JavaScript build.', '',
  '### Before the steps of round 2 were joined', '',
  'Processor time of the whole app while moving, ms a second:', '');
table(['', ...processor.builds], processor.moves.map(([move, ...values]) => {
  const tie = values.at(-1) === 'tie' && values.pop();
  const least = Math.min(...values);
  return [tie ? `${move} (a tie)` : move,
    ...values.map((value) => value === least && !tie ? `**${value}**` : value)];
}));
lines.push('No gap between vmap and `maplibre` here is clearly larger than the spread of',
  'single runs, so more runs are needed to call one sure. New York is a tie.', '',
  'The rest:', '');
table(['', ...processor.builds], others);
lines.push('- vmap loses on the UI thread, as `maplibre` works on threads of its own, and',
  '  on memory. With the labels experiment the Dart heap holds about 155 MB.',
  '- Footprints of single runs of vmap were 511 to 608 MB, so the 30 MB between its',
  '  two builds are not certain.',
  '- Less is better in every row with a number.', '',
  '### With an early join of labels, web start and look', '',
  'Another session, so its numbers do not compare with the ones above. The build',
  'is a trial join (labels at 9ae71c9, web start at efba060, look at aca504d), not',
  'the joined branch.', '',
  'Processor time of the whole app while moving, ms a second:', '');
table(['', later.build, 'maplibre'], later.moves.map(([move, ours, theirs]) =>
  [move, ours, `**${theirs}**`]));
lines.push('One run of each side skipped frames and looks disturbed, so this is a tie to',
  'slightly behind, not a win.', '', 'The rest:', '');
table(['', later.build, 'maplibre'], later.others);
lines.push('- The UI thread times are of the undisturbed runs.', '',
  'The app that measured this is `tool/duel` on the branch `overhaul/duel`. Its',
  'numbers are kept in `tool/versus/flutter_package.json`.', '');
writeFileSync(target, `${lines.join('\n').trimEnd()}\n`);
console.log(lines.join('\n'));
