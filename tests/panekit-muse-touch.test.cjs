const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const path=require('node:path');
const swift=fs.readFileSync(path.join(__dirname,'../src-tauri/plugins/account-session/ios/Sources/AccountWebViewController.swift'),'utf8');
const script=swift.split('private static let museRemoteTouchScript = #"""\n')[1].split('\n"""#')[0];
assert.equal((swift.match(/WKUserScript\(source: Self\.localizedMuseRemoteTouchScript, injectionTime: \.atDocumentStart, forMainFrameOnly: false\)/g)||[]).length,2);
function fixture(host,takeover=false,referrer='') {
  const listeners={},frames=new Map(),timers=[],events=[];
  let seq=1,now=10000;
  const regularControls='button,a,input,textarea,select,[contenteditable=true],[role=button],[role=tab]';
  function element(tag,txt='',rect={width:360,height:400,top:160,left:0,right:360,bottom:560}) {
    const attrs=new Set();
    return {tagName:tag,textContent:txt,childElementCount:0,children:[],parentElement:null,isConnected:true,
      getBoundingClientRect:()=>rect,getAttribute:()=>null,hasAttribute:n=>attrs.has(n),
      setAttribute:n=>attrs.add(n),removeAttribute:n=>attrs.delete(n),
      closest(sel){
        if(sel==='[data-pk-remote-touch]')return attrs.has('data-pk-remote-touch')?this:null;
        if(sel===regularControls || sel==='button,a,input,textarea,[contenteditable=true]')return ['BUTTON','INPUT','TEXTAREA','A'].includes(tag)?this:null;
        return null;
      },
      querySelectorAll:()=>[],querySelector:()=>null,matches:()=>false,
      contains(target){return target===this || this.children.includes(target);},
      dispatchEvent:e=>events.push({target:tag,...e}),attrs};
  }
  const screen=element('CANVAS'),overlay=element('DIV'),image=element('IMG'),normal=element('DIV','',{width:90,height:50,top:600,left:0,right:90,bottom:650});
  const parent=element('SECTION');parent.children=[screen,overlay];screen.parentElement=overlay.parentElement=parent;
  const toolbar=element('HEADER','',{width:360,height:100,top:5,left:0,right:360,bottom:105});
  const heading=element('SPAN','全由你掌控'),done=element('BUTTON','完成'),input=element('INPUT');
  heading.parentElement=toolbar;toolbar.children=[heading,done];toolbar.querySelectorAll=()=>[done];
  const tabs=element('DIV','',{width:360,height:50,top:110,left:0,right:360,bottom:160});
  const doc={referrer,createElement:()=>({isConnected:false,textContent:''}),documentElement:{appendChild:el=>el.isConnected=true},addEventListener(){},
    querySelectorAll(sel){
      if(sel.startsWith('canvas,video,img,'))return [screen,image];
      if(sel==='h1,h2,h3,[role="heading"],span,p,div')return takeover?[heading]:[];
      if(sel==='[role="tablist"]')return takeover?[tabs]:[];
      return [];
    }};
  const win={parent:null,addEventListener:(type,handler)=>(listeners[type]??=[]).push(handler)};
  win.parent=referrer?{}:win;
  class Event {constructor(type,args){this.type=type;Object.assign(this,args);}}
  const ctx={location:{hostname:host},document:doc,innerHeight:850,innerWidth:393,window:win,navigator:{maxTouchPoints:5},
    Date:{now:()=>now},getComputedStyle:()=>({display:'flex'}),MutationObserver:class{observe(){}},
    WheelEvent:Event,MouseEvent:Event,PointerEvent:Event,setTimeout:fn=>timers.push(fn),
    requestAnimationFrame:fn=>{const id=seq++;frames.set(id,fn);return id;},cancelAnimationFrame:id=>frames.delete(id)};
  vm.runInNewContext(script,ctx);
  function flush(){while(timers.length)timers.shift()();for(const [id,fn] of [...frames]){frames.delete(id);fn();}}
  function fire(type,target,x,y,extras={}){
    const t={identifier:1,clientX:x,clientY:y};
    const ev={target,clientX:x,clientY:y,pointerType:'touch',isPrimary:true,pointerId:5,button:0,
      touches:type==='touchend'?[]:[t],changedTouches:[t],cancelable:true,prevented:false,stopped:false,
      preventDefault(){this.prevented=true;},stopImmediatePropagation(){this.stopped=true;},...extras};
    for(const listener of listeners[type]||[]){listener(ev);if(ev.stopped)break;}return ev;
  }
  flush();return{screen,overlay,image,normal,toolbar,tabs,done,input,listeners,events,fire,flush,tick:ms=>{now+=ms;}};
}
function types(f){return f.events.map(e=>e.type);}
function swipe(f,target,source='pointer'){
  const [start,move,end]=source==='touch'?['touchstart','touchmove','touchend']:source==='mouse'?['mousedown','mousemove','mouseup']:['pointerdown','pointermove','pointerup'];
  assert.equal(f.fire(start,target,150,400).prevented,true,'hold down must not reach remote desktop');
  assert.equal(f.fire(move,target,150,397).prevented,true);
  assert.equal(f.events.length,0,'movement threshold sends no click or selection');
  f.fire(move,target,150,360);
  assert.deepEqual(types(f),['wheel']);
  assert.equal(f.events[0].deltaY,40);
  f.fire(move,target,150,350);f.fire(move,target,150,330);
  f.flush();assert.equal(f.events[1].deltaY,30);
  assert.equal(f.fire(end,target,150,330).prevented,true);
  assert.equal(f.fire('click',target,150,330).prevented,true);
  assert.deepEqual(types(f),['wheel','wheel'],'no mouse-down or ghost click');
}
let f=fixture('browserbase.com');
assert.ok(f.screen.attrs.has('data-pk-remote-touch'));
swipe(f,f.overlay); // transparent overlay is the actual input target
f=fixture('browserbase.com');swipe(f,f.screen,'touch');
f=fixture('browserbase.com');swipe(f,f.screen,'mouse');
f=fixture('muse.ai',true);
assert.ok(f.toolbar.attrs.has('data-pk-remote-toolbar'),'heading with Done but no Stop still works');
assert.ok(f.tabs.attrs.has('data-pk-remote-tabs'));
assert.ok(!f.done.attrs.has('data-pk-remote-row'));
assert.equal(f.fire('pointerdown',f.done,200,50).prevented,false,'Done keeps normal action');
assert.equal(f.fire('pointerdown',f.input,150,400).prevented,false,'native input retains focus');
for(const [x,y,dx,dy] of [[100,300,50,100],[200,500,-50,-100]]) {
  f.events.length=0;f.fire('pointerdown',f.screen,150,400);f.fire('pointermove',f.screen,x,y);f.fire('pointerup',f.screen,x,y);
  assert.equal(f.events[0].deltaX,dx);assert.equal(f.events[0].deltaY,dy);
}
f.events.length=0;f.fire('pointerdown',f.screen,100,250);f.fire('touchstart',f.screen,100,250);f.fire('pointerup',f.screen,100,250);f.fire('touchend',f.screen,100,250);
assert.deepEqual(types(f),['pointerdown','mousedown','pointerup','mouseup','click'],'one delayed tap, not duplicate pointer/touch clicks');
assert.equal(f.fire('click',f.screen,100,250).prevented,true);
f.tick(100);f.fire('pointerdown',f.screen,100,250);f.fire('pointerup',f.screen,100,250);
assert.equal(f.events.at(-1).type,'dblclick');
f.tick(500);f.events.length=0;f.fire('pointerdown',f.screen,100,250);f.tick(600);f.fire('pointerup',f.screen,100,250);
assert.equal(f.events.at(-1).type,'contextmenu');assert.equal(f.events[1].button,2);
f.events.length=0;f.fire('pointerdown',f.screen,100,250);f.fire('pointercancel',f.screen,100,250);
assert.equal(f.events.length,0,'cancel never clicks');
f.events.length=0;
f.fire('touchstart',f.screen,100,250);
f.fire('touchstart',f.screen,100,250,{touches:[{clientX:100,clientY:250},{clientX:200,clientY:250}]});
f.fire('touchmove',f.screen,100,250,{touches:[{clientX:80,clientY:250},{clientX:220,clientY:250}]});f.flush();
assert.equal(f.events[0].ctrlKey,true);assert.ok(f.events[0].deltaY<0);
f.fire('touchend',f.screen,100,250);assert.deepEqual(types(f),['wheel']);
const ordinary=fixture('muse.ai');
assert.equal(ordinary.fire('pointerdown',ordinary.screen,100,250).prevented,false);
assert.equal(ordinary.fire('touchstart',ordinary.normal,20,620).prevented,false);
assert.equal(ordinary.events.length,0);
const third=fixture('accounts.google.com');assert.equal(Object.keys(third.listeners).length,0);
const embedded=fixture('stream.example.net',false,'https://muse.ai/chat/abc');
assert.ok(embedded.screen.attrs.has('data-pk-remote-touch'));
console.log('PASS: pointer/touch/mouse, drag-select regression, overlay, both scroll directions, tap, double tap, long press, cancel, pinch, Done, input, normal page and auth isolation.');
