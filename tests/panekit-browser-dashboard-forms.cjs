// Optional integration test: npm run build; use Playwright Chromium with a local mock Tauri state.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),{chromium}=require('playwright');
const root=path.resolve(__dirname,'../dist');
const ts=require('typescript'),vm=require('node:vm');
function localeDict(l){if(l==='zh-CN')return {};const src=fs.readFileSync(path.resolve(__dirname,'../src/locales/'+l+'.ts'),'utf8'),m={exports:{}};vm.runInNewContext(ts.transpileModule(src,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2022}}).outputText,{module:m,exports:m.exports});return m.exports[l==='ja'?'japanese':l==='ko'?'korean':'english'];}
function localized(l,k,...args){return (localeDict(l)[k]||k).replace(/\{(\d+)\}/g,(_,n)=>String(args[+n]));}

const state={platform:'ios',stateVersion:1,providers:[{id:'muse',name:'Muse',shortName:'Muse',enabled:true,statusText:'',entryUrl:'https://muse.ai/',homepageUrl:'https://muse.ai/',callbackOrigins:[],verifiedMethods:[]}],accounts:[],selectedProviderId:'muse',activeAccount:null,switchingAccount:null,warmAccounts:[],lastCommitted:null,pendingCleanup:[],conflicts:[],notice:null,modalActive:false,settings:{minimizeToTray:false,globalShortcut:'',autoApprove:false,isolateSameProxyKeepAlive:false,silentSyncIntervalMins:15,translationEngine:'free',translationTargetLang:'en',translationSecondaryLang:'en',replyNotificationEnabled:true,replySoundEnabled:true},globalShortcutActive:false,globalShortcutError:null,groupChats:[],activeGroupId:null,externalAgents:[],proxyPools:[],accountErrors:[],customProviders:[],promptTemplates:[],notes:[]};
state.providers.push({id:'hark',name:'Hark',shortName:'Hark',enabled:true,statusText:'',entryUrl:'https://hark.example/',homepageUrl:'https://hark.example/',callbackOrigins:[],verifiedMethods:[]},{id:'cue',name:'Cue',shortName:'Cue',enabled:true,statusText:'',entryUrl:'https://cue.example/',homepageUrl:'https://cue.example/',callbackOrigins:[],verifiedMethods:[]});
const acct=(id,provider,alias,rest={})=>({providerId:provider,uuid:id,alias,createdAtMs:100,autoAlias:false,proxyUrl:null,timezone:null,avatarUrl:null,quotaText:null,quotaPercent:null,quotaDetail:null,authState:'authenticated',cookieExpiresAtMs:null,cookieSessionOnly:false,...rest});
state.accounts=[acct('a','hark','Example Hark',{quotaPercent:100,quotaText:'已使用 0%'}),acct('b','muse','an-extremely-long-fake-email-address@example.com',{quotaPercent:75,quotaText:'已使用 25%',quotaDetail:{planLabel:'每日额度',planValue:'25%',planSubtext:'明天 08:00 重置',planUsedPercent:25,extraLabel:'额外的使用额度',extraValue:'已使用 4%（剩余 299 亿个词元）',extraSubtext:'从不过期',extraUsedPercent:4}}),acct('c','muse','Second Muse',{quotaPercent:null}),acct('d','cue','Expired test',{authState:'logged_out'}),acct('e','muse','Quota warning',{quotaPercent:3,cookieExpiresAtMs:Date.now()+10*60000})];
state.activeAccount={providerId:'hark',uuid:'a'};
state.selectedProviderId='hark';
(async()=>{
const browser=await chromium.launch({headless:true,...(process.env.PANEKIT_CHROMIUM_EXECUTABLE?{executablePath:process.env.PANEKIT_CHROMIUM_EXECUTABLE}:{}),args:['--no-sandbox']});
try{
const errors=[];
for(const [width,height] of [[320,568],[393,852]]){
for(const lang of (process.env.PANEKIT_TEST_LOCALES||'zh-CN,en').split(','))for(const theme of ['light','dark']){
 const ctx=await browser.newContext({viewport:{width,height},deviceScaleFactor:1,isMobile:true,hasTouch:true,colorScheme:theme,locale:lang});
 await ctx.addInitScript(({state,lang})=>{
   localStorage.setItem('maam_language',lang);
   let n=0;const callbacks=new Map();
   window.__TAURI_INTERNALS__={metadata:{currentWindow:{label:'main'},currentWebview:{windowLabel:'main',label:'main'}},transformCallback:f=>{callbacks.set(++n,f);return n},unregisterCallback:n=>callbacks.delete(n),convertFileSrc:p=>p,invoke:async(cmd,args)=>{
    if(cmd==='refresh_dashboard_quotas'){await new Promise(r=>setTimeout(r,500));state.accounts.find(a=>a.uuid==='b').quotaDetail.extraValue='剩余 3.5 亿个词元';state.stateVersion++;return {snapshot:state,refreshed:[{providerId:'muse',uuid:'b'}],failed:[{providerId:'muse',uuid:'c'}],cuePending:0};}
    if(cmd==='get_manager_state'||cmd==='trigger_quota_sync'||cmd==='switch_account')return state;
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
 const touch=await ctx.newCDPSession(page);
 async function dragHandle(distance=130){
   await page.locator('.pk-sheet-grabber').evaluate(el=>{el.closest('.modal-card').scrollTop=0;el.scrollIntoView({block:'nearest'});});
   await page.waitForTimeout(250); // wait for the actual sheet entrance transition
   const box=await page.locator('.pk-sheet-grabber').boundingBox();assert(box);
   const x=Math.round(box.x+box.width/2),y=Math.round(box.y+box.height/2);
   for(const [type,offset] of [['touchStart',0],['touchMove',25],['touchMove',distance],['touchEnd',0]]){
      await touch.send('Input.dispatchTouchEvent',{type,touchPoints:type==='touchEnd'?[]:[{id:1,x,y:y+offset}]});
      await page.waitForTimeout(35);
   }
 }
 await page.locator('#open-dashboard-btn').click();
 await page.locator('.pk-quota-dashboard').waitFor({timeout:5000});
 assert.equal(await page.locator('.pk-quota-card').count(),5);
 const status=await page.locator('.pk-quota-dashboard').evaluate(el=>{
   const r=el.getBoundingClientRect(),scroll=el.querySelector('.pk-quota-scroll');
   return {overflow:scroll.scrollWidth-scroll.clientWidth,within:[...el.querySelectorAll('.pk-quota-card,.pk-quota-filter,.pk-quota-overview')].every(n=>{const b=n.getBoundingClientRect();return b.left>=r.left-1&&b.right<=r.right+1;}),height:scroll.clientHeight,header:el.querySelector('.pk-quota-header').getBoundingClientRect().height};
 });
 assert(status.within&&status.overflow<=1&&status.height>150,JSON.stringify(status));
 assert.equal(await page.locator('.pk-quota-card .pk-quota-track[value="25"]').count(),1);
 assert.equal(await page.locator('.pk-quota-card .pk-quota-track[value="0"]').count(),1);
 assert.equal(await page.locator('.pk-quota-card progress[value="4"]').count(),1);
 assert.equal(await page.locator('.pk-quota-card progress[value="25"]').evaluate(e=>e.position),.25);
 assert.equal(await page.locator('.pk-quota-card progress[value="4"]').evaluate(e=>e.position),.04);
 await page.locator('#pk-dash-provider-select').selectOption('muse');assert.equal(await page.locator('.pk-quota-card').count(),3);
 await page.locator('[data-dash-status="alerts"]').click();assert.equal(await page.locator('.pk-quota-card').count(),1);
 await page.locator('[data-dash-status="all"]').click();await page.locator('#pk-dash-provider-select').selectOption('all');
 const more=page.locator('.pk-quota-more summary').first();await more.click();
 assert(await page.locator('.pk-quota-more[open] [data-remove-uuid]').first().isVisible());
 await more.click();
 assert((await page.locator('.pk-quota-dashboard').innerText()).includes('299'));
 await page.locator('#dash-refresh-all-btn').click();assert(await page.locator('#dash-refresh-all-btn').isDisabled());
 await page.waitForFunction(()=>!document.querySelector('#dash-refresh-all-btn').disabled);
 assert.equal(await page.locator('.pk-quota-card').count(),5);
 const card=page.locator('.pk-quota-card').filter({has:page.locator('.pk-quota-footer .pk-quota-switch[data-dash-switch-uuid="c"]')});
 assert((await card.innerText()).includes(localized(lang,'本次查询失败，保留上次数据')));
 assert((await page.locator('.pk-quota-dashboard').innerText()).includes('3.5'));
 assert((await page.locator('.pk-quota-dashboard').innerText()).includes(localized(lang,'额度查询：{0} 个成功，{1} 个失败',1,1)));

 if(width===393&&lang==='zh-CN'&&theme==='light')await page.screenshot({path:'/tmp/pk-dashboard-new.png'});
 await dragHandle();await page.locator('.pk-quota-dashboard').waitFor({state:'detached',timeout:3000});
 await page.locator('#manage-external-agents-btn').click();await page.locator('.pk-ext-agents-card').waitFor();
 const form=await page.locator('.pk-ext-agents-card').evaluate(el=>{const c=el.querySelector('#ext-agent-vision-checkbox'),label=c.closest('label'),text=label.querySelector('span');const a=c.getBoundingClientRect(),b=text.getBoundingClientRect();return {checkWidth:a.width,gap:b.left-a.right,wrapWidth:b.width,fields:[...el.querySelectorAll('.pk-ext-field > label')].map(n=>n.textContent),overflow:el.scrollWidth-el.clientWidth}});
 assert(form.checkWidth>=21&&form.checkWidth<=23&&form.gap>=5&&form.gap<=18&&form.wrapWidth>120&&form.fields.length>=4&&form.overflow<=2,JSON.stringify(form));
 if(width===393&&lang==='zh-CN'&&theme==='light')await page.screenshot({path:'/tmp/pk-api-new.png'});
 await page.locator('#ext-agent-name-input').fill('Fake draft');
 await page.locator('#ext-agent-vision-checkbox').check();
 await page.locator('[data-ext-kind="local_cli"]').click();assert(await page.locator('#ext-agent-cmd-input').isVisible());
 await page.locator('[data-ext-kind="openai_api"]').click();assert(await page.locator('#ext-agent-name-input').inputValue()==='Fake draft');
 await dragHandle();assert(await page.locator('.pk-ext-agents-card').isVisible());await page.locator('.pk-sheet-drag-notice').waitFor({timeout:2000});
 await page.locator('#modal-cancel-btn').click();await page.locator('.pk-ext-agents-card').waitFor({state:'detached'});
 await page.locator('#settings-btn').click();await page.locator('.settings-modal-card').waitFor();
 await dragHandle();await page.locator('.settings-modal-card').waitFor({state:'detached',timeout:3000});
 console.log(width,lang,theme,'dashboard filters/refresh/details, hidden removal, external API/CLI/checkbox, swipe and dirty draft protection PASS');
 await ctx.close();
}
}
console.log('page errors',errors);assert(!errors.length,JSON.stringify(errors));console.log('Browser UI regression passed');
}finally{await browser.close();}
})().catch(err=>{console.error(err);process.exitCode=1});
