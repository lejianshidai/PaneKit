// Optional integration test: npm run build; use Playwright Chromium with a local mock Tauri state.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),{chromium}=require('playwright');
const root=path.resolve(__dirname,'../dist');
const state={platform:'ios',stateVersion:1,providers:[{id:'muse',name:'Muse',shortName:'Muse',enabled:true,statusText:'',entryUrl:'https://muse.ai/',homepageUrl:'https://muse.ai/',callbackOrigins:[],verifiedMethods:[]}],accounts:[],selectedProviderId:'muse',activeAccount:null,switchingAccount:null,warmAccounts:[],lastCommitted:null,pendingCleanup:[],conflicts:[],notice:null,modalActive:false,settings:{minimizeToTray:false,globalShortcut:'',autoApprove:false,isolateSameProxyKeepAlive:false,silentSyncIntervalMins:15,translationEngine:'free',translationTargetLang:'en',translationSecondaryLang:'en',replyNotificationEnabled:true,replySoundEnabled:true},globalShortcutActive:false,globalShortcutError:null,groupChats:[],activeGroupId:null,externalAgents:[],proxyPools:[],accountErrors:[],customProviders:[],promptTemplates:[],notes:[]};
(async()=>{
const browser=await chromium.launch({headless:true,...(process.env.PANEKIT_CHROMIUM_EXECUTABLE?{executablePath:process.env.PANEKIT_CHROMIUM_EXECUTABLE}:{}),args:['--no-sandbox']});
try{
const errors=[];
for(const [width,height] of [[320,568],[393,852]]){
for(const lang of ['ja','ko'])for(const theme of ['light','dark']){
 const ctx=await browser.newContext({viewport:{width,height},deviceScaleFactor:1,isMobile:true,hasTouch:true,colorScheme:theme,locale:lang});
 await ctx.addInitScript(({state,lang})=>{
   if(!localStorage.getItem('maam_language'))localStorage.setItem('maam_language',lang);
   let n=0;const callbacks=new Map();
   window.__TAURI_INTERNALS__={metadata:{currentWindow:{label:'main'},currentWebview:{windowLabel:'main',label:'main'}},transformCallback:f=>{callbacks.set(++n,f);return n},unregisterCallback:n=>callbacks.delete(n),convertFileSrc:p=>p,invoke:async(cmd,args)=>{
    if(cmd==='set_app_language'){window.nativeLang=args.language;return null;} if(cmd==='get_manager_state')return state;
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
 const nav=page.locator('[data-mobile-tab="tools"],[data-tab="tools"]').first();
 if(!await nav.count()){console.log('NAV',await page.locator('body').innerText(),await page.locator('nav').innerHTML());throw Error('no tools navigation');}
 await nav.click();
 await page.locator('#settings-btn').click();
 await page.locator('.settings-modal-card').waitFor();
 assert.equal(await page.locator('html').getAttribute('lang'),lang);
 assert.equal(await page.locator('#modal-language-select').inputValue(),lang);
 assert.equal(await page.locator('#modal-language-select option').count(),4);
 assert((await page.locator('.settings-modal-card').innerText()).includes(lang==='ja'?'言語':'언어'));
 assert.equal(await page.evaluate(()=>window.nativeLang),lang);
 const newLang=lang==='ja'?'ko':'ja';
 await page.locator('#modal-language-select').selectOption(newLang);
 await page.waitForFunction(l=>document.documentElement.lang===l&&window.nativeLang===l,newLang);
 assert.equal(await page.evaluate(()=>localStorage.getItem('maam_language')),newLang);
 await page.locator('#modal-language-select').selectOption(lang);
 await page.waitForFunction(l=>document.documentElement.lang===l&&window.nativeLang===l,lang);
 const navBox=await page.evaluate(()=>{const row=document.querySelector('.settings-tabs'),r=row.getBoundingClientRect();return {count:row.children.length,overflow:row.scrollWidth-row.clientWidth,within:[...row.children].every(el=>{const b=el.getBoundingClientRect();return b.left>=r.left-1&&b.right<=r.right+1&&b.top>=r.top-1&&b.bottom<=r.bottom+1;})}});assert(navBox.count===6&&navBox.overflow<=1&&navBox.within,JSON.stringify(navBox));
 for(const tab of ['general','appearance','automation','broadcast','notifications','network']){
   await page.locator('[data-settings-tab="'+tab+'"]').click();
   const report=await page.evaluate(()=>{
    const body=document.querySelector('.settings-tab-body');const card=document.querySelector('.settings-modal-card');
    const cRect=card.getBoundingClientRect();
    const out=[];
    for(const el of body.querySelectorAll('select:not([multiple]):not([size]),input.modal-input:not([type=checkbox]):not([type=radio]):not([type=range]):not([type=file]),.appearance-seg-btn')){
      const cs=getComputedStyle(el),r=el.getBoundingClientRect();
      if(!r.width||!r.height)continue;
      const contentHeight=r.height-parseFloat(cs.paddingTop)-parseFloat(cs.paddingBottom)-parseFloat(cs.borderTopWidth)-parseFloat(cs.borderBottomWidth);
      if(r.height<43.5 || contentHeight<parseFloat(cs.fontSize)*1.2 || r.left<cRect.left-1||r.right>cRect.right+1)
        out.push({id:el.id||el.textContent.slice(0,60),size:[r.width,r.height],contentHeight,font:cs.fontSize,rect:[r.left,r.right],card:[cRect.left,cRect.right]});
    }
    return {out,bodyOverflow:body.scrollWidth-body.clientWidth,controls:body.querySelectorAll('input,select,button,textarea').length};
   });
   assert.equal(report.out.length,0,JSON.stringify({width,lang,theme,tab,report}));
   assert(report.bodyOverflow<=2,JSON.stringify({width,lang,theme,tab,report}));
   console.log(width,lang,theme,tab,report.controls,'PASS');
 }
 if(width===393&&theme==='light'){await page.locator('[data-settings-tab="general"]').click();await page.screenshot({path:'/tmp/pk285-'+lang+'-settings.png'});}
 await page.locator('.settings-modal-card .modal-footer button').first().click();
 await ctx.close();
}
}
console.log('page errors',errors);assert(!errors.length,JSON.stringify(errors));console.log('Browser UI regression passed');
}finally{await browser.close();}
})().catch(err=>{console.error(err);process.exitCode=1});
