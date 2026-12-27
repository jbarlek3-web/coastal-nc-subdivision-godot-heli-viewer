// Touch flight controls for iPhone/iPad: visible D-pad + Land/Take Off.
// Dispatches WASD key events the Godot build already understands, so older
// exports (keyboard-only heli movement) become flyable on touch screens.
(function(){
  if(!('ontouchstart' in window) && !navigator.maxTouchPoints) return;
  var KEYS={w:{key:'w',code:'KeyW',keyCode:87},a:{key:'a',code:'KeyA',keyCode:65},
            s:{key:'s',code:'KeyS',keyCode:83},d:{key:'d',code:'KeyD',keyCode:68}};
  var ARROWS={w:{key:'ArrowUp',code:'ArrowUp',keyCode:38},a:{key:'ArrowLeft',code:'ArrowLeft',keyCode:37},
              s:{key:'ArrowDown',code:'ArrowDown',keyCode:40},d:{key:'ArrowRight',code:'ArrowRight',keyCode:39}};
  function send(type,k){
    sendOne(type,KEYS[k]);sendOne(type,ARROWS[k]);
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
  pad.style.cssText=css+'left:14px;bottom:300px;display:grid;grid-template-columns:56px 56px 56px;grid-template-rows:56px 56px;gap:6px;';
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
  function place(){pad.style.bottom=(window.innerHeight<500?'208px':'300px');}
  place();addEventListener('resize',place);addEventListener('orientationchange',place);
  document.body.appendChild(pad);
  var cta=document.createElement('button');cta.id='touch-land';cta.textContent='Land / Take Off';
  cta.style.cssText=css+'right:14px;bottom:172px;border:0;border-radius:999px;padding:16px 20px;background:#f97316;color:#0b1220;font:700 16px system-ui;box-shadow:0 4px 18px rgba(0,0,0,.45);-webkit-tap-highlight-color:transparent;';
  cta.addEventListener('touchend',function(e){
    e.preventDefault();
    var c=document.getElementById('canvas');if(!c)return;
    var r=c.getBoundingClientRect(),x=r.left+r.width/2,y=r.bottom-46;
    ['touchstart','touchend'].forEach(function(t){
      var touch=new Touch({identifier:99,target:c,clientX:x,clientY:y,pageX:x,pageY:y});
      c.dispatchEvent(new TouchEvent(t,{touches:t==='touchstart'?[touch]:[],changedTouches:[touch],bubbles:true,cancelable:true}));
    });
    ['mousedown','mouseup','click'].forEach(function(t){
      c.dispatchEvent(new MouseEvent(t,{clientX:x,clientY:y,button:0,bubbles:true,cancelable:true}));
    });
  },{passive:false});
  cta.addEventListener('contextmenu',function(e){e.preventDefault()});
  document.body.appendChild(cta);
  document.addEventListener('gesturestart',function(e){e.preventDefault()});
})();
