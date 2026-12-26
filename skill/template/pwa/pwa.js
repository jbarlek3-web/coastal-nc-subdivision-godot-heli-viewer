// Install prompt, offline badge, update toast, SW registration.
(function(){
  var script=document.currentScript;
  var swUrl=script.getAttribute('data-sw')||'sw.js';
  var standalone=matchMedia('(display-mode: fullscreen)').matches||matchMedia('(display-mode: standalone)').matches||navigator.standalone;
  var btn=document.createElement('button');btn.id='pwa-install';btn.textContent='Install flyover app';
  btn.style.cssText='position:fixed;right:14px;bottom:14px;z-index:99;display:none;background:#f97316;color:#0b1220;border:0;border-radius:999px;padding:12px 18px;font:600 15px system-ui;box-shadow:0 4px 18px rgba(0,0,0,.45);cursor:pointer';
  document.body.appendChild(btn);
  var deferred=null;
  addEventListener('beforeinstallprompt',function(e){e.preventDefault();deferred=e;if(!standalone)btn.style.display='block'});
  btn.onclick=function(){if(!deferred)return;deferred.prompt();deferred.userChoice.then(function(){deferred=null;btn.style.display='none'})};
  addEventListener('appinstalled',function(){btn.style.display='none'});
  var badge=document.createElement('div');badge.textContent='Offline — flying from cache';
  badge.style.cssText='position:fixed;left:14px;bottom:14px;z-index:99;display:none;background:rgba(11,18,32,.88);color:#f3efe1;border:1px solid #f97316;border-radius:999px;padding:8px 14px;font:600 13px system-ui';
  document.body.appendChild(badge);
  function net(){badge.style.display=navigator.onLine?'none':'block'}
  addEventListener('online',net);addEventListener('offline',net);net();
  if('serviceWorker' in navigator){
    navigator.serviceWorker.register(swUrl).then(function(reg){
      reg.addEventListener('updatefound',function(){
        var nw=reg.installing; if(!nw)return;
        nw.addEventListener('statechange',function(){
          if(nw.state==='installed'&&navigator.serviceWorker.controller){
            btn.textContent='Update ready — tap to reload';btn.style.display='block';
            btn.onclick=function(){nw.postMessage('SKIP_WAITING')};
          }});
      });
    }).catch(function(){});
    var reloaded=false;
    navigator.serviceWorker.addEventListener('controllerchange',function(){if(!reloaded){reloaded=true;location.reload()}});
    if(navigator.storage&&navigator.storage.persist)navigator.storage.persist();
  }
})();
