// Optional integration test: npm run build; use Playwright Chromium with a local mock Tauri state.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),{chromium}=require('playwright');
const root=path.resolve(__dirname,'../dist');
const state={platform:'ios',stateVersion:1,providers:[{id:'muse',name:'Muse',shortName:'Muse',enabled:true,statusText:'',entryUrl:'https://muse.ai/',homepageUrl:'https://muse.ai/',callbackOrigins:[],verifiedMethods:[]}],accounts:[],selectedProviderId:'muse',activeAccount:null,switchingAccount:null,warmAccounts:[],lastCommitted:null,pendingCleanup:[],conflicts:[],notice:null,modalActive:false,settings:{minimizeToTray:false,globalShortcut:'',autoApprove:false,isolateSameProxyKeepAlive:false,silentSyncIntervalMins:15,translationEngine:'free',translationTargetLang:'en',translationSecondaryLang:'en',replyNotificationEnabled:true,replySoundEnabled:true},globalShortcutActive:false,globalShortcutError:null,groupChats:[],activeGroupId:null,externalAgents:[],proxyPools:[],accountErrors:[],customProviders:[],promptTemplates:[],notes:[]};
(async()=>{
const browser=await chromium.launch({headless:true,...(process.env.PANEKIT_CHROMIUM_EXECUTABLE?{executablePath:process.env.PANEKIT_CHROMIUM_EXECUTABLE}:{}),args:['--no-sandbox']});
try{
const errors=[];
for(const [width,height] of [[393,852]]){
for(const lang of ['zh-CN','en'])for(const theme of ['light']){
 const ctx=await browser.newContext({viewport:{width,height},deviceScaleFactor:1,isMobile:true,hasTouch:true,colorScheme:theme,locale:lang});
 await ctx.addInitScript(({state,lang})=>{
   localStorage.setItem('maam_language',lang); window.webkit={messageHandlers:{maamNativeChrome:{postMessage:data=>window.lastNative=data}}}; window.updateAvailable=true;
   let n=0;const callbacks=new Map();
   window.__TAURI_INTERNALS__={metadata:{currentWindow:{label:'main'},currentWebview:{windowLabel:'main',label:'main'}},transformCallback:f=>{callbacks.set(++n,f);return n},unregisterCallback:n=>callbacks.delete(n),convertFileSrc:p=>p,invoke:async(cmd,args)=>{
    if(cmd==='get_manager_state')return state;
    if(cmd==='check_for_updates')return {currentVersion:'2.8.9',latestVersion:window.updateAvailable?'2.9.0':'2.8.9',hasUpdate:window.updateAvailable,releaseNotes:'Test release',downloadUrl:'https://github.com/lejianshidai/PaneKit/releases/download/v2.9.0/PaneKit-V2.9.0-Unsigned.ipa',releasePageUrl:'https://github.com/lejianshidai/PaneKit/releases/tag/v2.9.0',size:20000000};
    if(cmd==='plugin:event|listen')return ++n;
    if(/get_.*(version|language)/.test(cmd))return '2.8.1';
    if(/get_.*(history|templates|notes|logs|messages|agents|status|channels)/.test(cmd))return [];
    if(cmd==='update_settings'||cmd==='set_settings')return state;
    return null;
   }};
   window.__TAURI_EVENT_PLUGIN_INTERNALS__={unregisterListener(){}};
 },{state,lang});
 await ctx.route('**/*',r=>{
  const u=new URL(r.request().url());if(u.origin!=='https://panekit.test')return r.abort();
  const f=path.resolve(root,'.'+(u.pathname==='/'?'/index.html':decodeURIComponent(u.pathname)));
  if(!f.startsWith(root)||!fs.existsSync(f))return r.fulfill({status:404});
  const ext=path.extname(f);return r.fulfill({status:200,contentType:({'.html':'text/html; charset=utf-8','.js':'text/javascript','.css':'text/css','.svg':'image/svg+xml','.jpg':'image/jpeg','.png':'image/png'})[ext]||'application/octet-stream',body:fs.readFileSync(f)});
 });
 const page=await ctx.newPage();page.on('pageerror',err=>errors.push(String(err)));
 await page.goto('https://panekit.test/',{timeout:10000});
 await page.locator('.wx-mobile').waitFor({timeout:12000});
 await page.locator('.pk-nav-update-dot').waitFor({state:'attached',timeout:10000});
 await page.waitForFunction(()=>window.lastNative?.tabs?.some(t=>t.updateBadge));
 await page.locator('[data-mobile-tab="tools"]').first().evaluate(e=>e.click());
 assert.match(await page.locator('#check-update-btn').innerText(),/2\.9\.0/);
 assert.doesNotMatch(await page.locator('#check-update-btn').innerText(),/2\.8\.9/);
 assert(await page.locator('#check-update-btn .pk-version-dot').isVisible());
 await page.locator('#check-update-btn').click();
 assert.match(await page.locator('.update-version-row').innerText(),/2.9.0/);
 await page.evaluate(()=>window.updateAvailable=false);
 // Open update again and confirm a fresh up-to-date result clears both badges.
 await page.locator('#modal-cancel-btn').click();
 await page.locator('#check-update-btn').click();
 await page.locator('#update-recheck-btn').waitFor({timeout:10000});
 await page.locator('#modal-cancel-btn').click();
 await page.waitForFunction(()=>!document.querySelector('.pk-version-dot')&&!document.querySelector('.pk-nav-update-dot'));
 assert.match(await page.locator('#check-update-btn').innerText(),/2\.8\.9/);
 assert.doesNotMatch(await page.locator('#check-update-btn').innerText(),/2\.9\.0/);
 await page.waitForFunction(()=>window.lastNative?.tabs?.length===3&&!window.lastNative.tabs.some(t=>t.updateBadge));
 console.log('Update red dot and native bridge PASS',lang);
 await ctx.close();
}
}
console.log('page errors',errors);assert(!errors.length,JSON.stringify(errors));console.log('Browser UI regression passed');
}finally{await browser.close();}
})().catch(err=>{console.error(err);process.exitCode=1});
