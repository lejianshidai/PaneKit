const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const path=require('node:path');
const swift=fs.readFileSync(path.join(__dirname,'../src-tauri/plugins/account-session/ios/Sources/AccountWebViewController.swift'),'utf8');
const script=swift.split('private static let museRemoteTouchScript = #"""\n')[1].split('\n"""#')[0];
assert.equal((swift.match(/WKUserScript\(source: Self\.museRemoteTouchScript, injectionTime: \.atDocumentStart, forMainFrameOnly: false\)/g)||[]).length,2);
function fixture(host, takeover=false) {
  const listeners={}, frames=new Map(), timers=[], wheel=[];
  let seq=1;
  function element(tag,txt='',rect={width:360,height:400,top:100,left:0,right:360,bottom:500}) {
    const attrs=new Set();
    return { tagName:tag, textContent:txt, childElementCount:0, children:[], parentElement:null, isConnected:true,
      getBoundingClientRect:()=>rect, getAttribute:()=>null, hasAttribute:n=>attrs.has(n),
      setAttribute:n=>attrs.add(n), removeAttribute:n=>attrs.delete(n), closest(sel){return sel==='[data-pk-remote-touch]' && attrs.has('data-pk-remote-touch')?this:null;},
      querySelectorAll:()=>[], querySelector:()=>null, matches:()=>false,
      contains(target){return target===this;}, dispatchEvent:e=>wheel.push(e),
      attrs };
  }
  const screen=element('CANVAS'), image=element('IMG'), normal=element('DIV');
  const toolbar=element('DIV','',{width:360,height:100,top:5,left:0,right:360,bottom:105});
  const heading=element('SPAN','全由你掌控'), stop=element('BUTTON','停止'), done=element('BUTTON','完成');
  heading.parentElement=toolbar;
  toolbar.children=[heading,stop,done];
  toolbar.querySelectorAll=()=>[stop,done];
  const tabs=element('DIV','',{width:360,height:55,top:110,left:0,right:360,bottom:165});
  const doc={
    createElement:()=>({isConnected:false,textContent:''}),documentElement:{appendChild:el=>el.isConnected=true},
    addEventListener(){},
    querySelectorAll(sel) {
      if(sel==='canvas,video,img,[role="application"]')return [screen,image];
      if(sel==='h1,h2,h3,[role="heading"],span,p,div')return takeover?[heading]:[];
      if(sel==='[role="tablist"]')return takeover?[tabs]:[];
      return [];
    }
  };
  const ctx={location:{hostname:host},document:doc,innerHeight:850,innerWidth:393,
    window:{addEventListener:(type,handler)=>listeners[type]=handler}, getComputedStyle:()=>({display:'flex'}),
    MutationObserver:class {observe(){}}, WheelEvent:class {constructor(type,args){this.type=type;Object.assign(this,args);}},
    setTimeout:fn=>timers.push(fn),requestAnimationFrame:fn=>{const id=seq++;frames.set(id,fn);return id;},cancelAnimationFrame:id=>frames.delete(id)};
  vm.runInNewContext(script,ctx);
  function flush() {while(timers.length)timers.shift()();for(const [id,fn] of [...frames]){frames.delete(id);fn();}}
  function fire(type,target,x,y,touches=1) {
    const ev={target,touches:Array.from({length:touches},(_,i)=>({identifier:i+1,clientX:x,clientY:y})),cancelable:true,
      prevented:false,stopped:false,preventDefault(){this.prevented=true;},stopImmediatePropagation(){this.stopped=true;}};
    listeners[type]?.(ev);return ev;
  }
  flush();return {screen,image,normal,toolbar,tabs,stop,done,listeners,wheel,fire,flush};
}
const remote=fixture('browserbase.com');
assert.ok(remote.screen.attrs.has('data-pk-remote-touch'));
assert.ok(!remote.image.attrs.has('data-pk-remote-touch'));
assert.equal(remote.fire('touchstart',remote.screen,100,300).prevented,false);
assert.equal(remote.fire('touchmove',remote.screen,100,296).prevented,false);
assert.equal(remote.fire('touchmove',remote.screen,100,260).prevented,true);
assert.equal(remote.wheel.length,1,'first meaningful swipe is immediate');
assert.equal(remote.wheel[0].deltaY,40,'upward finger movement scrolls down');
remote.fire('touchmove',remote.screen,100,250);
remote.fire('touchmove',remote.screen,100,230);
assert.equal(remote.wheel.length,1,'subsequent rapid events are coalesced');
remote.flush();
assert.equal(remote.wheel.length,2);
assert.equal(remote.wheel[1].deltaY,30);
assert.equal(remote.fire('touchend',remote.screen,100,230,0).prevented,true);
assert.equal(remote.fire('click',remote.screen,100,230).prevented,true,'no accidental click after swipe');
remote.fire('touchstart',remote.screen,100,100);
assert.equal(remote.fire('touchend',remote.screen,100,100,0).prevented,false,'tap remains native');
assert.equal(remote.fire('click',remote.screen,100,100).prevented,false);
remote.fire('touchstart',remote.screen,100,300);
remote.fire('touchmove',remote.screen,100,260,2);
assert.equal(remote.wheel.length,2,'multi-touch is not converted to scrolling');
const ordinary=fixture('muse.ai');
assert.ok(!ordinary.screen.attrs.has('data-pk-remote-touch'));
ordinary.fire('touchstart',ordinary.screen,100,300);
ordinary.fire('touchmove',ordinary.screen,100,260);
assert.equal(ordinary.wheel.length,0,'standard Muse page is not hijacked');
const takeover=fixture('muse.ai',true);
assert.ok(takeover.toolbar.attrs.has('data-pk-remote-toolbar'));
assert.ok(takeover.tabs.attrs.has('data-pk-remote-tabs'));
assert.ok(!takeover.stop.attrs.has('data-pk-remote-row')&&!takeover.done.attrs.has('data-pk-remote-row'),'stop/done are not modified');
assert.ok(takeover.screen.attrs.has('data-pk-remote-touch'));
const thirdParty=fixture('accounts.google.com');
assert.equal(Object.keys(thirdParty.listeners).length,0,'unrelated sign-in page is untouched');
console.log('PASS: Muse takeover toolbar, immediate wheel, frame-coalescing, scroll-versus-tap, pinch, unrelated pages untouched.');
