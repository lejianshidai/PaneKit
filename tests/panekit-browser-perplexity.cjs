// Optional integration test: npm run build; use Playwright Chromium with a local mock Tauri state.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),{chromium}=require('playwright');
const root=path.resolve(__dirname,'../dist');
const state={platform:'ios',stateVersion:1,providers:[{id:'muse',name:'Muse',shortName:'Muse',enabled:true,statusText:'',entryUrl:'https://muse.ai/',homepageUrl:'https://muse.ai/',callbackOrigins:[],verifiedMethods:[]}],accounts:[],selectedProviderId:'muse',activeAccount:null,switchingAccount:null,warmAccounts:[],lastCommitted:null,pendingCleanup:[],conflicts:[],notice:null,modalActive:false,settings:{minimizeToTray:false,globalShortcut:'',autoApprove:false,isolateSameProxyKeepAlive:false,silentSyncIntervalMins:15,translationEngine:'free',translationTargetLang:'en',translationSecondaryLang:'en',replyNotificationEnabled:true,replySoundEnabled:true},globalShortcutActive:false,globalShortcutError:null,groupChats:[],activeGroupId:null,externalAgents:[],proxyPools:[],accountErrors:[],customProviders:[],promptTemplates:[],notes:[]};
state.providers.push({id:'hark',name:'Hark',shortName:'Hark',enabled:true,statusText:'',entryUrl:'https://hark.example/',homepageUrl:'https://hark.example/',callbackOrigins:[],verifiedMethods:[]},{id:'cue',name:'Cue',shortName:'Cue',enabled:true,statusText:'',entryUrl:'https://cue.example/',homepageUrl:'https://cue.example/',callbackOrigins:[],verifiedMethods:[]});
const acct=(id,provider,alias,rest={})=>({providerId:provider,uuid:id,alias,createdAtMs:100,autoAlias:false,proxyUrl:null,timezone:null,avatarUrl:null,quotaText:null,quotaPercent:null,quotaDetail:null,authState:'authenticated',cookieExpiresAtMs:null,cookieSessionOnly:false,...rest});
state.accounts=[acct('a','hark','Example Hark',{quotaPercent:100,quotaText:'已使用 0%'}),acct('b','muse','an-extremely-long-fake-email-address@example.com',{quotaPercent:88,quotaText:'已使用 12%',quotaDetail:{planLabel:'每日额度',planValue:'12%',planSubtext:'明天 08:00 重置',planUsedPercent:12,extraLabel:null,extraValue:null,extraSubtext:null,extraUsedPercent:null}}),acct('c','muse','Second Muse',{quotaPercent:null}),acct('d','cue','Expired test',{authState:'logged_out'}),acct('e','muse','Quota warning',{quotaPercent:3,cookieExpiresAtMs:Date.now()+10*60000})];
for(const [id,name] of [['dot','Dot'],['xiaodou','小豆'],['perplexity','Perplexity'],['grok','Grok Bot'],['instinct','Instinct'],['gemini','Gemini']])state.providers.push({id,name,shortName:name,enabled:true,statusText:'',entryUrl:id==='perplexity'?'https://www.perplexity.ai/':'https://example.com/',homepageUrl:'https://example.com/',callbackOrigins:[],verifiedMethods:[]});
state.accounts=[acct('a','hark','Example Hark'),acct('p1','perplexity','Personal',{authState:'unknown'}),acct('p2','perplexity','Work',{authState:'unknown'})];
state.activeAccount={providerId:'hark',uuid:'a'};
state.selectedProviderId='hark';
(async()=>{
const browser=await chromium.launch({headless:true,...(process.env.PANEKIT_CHROMIUM_EXECUTABLE?{executablePath:process.env.PANEKIT_CHROMIUM_EXECUTABLE}:{}),args:['--no-sandbox','--disable-dev-shm-usage']});
try{
const errors=[];
for(const [width,height] of [[320,568],[393,852]]){
for(const lang of ['zh-CN','en'])for(const theme of ['light','dark']){
 const ctx=await browser.newContext({viewport:{width,height},deviceScaleFactor:1,isMobile:true,hasTouch:true,colorScheme:theme,locale:lang});
 await ctx.addInitScript(({state,lang})=>{
   localStorage.setItem('maam_language',lang); window.webkit={messageHandlers:{maamNativeChrome:{postMessage:data=>{window.lastChrome=data;}}}};
   let n=0;const callbacks=new Map();
   window.__TAURI_INTERNALS__={metadata:{currentWindow:{label:'main'},currentWebview:{windowLabel:'main',label:'main'}},transformCallback:f=>{callbacks.set(++n,f);return n},unregisterCallback:n=>callbacks.delete(n),convertFileSrc:p=>p,invoke:async(cmd,args)=>{
    if(cmd==='rename_account'){const a=state.accounts.find(a=>a.uuid===args.uuid&&a.providerId===args.providerId);if(args.alias)a.alias=args.alias;state.stateVersion++;return state;} if(cmd==='add_account'){window.testAdded=args;const a={...state.accounts[1],uuid:'p3',alias:args.alias};state.accounts.push(a);state.stateVersion++;state.activeAccount={providerId:args.providerId,uuid:a.uuid};return state;} if(cmd==='switch_account'){window.testSwitch=args;state.activeAccount={providerId:args.providerId,uuid:args.uuid};state.stateVersion++;return state;} if(cmd==='get_manager_state'||cmd==='trigger_quota_sync')return state;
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


 const home=page.locator('.pk-home');
 await page.locator('[data-mobile-tab="messages"]').first().click();
 await home.waitFor();
 const rows=home.locator('[data-provider-id="perplexity"]');
 assert.equal(await rows.count(),2);
 assert.equal(await rows.first().locator('img').getAttribute('src'),'/logos/perplexity.svg');
 const loginText=lang==='en'?'Web sign-in':'网页登录';
 assert((await rows.first().innerText()).includes(loginText));
 await page.locator('#mobile-quick-menu-btn').click();
 const picker=page.locator('.pk-picker');
 await picker.waitFor();
 assert.equal(await picker.locator('[data-quick-add-provider]').count(),6);
 const layout=await picker.locator('.pk-platforms').evaluate(e=>({w:e.clientWidth,s:e.scrollWidth}));
 assert(layout.s-layout.w<=1,JSON.stringify(layout));
 await page.locator('#v21-platform').fill('per');
 assert.equal(await picker.locator('[data-quick-add-provider]:visible').count(),1);
 await picker.locator('[data-quick-add-provider="perplexity"]').click();
 await page.locator('.pk-account-sheet').waitFor();
 assert.equal(await page.evaluate(()=>document.activeElement?.matches('input,textarea,[contenteditable=true]')),false,'iOS account sheet must not bring up the keyboard');
 await page.locator('#modal-alias-input').tap();
 assert.equal(await page.evaluate(()=>document.activeElement?.id),'modal-alias-input','tap focuses intentional input');
 // Emulate the visual viewport reduced by a software keyboard. Confirm the
 // overlay remains inside the available height and the sheet can scroll.
 const available=height-240;
 await page.evaluate(h=>{Object.defineProperty(window.visualViewport,'height',{value:h,configurable:true});window.visualViewport.dispatchEvent(new Event('resize'));},available);
 await page.waitForFunction(()=>document.documentElement.classList.contains('ios-kb-open'));
 const bounds=await page.locator('.pk-account-sheet').evaluate(e=>({card:e.getBoundingClientRect().height,scroll:e.scrollHeight,visible:e.clientHeight}));
 assert(bounds.card<=available+1&&bounds.scroll>=bounds.visible,JSON.stringify(bounds));
 await page.evaluate(()=>{delete window.visualViewport.height;window.visualViewport.dispatchEvent(new Event('resize'));});
 await page.waitForFunction(()=>!document.documentElement.classList.contains('ios-kb-open'));
 assert.equal(await page.locator('#modal-cookie-import-input').count(),0);
 assert((await page.locator('.pk-account-sheet').innerText()).includes('Perplexity'));
 await page.locator('#modal-alias-input').fill('Project');
 await page.locator('#modal-confirm-btn').click();
 await page.locator('.pk-account-sheet').waitFor({state:'detached'});
 assert.equal(await page.evaluate(()=>window.testAdded?.providerId),'perplexity');
 assert.equal(await page.evaluate(()=>window.testAdded?.alias),'Project');
 await page.evaluate(()=>window.__maamReturnFromIosWindow(false));
 await home.waitFor();
 await page.evaluate(()=>window.__maamOpenIosWindowSwitcher());
 await page.locator('#ios-drawer-panel').waitFor();
 assert.equal(await page.locator('#ios-drawer-panel [data-provider-id="perplexity"]').count(),3);
 await page.evaluate(()=>window.__maamSelectProfile('perplexity','p2'));
 await page.waitForTimeout(250);
 assert.equal(await page.evaluate(()=>window.testSwitch?.uuid),'p2');
 await ctx.close();
 console.log('PASS',width,lang,theme);
}} assert.deepEqual(errors,[]);
}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
