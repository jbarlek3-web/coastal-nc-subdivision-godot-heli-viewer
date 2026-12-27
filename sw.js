// Helicopter Parcel Viewer PWA service worker.
// Cache-first for the Godot engine/scene assets (wasm ~31 MB, pck varies):
// after the first online load, flights run offline. Bump VERSION to update.
const VERSION='heli-pwa-v2';
const SHELL=['./','./index.html','./manifest.webmanifest','./pwa.js','./touch-controls.js','./icons/icon-192.svg','./icons/icon-512.svg','./index.js','./index.wasm','./index.pck','./index.png','./index.audio.worklet.js','./index.audio.position.worklet.js','./johnston-161400-07-4875/','./johnston-161400-07-4875/index.html','./johnston-161400-07-4875/manifest.webmanifest','./johnston-161400-07-4875/index.js','./johnston-161400-07-4875-src/index.pck.b64.00'];
async function putBuffered(cache,req,res){const buf=await res.clone().arrayBuffer();await cache.put(req,new Response(buf,{status:res.status,headers:res.headers}))}
self.addEventListener('install',e=>{e.waitUntil(caches.open(VERSION).then(c=>Promise.allSettled(SHELL.map(async u=>{const r=await fetch(u);if(r.ok)await putBuffered(c,u,r)}))))});
self.addEventListener('activate',e=>{e.waitUntil(Promise.all([caches.keys().then(ks=>Promise.all(ks.filter(k=>k!==VERSION).map(k=>caches.delete(k)))),self.clients.claim()]))});
self.addEventListener('message',e=>{if(e.data==='SKIP_WAITING')self.skipWaiting()});
const ASSET=/\.(wasm|pck|js|png|jpg|jpeg|svg|webmanifest|b64\.\d+)$/;
self.addEventListener('fetch',e=>{
  const req=e.request; if(req.method!=='GET')return;
  const url=new URL(req.url); if(url.origin!==location.origin)return;
  if(req.mode==='navigate'){
    e.respondWith(fetch(req).then(r=>{const c=r.clone();caches.open(VERSION).then(k=>k.put(req,c));return r})
      .catch(()=>caches.match(req,{ignoreSearch:true}).then(m=>m||caches.match('./index.html'))));
    return;
  }
  if(ASSET.test(url.pathname)){
    e.respondWith(caches.match(req,{ignoreSearch:true}).then(m=>m||fetch(req).then(r=>{
      if(r.ok){caches.open(VERSION).then(k=>putBuffered(k,req,r)).catch(()=>{})} return r;})));
  }
});
