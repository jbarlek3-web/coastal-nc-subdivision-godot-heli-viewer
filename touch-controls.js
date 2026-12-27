// Touch flight controls for iPhone/iPad: visible lower-left D-pad.
// Land/Take Off is the in-scene bottom button; no duplicate overlay CTA.
// Dispatches WASD key events the Godot build already understands, so older
// exports (keyboard-only heli movement) become flyable on touch screens.
(function(){
  if(!('ontouchstart' in window) && !navigator.maxTouchPoints) return;
  var KEYS={w:{key:'w',code:'KeyW',keyCode:87},a:{key:'a',code:'KeyA',keyCode:65},
            s:{key:'s',code:'KeyS',keyCode:83},d:{key:'d',code:'KeyD',keyCode:68}};
  var ARROWS={w:{key:'ArrowUp',code:'ArrowUp',keyCode:38},a:{key:'ArrowLeft',code:'ArrowLeft',keyCode:37},
              s:{key:'ArrowDown',code:'ArrowDown',keyCode:40},d:{key:'ArrowRight',code:'ArrowRight',keyCode:39}};
  function send(type,k){
    // WASD only: arrow keys orbit/turn in older builds, which made the
    // helicopter travel sideways relative to its nose.
    sendOne(type,KEYS[k]);
  }
  function sendOne(type,o){
    var ev=new KeyboardEvent(type,{key:o.key,code:o.code,keyCode:o.keyCode,which:o.keyCode,bubbles:true,cancelable:true});
    var c=document.getElementById('canvas');
    if(c){c.focus&&c.focus();c.dispatchEvent(ev);}
    document.dispatchEvent(new KeyboardEvent(type,{key:o.key,code:o.code,keyCode:o.keyCode,which:o.keyCode,bubbles:true,cancelable:true}));
    window.dispatchEvent(new KeyboardEvent(type,{key:o.key,code:o.code,keyCode:o.keyCode,which:o.keyCode,bubbles:true,cancelable:true}));
  }
  var css='position:fixed;z-index:98;touch-action:none;-webkit-user-select:none;user-select:none;-webkit-touch-callout:none;';
  var pad=document.createElement('div');pad.id='touch-dpad';pad.setAttribute('aria-label','Flight D-pad');
  pad.style.cssText=css+'left:12px;bottom:104px;display:grid;grid-template-columns:56px 56px 56px;grid-template-rows:56px 56px;gap:6px;';
  function btn(label,k,col,row){
    var b=document.createElement('button');b.textContent=label;b.dataset.key=k;
    b.style.cssText='grid-column:'+col+';grid-row:'+row+';width:56px;height:56px;border-radius:14px;border:1px solid rgba(249,115,22,.8);background:rgba(11,18,32,.72);color:#fff;font:700 20px system-ui;touch-action:none;-webkit-user-select:none;user-select:none;-webkit-tap-highlight-color:transparent;';
    var timer=null;
    function down(e){e.preventDefault();b.style.background='rgba(249,115,22,.85)';send('keydown',k);
      clearInterval(timer);timer=setInterval(function(){send('keydown',k)},120);}
    function up(e){if(e)e.preventDefault();b.style.background='rgba(11,18,32,.72)';clearInterval(timer);send('keyup',k);}
    b.addEventListener('touchstart',down,{passive:false});
    b.addEventListener('touchend',up,{passive:false});
    b.addEventListener('touchcancel',up,{passive:false});
    b.addEventListener('mousedown',down);b.addEventListener('mouseup',up);b.addEventListener('mouseleave',function(){if(timer)up()});
    b.addEventListener('contextmenu',function(e){e.preventDefault()});
    return b;
  }
  pad.appendChild(btn('\u25B2','w',2,1));
  pad.appendChild(btn('\u25C0','a',1,2));
  pad.appendChild(btn('\u25BC','s',2,2));
  pad.appendChild(btn('\u25B6','d',3,2));
  function place(){var land=window.innerWidth>window.innerHeight;pad.style.bottom='calc(env(safe-area-inset-bottom, 0px) + '+(land?76:104)+'px)';}
  place();addEventListener('resize',place);addEventListener('orientationchange',place);
  document.body.appendChild(pad);
  // Template builds publish window.__viewer and have an in-canvas D-pad
  // (with nose-into-travel yaw); remove this overlay there to avoid a
  // duplicate pad. Older exports without __viewer keep the overlay.
  var tries=0;var iv=setInterval(function(){tries++;
    if(window.__viewer){pad.remove();clearInterval(iv);}
    else if(tries>240)clearInterval(iv);},500);
  document.addEventListener('gesturestart',function(e){e.preventDefault()});
})();
