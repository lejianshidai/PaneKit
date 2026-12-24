// Optional integration test: npm run build; use Playwright Chromium with a local mock Tauri state.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),{chromium}=require('playwright');
const root=path.resolve(__dirname,'../dist');
const state={platform:'ios',stateVersion:1,providers:[{id:'muse',name:'Muse',shortName:'Muse',enabled:true,statusText:'',entryUrl:'https://muse.ai/',homepageUrl:'https://muse.ai/',callbackOrigins:[],verifiedMethods:[]}],accounts:[],selectedProviderId:'muse',activeAccount:null,switchingAccount:null,warmAccounts:[],lastCommitted:null,pendingCleanup:[],conflicts:[],notice:null,modalActive:false,settings:{minimizeToTray:false,globalShortcut:'',autoApprove:false,isolateSameProxyKeepAlive:false,silentSyncIntervalMins:15,translationEngine:'free',translationTargetLang:'en',translationSecondaryLang:'en',replyNotificationEnabled:true,replySoundEnabled:true},globalShortcutActive:false,globalShortcutError:null,groupChats:[],activeGroupId:null,externalAgents:[],proxyPools:[],accountErrors:[],customProviders:[],promptTemplates:[],notes:[]};
(async()=>{
const browser=await chromium.launch({headless:true,...(process.env.PANEKIT_CHROMIUM_EXECUTABLE?{executablePath:process.env.PANEKIT_CHROMIUM_EXECUTABLE}:{}),args:['--no-sandbox']});
try{
const errors=[];
for(const [width,height] of [[320,568],[393,852]]){
for(const lang of ['zh-CN','en','ja','ko'])for(const theme of ['light','dark']){
 const ctx=await browser.newContext({viewport:{width,height},deviceScaleFactor:1,isMobile:true,hasTouch:true,colorScheme:theme,locale:lang});
 await ctx.addInitScript(({state})=>{
   let n=0;const callbacks=new Map();
   window.__TAURI_INTERNALS__={metadata:{currentWindow:{label:'main'},currentWebview:{windowLabel:'main',label:'main'}},transformCallback:f=>{callbacks.set(++n,f);return n},unregisterCallback:n=>callbacks.delete(n),convertFileSrc:p=>p,invoke:async(cmd,args)=>{
    if(cmd==='set_app_language'){window.nativeLang=args.language;return null;} if(cmd==='get_manager_state')return state;
    if(cmd==='mark_manager_ui_painted'){window.isPainted=true;return null;}
    if(cmd==='plugin:event|listen')return ++n;
    if(/get_.*(version|language)/.test(cmd))return '2.8.7';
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
 const welcome=page.locator('.pk-language-welcome');await welcome.waitFor({timeout:12000});
 assert.equal(await page.locator('[role="radio"]').count(),4);
 assert.equal(await page.locator('[aria-checked="true"]').getAttribute('data-pk-welcome-language'),lang);
 await page.waitForFunction(()=>window.isPainted===true);
 assert.equal(await page.locator('.wx-mobile').count(),0);
 assert.equal(await page.evaluate(()=>localStorage.getItem('maam_language')),null);
 const report=await page.evaluate(()=>{const w=document.querySelector('.pk-language-welcome'),button=document.querySelector('#pk-language-continue');return {overflow:w.scrollWidth-w.clientWidth,buttonBottom:button.getBoundingClientRect().bottom,buttonHeight:button.getBoundingClientRect().height,body:innerHeight,keyboard:document.activeElement.tagName,radioHeights:[...document.querySelectorAll('[role=radio]')].map(x=>x.getBoundingClientRect().height)}});
 assert(report.overflow<=1&&report.buttonBottom<=report.body&&report.buttonHeight>=44&&report.radioHeights.every(h=>h>=44)&&report.keyboard!=='INPUT',JSON.stringify(report));
 const picked=lang==='ko'?'en':'ko';
 await page.locator('[data-pk-welcome-language="'+picked+'"]').tap();
 assert.equal(await page.locator('[aria-checked="true"]').getAttribute('data-pk-welcome-language'),picked);
 assert.equal(await page.evaluate(()=>localStorage.getItem('maam_language')),null);
 if(width===393&&theme==='light'&&lang==='zh-CN')await page.screenshot({path:'/tmp/pk287-first-launch.png'});
 await page.locator('#pk-language-continue').tap();
 await page.locator('.wx-mobile').waitFor({timeout:12000});
 await page.waitForFunction(l=>document.documentElement.lang===l&&window.nativeLang===l,picked);
 assert.equal(await page.evaluate(()=>localStorage.getItem('maam_language')),picked);
 await page.reload();await page.locator('.wx-mobile').waitFor({timeout:12000});
 assert.equal(await welcome.count(),0);assert.equal(await page.locator('html').getAttribute('lang'),picked);
 await page.locator('[data-mobile-tab="tools"],[data-tab="tools"]').first().click();
 await page.locator('#pk-language-btn').click();await page.locator('#modal-language-select').waitFor();
 assert.equal(await page.locator('#modal-language-select').inputValue(),picked);
 await page.locator('#modal-language-select').selectOption(lang);
 await page.waitForFunction(l=>document.documentElement.lang===l&&window.nativeLang===l,lang);
 assert.equal(await page.evaluate(()=>localStorage.getItem('maam_language')),lang);
 console.log('PASS',width,lang,theme,'welcome, selection, explicit confirmation, native sync, reload, settings shortcut');
 await ctx.close();
}
}
assert.deepEqual(errors,[]);console.log('All first launch language regressions passed');
}finally{await browser.close();}
})().catch(err=>{console.error(err);process.exitCode=1});
