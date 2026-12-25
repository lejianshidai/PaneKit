// Optional integration test: npm run build; use Playwright Chromium with a local mock Tauri state.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),{chromium}=require('playwright');
const root=path.resolve(__dirname,'../dist');
const state={platform:'ios',stateVersion:1,providers:[{id:'muse',name:'Muse',shortName:'Muse',enabled:true,statusText:'',entryUrl:'https://muse.ai/',homepageUrl:'https://muse.ai/',callbackOrigins:[],verifiedMethods:[]}],accounts:[],selectedProviderId:'muse',activeAccount:null,switchingAccount:null,warmAccounts:[],lastCommitted:null,pendingCleanup:[],conflicts:[],notice:null,modalActive:false,settings:{minimizeToTray:false,globalShortcut:'',autoApprove:false,isolateSameProxyKeepAlive:false,silentSyncIntervalMins:15,translationEngine:'free',translationTargetLang:'en',translationSecondaryLang:'en',replyNotificationEnabled:true,replySoundEnabled:true},globalShortcutActive:false,globalShortcutError:null,groupChats:[],activeGroupId:null,externalAgents:[],proxyPools:[],accountErrors:[],customProviders:[],promptTemplates:[],notes:[]};
(async()=>{
const browser=await chromium.launch({headless:true,...(process.env.PANEKIT_CHROMIUM_EXECUTABLE?{executablePath:process.env.PANEKIT_CHROMIUM_EXECUTABLE}:{}),args:['--no-sandbox']});
try{
const errors=[];
for(const [width,height] of [[320,568],[393,852],[430,932]]){
 for(const theme of ['light','dark']){
 const ctx=await browser.newContext({viewport:{width,height},deviceScaleFactor:1,isMobile:true,hasTouch:true,colorScheme:theme,locale:'en'});
 await ctx.addInitScript(({state})=>{
   localStorage.setItem('maam_language','en');
   let n=0;const callbacks=new Map();
   window.__TAURI_INTERNALS__={metadata:{currentWindow:{label:'main'},currentWebview:{windowLabel:'main',label:'main'}},transformCallback:f=>{callbacks.set(++n,f);return n},unregisterCallback:n=>callbacks.delete(n),convertFileSrc:p=>p,invoke:async(cmd,args)=>{
    if(cmd==='get_manager_state')return state;
    if(cmd==='plugin:event|listen')return ++n;
    if(/get_.*(version|language)/.test(cmd))return '2.8.8';
    if(/get_.*(history|templates|notes|logs|messages|agents|status|channels)/.test(cmd))return [];
    if(cmd==='update_settings'||cmd==='set_settings')return state;
    return null;
   }};
   window.__TAURI_EVENT_PLUGIN_INTERNALS__={unregisterListener(){}};
 },{state});
 await ctx.route('**/*',r=>{
  const u=new URL(r.request().url());if(u.origin!=='https://panekit.test')return r.abort();
  const f=path.resolve(root,'.'+(u.pathname==='/'?'/index.html':decodeURIComponent(u.pathname)));
  if(!f.startsWith(root)||!fs.existsSync(f))return r.fulfill({status:404});
  const ext=path.extname(f);return r.fulfill({status:200,contentType:({'.html':'text/html; charset=utf-8','.js':'text/javascript','.css':'text/css','.svg':'image/svg+xml','.jpg':'image/jpeg','.png':'image/png'})[ext]||'application/octet-stream',body:fs.readFileSync(f)});
 });
 const page=await ctx.newPage();page.on('pageerror',err=>errors.push(String(err)));
 await page.goto('https://panekit.test/',{timeout:10000});
 await page.locator('.wx-mobile').waitFor({timeout:12000});
 const edge=page.locator('.ios-edge-swipe'),panel=page.locator('#ios-drawer-panel');await edge.waitFor();
 const e=await edge.boundingBox();const x=e.x+e.width-3,y=e.y+Math.min(e.height/2,180);
 const cdp=await ctx.newCDPSession(page);
 const touch=(type,x,y)=>cdp.send('Input.dispatchTouchEvent',{type,touchPoints:type==='touchEnd'||type==='touchCancel'?[]:[{x,y,id:1}]});
 const measure=async()=>panel.evaluate(async p=>{ await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve))); return {translate:new DOMMatrix(getComputedStyle(p).transform).m41,width:p.getBoundingClientRect().width}; });
 const start=async()=>{await touch('touchStart',x,y);await touch('touchMove',x-24,y);await panel.waitFor();};
 await start();
 let a=await measure();assert(Math.abs(a.width-a.translate-24)<4,JSON.stringify(a));
 await touch('touchMove',x-90,y);let b=await measure();assert(Math.abs(b.width-b.translate-90)<4,JSON.stringify(b));
 await touch('touchMove',x-40,y);let c=await measure();assert(Math.abs(c.width-c.translate-40)<4,JSON.stringify(c));
 await page.waitForTimeout(170);await touch('touchEnd',x-40,y);await panel.waitFor({state:'detached'});
 await start();await touch('touchMove',x-Math.round(width*.55),y);await touch('touchEnd',0,y);await page.waitForTimeout(250);
 await panel.waitFor();a=await measure();assert(Math.abs(a.translate)<2,JSON.stringify(a));
 const box=await panel.boundingBox(),cx=box.x+18,cy=box.y+75;
 await touch('touchStart',cx,cy);await touch('touchMove',cx+50,cy);a=await measure();assert(Math.abs(a.translate-50)<4,JSON.stringify(a));
 await touch('touchMove',cx+105,cy);b=await measure();assert(Math.abs(b.translate-105)<4,JSON.stringify(b));
 await touch('touchMove',cx+25,cy);await page.waitForTimeout(150);await touch('touchEnd',cx+25,cy);await page.waitForTimeout(240);assert(Math.abs((await measure()).translate)<2);
 await touch('touchStart',cx,cy);await touch('touchMove',Math.min(width-2,cx+Math.round(width*.5)),cy);await touch('touchEnd',0,cy);await panel.waitFor({state:'detached'});
 await start();await touch('touchCancel',0,0);await panel.waitFor({state:'detached'});
 console.log('PASS',width,theme,'tracked open/close before release, reversed drag, slow cancel, settle, cancelled pointer');
 await ctx.close();
 }
}
assert.deepEqual(errors,[]);console.log('Interactive drawer regression passed');
}finally{await browser.close();}
})().catch(err=>{console.error(err);process.exitCode=1});
