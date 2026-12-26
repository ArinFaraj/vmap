// Has vmap build the first view's tiles while Flutter still loads. See "The
// web" in vmap's README.
//
//   <script src="assets/packages/vmap/assets/vmap_start.js"></script>
//   <script>
//     vmapStart({style: 'https://...', lat: 36.19, lng: 44.01, zoom: 14});
//   </script>
(() => {
  const beside = (path) => new URL(path, document.currentScript.src).href;
  const worker = beside('vmap_worker.js');
  const needed = [
    '../build/shaderbundles/vmap_gpu.shaderbundle',
    'fonts/Vazirmatn-Variable.ttf',
    'fonts/NotoSansSyriacEastern-Variable.ttf',
  ].map(beside);
  window.vmapStart = ({
    style, lat, lng, zoom, bearing = 0, pitch = 0, workers = 2,
    width = innerWidth, height = innerHeight,
  }) => {
    if (window.vmapWorkers || !window.Worker) return;
    const named = typeof style === 'string';
    const all = window.vmapWorkers = [];
    const told = [];
    for (let index = 0; index < workers; index++) {
      const started = new Worker(worker);
      started.onerror = () => {
        const at = all.indexOf(started);
        if (at >= 0) all.splice(at, 1);
      };
      started.postMessage({
        style: named ? new URL(style, document.baseURI).href : null,
        document: named ? null : JSON.stringify(style),
        index, of: workers,
        lat, lng, zoom, bearing, pitch, width, height,
      });
      all.push(started);
      told.push(started);
    }
    for (const href of needed) {
      const link = document.createElement('link');
      Object.assign(link, {rel: 'preload', as: 'fetch', crossOrigin: 'anonymous', href});
      document.head.append(link);
    }
    // Safari passes a worker's downloads through the page's thread, which
    // Flutter's start keeps busy, so the page asks before that and tells.
    const early = window.vmapFetched = {};
    const ask = (url) => (early[url] = fetch(url))
      .then((answer) => answer.ok ? answer.clone().text() : null)
      .then((text) => {
        if (text == null) return null;
        const at = new URL(url, document.baseURI).href;
        for (const worker of told) worker.postMessage({url: at, text});
        return text;
      });
    const askSprites = ({sprite}) => {
      const size = devicePixelRatio > 1 ? '@2x' : '';
      const at = [sprite ?? []].flat().map((s) => s.url ?? s);
      for (const url of at.filter((url) => /^https?:/.test(url))) {
        const [, stem, tail] = url.match(/^([^?]*)(.*)$/);
        for (const kind of ['json', 'png']) {
          const whole = `${stem}${size}.${kind}${tail}`;
          (early[whole] = fetch(whole)).catch(() => {});
        }
      }
    };
    const askTiles = (read) => {
      askSprites(read);
      const source = Object.values(read.sources).find((s) => s.type === 'vector');
      if (!source?.tiles && /^https?:/.test(source?.url)) return ask(source.url);
    };
    (named ? ask(style).then((text) => text && askTiles(JSON.parse(text)))
      : Promise.resolve(style).then(askTiles)).catch(() => {});
  };
})();
