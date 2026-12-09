{{flutter_js}}
{{flutter_build_config}}
(async () => {
  const options = new URLSearchParams(location.search);
  const renderer = options.get('renderer');
  const config = renderer ? {renderer} : {};
  const workerURL = new URL('coi-worker.js', document.baseURI);
  const scope = new URL('./', workerURL);
  const marker = 'life-os-wasm-reload:' + scope.pathname;
  const ownController = () => navigator.serviceWorker.controller?.scriptURL === workerURL.href;
  // Server headers take priority. On a static host, one scoped reload obtains
  // equivalent COOP/COEP headers. Never loop or affect the main app.
  if (!crossOriginIsolated && options.get('isolation') !== 'off' &&
      'serviceWorker' in navigator && window.isSecureContext) {
    try {
      await navigator.serviceWorker.register(workerURL.href, {
        scope: scope.href, updateViaCache: 'none'
      });
      if (!ownController()) {
        await new Promise(resolve => {
          const finish = () => {
            navigator.serviceWorker.removeEventListener('controllerchange', changed);
            clearTimeout(timer);
            resolve();
          };
          const changed = () => { if (ownController()) finish(); };
          const timer = setTimeout(finish, 8000);
          navigator.serviceWorker.addEventListener('controllerchange', changed);
          if (ownController()) finish();
        });
      }
      if (ownController() && sessionStorage.getItem(marker) !== '1') {
        sessionStorage.setItem(marker, '1');
        location.reload();
        return;
      }
    } catch (error) {
      console.warn('Scoped isolation unavailable:', error);
    }
  }
  if (crossOriginIsolated) {
    try { sessionStorage.removeItem(marker); } catch {}
  }
  document.documentElement.dataset.labIsolation = String(crossOriginIsolated);
  console.info('LAB_ISOLATION', crossOriginIsolated);
  await _flutter.loader.load({config});
})();
