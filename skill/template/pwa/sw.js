// Helicopter Parcel Viewer PWA service worker.
// Cache-first for the Godot engine/scene assets (wasm ~31 MB, pck varies):
// after the first online load, flights run offline. make_pwa.py stamps a
// per-parcel cache name (heli-pwa-<parcel-slug>-vN) at export; bump the
// version (--version in make_pwa.py) to ship an update. Activation deletes
// only this parcel's older caches -- never other parcels'/apps' caches on
// the same origin.
const CACHE_PREFIX='heli-pwa-__PARCEL_SLUG__-';
const VERSION=CACHE_PREFIX+'v__CACHE_VERSION__';
const SHELL=['./','./index.html','./manifest.webmanifest','./pwa.js','./touch-controls.js','./icons/apple-touch-icon.png','./icons/icon-192.png','./icons/icon-512.png','./icons/icon-maskable-512.png','./icons/icon-512.svg','./index.js','./index.wasm','./index.pck','./index.png','./index.audio.worklet.js','./index.audio.position.worklet.js'];
async function putBuffered(cache,req,res){const buf=await res.clone().arrayBuffer();await cache.put(req,new Response(buf,{status:res.status,headers:res.headers}))}
self.addEventListener('install',e=>{e.waitUntil(caches.open(VERSION).then(c=>Promise.allSettled(SHELL.map(async u=>{const r=await fetch(u);if(r.ok)await putBuffered(c,u,r)}))))});
self.addEventListener('activate',e=>{e.waitUntil(Promise.all([caches.keys().then(ks=>Promise.all(ks.filter(k=>k.startsWith(CACHE_PREFIX)&&k!==VERSION).map(k=>caches.delete(k)))),self.clients.claim()]))});
self.addEventListener('message',e=>{if(e.data==='SKIP_WAITING')self.skipWaiting()});
const ASSET=/\.(wasm|pck|js|png|jpg|jpeg|svg|webmanifest|b64\.\d+)$/;
self.addEventListener('fetch',e=>{
  const req=e.request; if(req.method!=='GET')return;
  const url=new URL(req.url); if(url.origin!==location.origin)return;
  if(req.mode==='navigate'){
    e.respondWith(fetch(req).then(r=>{const c=r.clone();caches.open(VERSION).then(k=>k.put(req,c));return r})
      .catch(()=>caches.open(VERSION).then(c=>c.match(req,{ignoreSearch:true}).then(m=>m||c.match('./index.html')))));
    return;
  }
  if(ASSET.test(url.pathname)){
    e.respondWith(caches.open(VERSION).then(c=>c.match(req,{ignoreSearch:true})).then(m=>m||fetch(req).then(r=>{
      if(r.ok){caches.open(VERSION).then(k=>putBuffered(k,req,r)).catch(()=>{})} return r;})));
  }
});
