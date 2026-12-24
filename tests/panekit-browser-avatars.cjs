// Optional integration test: npm run build; use Playwright Chromium with a local mock Tauri state.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),{chromium}=require('playwright');
const root=path.resolve(__dirname,'../dist');
const state={platform:'ios',stateVersion:1,providers:[{id:'muse',name:'Muse',shortName:'Muse',enabled:true,statusText:'',entryUrl:'https://muse.ai/',homepageUrl:'https://muse.ai/',callbackOrigins:[],verifiedMethods:[]}],accounts:[],selectedProviderId:'muse',activeAccount:null,switchingAccount:null,warmAccounts:[],lastCommitted:null,pendingCleanup:[],conflicts:[],notice:null,modalActive:false,settings:{minimizeToTray:false,globalShortcut:'',autoApprove:false,isolateSameProxyKeepAlive:false,silentSyncIntervalMins:15,translationEngine:'free',translationTargetLang:'en',translationSecondaryLang:'en',replyNotificationEnabled:true,replySoundEnabled:true},globalShortcutActive:false,globalShortcutError:null,groupChats:[],activeGroupId:null,externalAgents:[],proxyPools:[],accountErrors:[],customProviders:[],promptTemplates:[],notes:[]};
state.providers.push({id:'hark',name:'Hark',shortName:'Hark',enabled:true,statusText:'',entryUrl:'https://hark.example/',homepageUrl:'https://hark.example/',callbackOrigins:[],verifiedMethods:[]},{id:'cue',name:'Cue',shortName:'Cue',enabled:true,statusText:'',entryUrl:'https://cue.example/',homepageUrl:'https://cue.example/',callbackOrigins:[],verifiedMethods:[]});
const acct=(id,provider,alias,rest={})=>({providerId:provider,uuid:id,alias,createdAtMs:100,autoAlias:false,proxyUrl:null,timezone:null,avatarUrl:null,quotaText:null,quotaPercent:null,quotaDetail:null,authState:'authenticated',cookieExpiresAtMs:null,cookieSessionOnly:false,...rest});
state.accounts=[acct('a','hark','Example Hark',{quotaPercent:100,quotaText:'已使用 0%'}),acct('b','muse','an-extremely-long-fake-email-address@example.com',{quotaPercent:88,quotaText:'已使用 12%',quotaDetail:{planLabel:'每日额度',planValue:'12%',planSubtext:'明天 08:00 重置',planUsedPercent:12,extraLabel:null,extraValue:null,extraSubtext:null,extraUsedPercent:null}}),acct('c','muse','Second Muse',{quotaPercent:null}),acct('d','cue','Expired test',{authState:'logged_out'}),acct('e','muse','Quota warning',{quotaPercent:3,cookieExpiresAtMs:Date.now()+10*60000})];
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
    if(cmd==='add_account'){const a={...state.accounts[1],uuid:'new-muse',providerId:args.providerId,alias:args.alias};state.accounts.push(a);state.stateVersion++;state.activeAccount={providerId:args.providerId,uuid:a.uuid};return state;} if(cmd==='rename_account'){const a=state.accounts.find(a=>a.uuid===args.uuid&&a.providerId===args.providerId);if(args.alias)a.alias=args.alias;state.stateVersion++;return state;} if(cmd==='get_manager_state'||cmd==='trigger_quota_sync'||cmd==='switch_account')return state;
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

 const touch=await ctx.newCDPSession(page);
 const home=page.locator(".pk-home");
 await page.locator('[data-mobile-tab="messages"]').first().click();
 await home.waitFor({timeout:5000});
 const getRow=id=>home.locator('[data-switch-uuid="'+id+'"]');
 async function hold(id,duration=850,dy=0){
   const row=getRow(id);await row.scrollIntoViewIfNeeded();const b=await row.boundingBox();assert(b);
   const x=Math.round(b.x+b.width/2),y=Math.round(b.y+b.height/2);
   await touch.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{id:1,x,y}]});
   await page.waitForTimeout(dy?480:duration);
   if(dy){for(let n=1;n<=4;n++){await touch.send('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:[{id:1,x,y:y+dy*n/4}]});await page.waitForTimeout(35);}}
   await touch.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
 }
 await hold('b');
 await page.locator('.pk-avatar-editor').waitFor({timeout:3000});
 assert.equal(await page.locator('[data-pk-avatar-choice]').count(),7);
 assert(await page.locator('[data-pk-avatar-choice=""]').getAttribute('aria-pressed')==='true');
 const layout=await page.locator('.pk-avatar-editor').evaluate(e=>({w:e.clientWidth,s:e.scrollWidth,count:e.querySelectorAll('img').length}));
 assert(layout.s-layout.w<=1,JSON.stringify(layout));
 await page.locator('[data-pk-avatar-choice="preset:mint"]').click();
 assert.equal(await page.locator('[data-pk-avatar-choice="preset:mint"]').getAttribute('aria-pressed'),'true');
 // Cancel must not persist selection.
 await page.locator('#modal-cancel-btn').click();
 await page.locator('.pk-avatar-editor').waitFor({state:'detached'});
 assert.equal(await getRow('b').locator('.pk-custom-avatar').count(),0);
 await page.waitForTimeout(500);
 await hold('b');
 await page.locator('[data-pk-avatar-choice="preset:sky"]').click();
 await page.locator('#modal-alias-input').fill('Renamed Muse');
 if(width===393&&lang==='zh-CN'&&theme==='light'){await page.locator('.pk-avatar-editor').scrollIntoViewIfNeeded();await page.screenshot({path:'/tmp/pk-avatar-editor.png'});}
 await page.locator('#modal-confirm-btn').click();
 await page.locator('.pk-avatar-editor').waitFor({state:'detached',timeout:5000});
 await getRow('b').locator('.pk-custom-avatar').waitFor();
 const preset=await getRow('b').locator('img').getAttribute('src');
 assert(preset.startsWith('data:image/png;base64,'));
 assert.equal(await getRow('c').locator('.pk-custom-avatar').count(),0);
 // Native switcher bridge receives same local thumbnail, no change to other account.
 await page.evaluate(()=>window.__maamOpenIosWindowSwitcher());
 await page.locator('#ios-drawer-panel').waitFor();
 await page.waitForTimeout(100);
 assert.equal(await page.evaluate(()=>window.lastChrome?.drawer?.rows?.find(a=>a.uuid==='b')?.avatar),preset);
 await page.evaluate(()=>window.__maamReturnFromIosWindow(false));
 await home.waitFor();
 await page.waitForTimeout(500);
 await hold('b',850);
 // Upload a small valid test PNG taken from the bundled preset, no user data.
 const png=Buffer.from(preset.split(',')[1],'base64');
 await page.locator('#pk-avatar-file').setInputFiles({name:'fake-avatar.png',mimeType:'image/png',buffer:png});
 await page.locator('.pk-avatar-preview .pk-custom-avatar[src^="data:image/jpeg"]').waitFor({timeout:5000});
 await page.locator('#modal-confirm-btn').click();
 await page.locator('.pk-avatar-editor').waitFor({state:'detached',timeout:5000});
 const custom=await getRow('b').locator('.pk-custom-avatar').getAttribute('src');
 assert(custom.startsWith('data:image/jpeg;base64,'));
 await page.reload();await page.locator('[data-mobile-tab="messages"]').first().click();await home.waitFor();
 assert.equal(await getRow('b').locator('.pk-custom-avatar').getAttribute('src'),custom);
 // Hold then drag past threshold; no edit, order changes and persists.
 const before=await home.locator('[data-switch-uuid]').evaluateAll(rows=>rows.map(r=>r.dataset.switchUuid));
 await hold('b',480,65);
 await page.waitForTimeout(600);
 assert.equal(await page.locator('.pk-avatar-editor').count(),0);
 const after=await home.locator('[data-switch-uuid]').evaluateAll(rows=>rows.map(r=>r.dataset.switchUuid));
 assert.notDeepEqual(before,after);
 assert.equal(await getRow('b').locator('.pk-custom-avatar').getAttribute('src'),custom);
 // Restoring the default does not change another account.
 await hold('b');
 await page.locator('[data-pk-avatar-choice=""]').click();
 await page.locator('#modal-confirm-btn').click();
 await page.locator('.pk-avatar-editor').waitFor({state:'detached',timeout:5000});
 assert.equal(await getRow('b').locator('.pk-custom-avatar').count(),0);
 // Create form must provide the same avatars and store the choice only on the new UUID.
 await page.locator('#mobile-quick-menu-btn').click();
 await page.locator('.pk-picker [data-quick-add-provider="muse"]').click();
 await page.locator('.pk-avatar-editor').waitFor();
 assert.equal(await page.locator('[data-pk-avatar-choice]').count(),7);
 await page.locator('[data-pk-avatar-choice="preset:mint"]').click();
 await page.locator('#modal-alias-input').fill('New Muse');
 await page.locator('#modal-confirm-btn').click();
 await page.locator('.pk-avatar-editor').waitFor({state:'detached'});
 await page.evaluate(()=>window.__maamReturnFromIosWindow(false));
 await home.waitFor();
 const created=await getRow('new-muse').locator('.pk-custom-avatar').getAttribute('src');
 assert(created.startsWith('data:image/png;base64,'));
 assert.equal(await getRow('b').locator('.pk-custom-avatar').count(),0);
 await page.locator('#v2-manage').click();
 await page.locator('.v21-account[data-switch-uuid="new-muse"] .pk-custom-avatar').waitFor();
 assert.equal(await page.locator('.v21-account[data-switch-uuid="new-muse"] .pk-custom-avatar').getAttribute('src'),created);
 console.log(width,lang,theme,'creation and management avatar sync, stationary long-press, presets, cancel, save, native avatar bridge, upload persistence, drag-sort, reset PASS');
 await ctx.close();
}
}
console.log('page errors',errors);assert(!errors.length,JSON.stringify(errors));console.log('Browser avatar regression passed');
}finally{await browser.close();}
})().catch(err=>{console.error(err);process.exitCode=1});
