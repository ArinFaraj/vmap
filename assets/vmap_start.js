// Has vmap build the first view's tiles while Flutter still loads. See "The
// web" in vmap's README.
//
//   <script src="assets/packages/vmap/assets/vmap_start.js"></script>
//   <script>
//     vmapStart({style: 'https://...', lat: 36.19, lng: 44.01, zoom: 14});
//   </script>
(() => {
  const worker = new URL('vmap_worker.js', document.currentScript.src).href;
  window.vmapStart = ({
    style, lat, lng, zoom, bearing = 0, pitch = 0, workers = 2,
    width = innerWidth, height = innerHeight,
  }) => {
    if (window.vmapWorkers || !window.Worker) return;
    const named = typeof style === 'string';
    if (named) window.vmapFetched = {[style]: fetch(style)};
    const all = window.vmapWorkers = [];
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
    }
  };
})();
