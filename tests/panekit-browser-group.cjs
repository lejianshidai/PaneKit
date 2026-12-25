// Optional integration test: npm run build; use Playwright Chromium with a local mock Tauri state.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),{chromium}=require('playwright');
const root=path.resolve(__dirname,'../dist');
const state={platform:'ios',stateVersion:1,providers:[{id:'muse',name:'Muse',shortName:'Muse',enabled:true,statusText:'',entryUrl:'https://muse.ai/',homepageUrl:'https://muse.ai/',callbackOrigins:[],verifiedMethods:[]}],accounts:[],selectedProviderId:'muse',activeAccount:null,switchingAccount:null,warmAccounts:[],lastCommitted:null,pendingCleanup:[],conflicts:[],notice:null,modalActive:false,settings:{minimizeToTray:false,globalShortcut:'',autoApprove:false,isolateSameProxyKeepAlive:false,silentSyncIntervalMins:15,translationEngine:'free',translationTargetLang:'en',translationSecondaryLang:'en',replyNotificationEnabled:true,replySoundEnabled:true},globalShortcutActive:false,globalShortcutError:null,groupChats:[],activeGroupId:null,externalAgents:[],proxyPools:[],accountErrors:[],customProviders:[],promptTemplates:[],notes:[]};
state.providers.push({id:'hark',name:'Hark',shortName:'Hark',enabled:true,statusText:'',entryUrl:'https://hark.example/',homepageUrl:'https://hark.example/',callbackOrigins:[],verifiedMethods:[]},{id:'cue',name:'Cue',shortName:'Cue',enabled:true,statusText:'',entryUrl:'https://cue.example/',homepageUrl:'https://cue.example/',callbackOrigins:[],verifiedMethods:[]});
const acct=(id,provider,alias,rest={})=>({providerId:provider,uuid:id,alias,createdAtMs:100,autoAlias:false,proxyUrl:null,timezone:null,avatarUrl:null,quotaText:null,quotaPercent:null,quotaDetail:null,authState:'authenticated',cookieExpiresAtMs:null,cookieSessionOnly:false,...rest});
state.accounts=[acct('a','hark','Example Hark',{quotaPercent:100,quotaText:'已使用 0%'}),acct('b','muse','an-extremely-long-fake-email-address@example.com',{quotaPercent:88,quotaText:'已使用 12%',quotaDetail:{planLabel:'每日额度',planValue:'12%',planSubtext:'明天 08:00 重置',planUsedPercent:12,extraLabel:null,extraValue:null,extraSubtext:null,extraUsedPercent:null}}),acct('c','muse','Second Muse',{quotaPercent:null}),acct('d','cue','Expired test',{authState:'logged_out'}),acct('e','muse','Quota warning',{quotaPercent:3,cookieExpiresAtMs:Date.now()+10*60000})];
state.activeAccount={providerId:'hark',uuid:'a'};
state.selectedProviderId='hark';
const group={id:'g1',name:'Example group',members:[{providerId:'hark',uuid:'a'},{providerId:'muse',uuid:'b'}],createdAtMs:Date.now(),messages:[{id:'u',role:'user',sender:null,senderName:'Me',content:'Hello',createdAtMs:Date.now()-5000,status:'done',targets:[],error:null},{id:'m1',role:'assistant',sender:{providerId:'hark',uuid:'a'},senderName:'Hark',content:'Working',createdAtMs:Date.now()-1000,status:'streaming',targets:[],error:null},{id:'m2',role:'assistant',sender:{providerId:'muse',uuid:'b'},senderName:'Muse',content:'Working too',createdAtMs:Date.now(),status:'streaming',targets:[],error:null}],sharedContext:'',sharedSkills:[],memberRoles:[],workflowMode:'parallel',maxRelayHops:2,crossMemberContext:true};
state.groupChats=[group];
(async()=>{
const browser=await chromium.launch({headless:true,...(process.env.PANEKIT_CHROMIUM_EXECUTABLE?{executablePath:process.env.PANEKIT_CHROMIUM_EXECUTABLE}:{}),args:['--no-sandbox']});
try{
const errors=[];
for(const [width,height] of [[320,568],[393,852]]){
for(const lang of ['zh-CN','en'])for(const theme of ['light','dark']){
 const ctx=await browser.newContext({viewport:{width,height},deviceScaleFactor:1,isMobile:true,hasTouch:true,colorScheme:theme,locale:lang});
 await ctx.addInitScript(({state,lang})=>{
   localStorage.setItem('maam_language',lang);
   localStorage.setItem('panekit.account.avatar.1:'+JSON.stringify(['muse','b']),'preset:sky');
   let n=0;const callbacks=new Map();
   window.__TAURI_INTERNALS__={metadata:{currentWindow:{label:'main'},currentWebview:{windowLabel:'main',label:'main'}},transformCallback:f=>{callbacks.set(++n,f);return n},unregisterCallback:n=>callbacks.delete(n),convertFileSrc:p=>p,invoke:async(cmd,args)=>{
    if(cmd==='select_group_chat'){state.activeGroupId=args.groupId;state.activeAccount=null;return state;} if(cmd==='update_group_workflow'){state.groupChats[0].workflowMode=args.workflowMode;state.groupChats[0].maxRelayHops=args.maxRelayHops;return state;} if(cmd==='get_manager_state'||cmd==='trigger_quota_sync'||cmd==='switch_account')return state;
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
 await page.locator('#pk-profile-btn').click();
 await page.locator('#pk-profile-name').fill('My test name');
 const png=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jT2sAAAAASUVORK5CYII=','base64');
 await page.locator('#pk-profile-file').setInputFiles({name:'test.png',mimeType:'image/png',buffer:png});
 await page.locator('.pk-profile-photo img[src^="data:image/jpeg"]').waitFor();
 await page.locator('#pk-profile-save').click();
 await page.locator('.pk-profile-editor').waitFor({state:'detached'});
 const saved=await page.evaluate(()=>JSON.parse(localStorage.getItem('panekit.user.profile.1')));
 assert.equal(saved.name,'My test name');assert(saved.avatar.startsWith('data:image/jpeg'));
 await page.locator('#ios-workspace-collab').click();
 const row=page.locator('[data-select-group-id="g1"]');
 await row.waitFor();
 const cdp=await ctx.newCDPSession(page);const box=await row.boundingBox();const x=Math.round(box.x+box.width/2),y=Math.round(box.y+box.height/2);
 await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x,y,id:1}]});await page.waitForTimeout(630);await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
 await page.locator('.pk-group-actions-sheet').waitFor({timeout:3000});
 await page.locator('.pk-group-actions-sheet [data-delete-group-id="g1"]').click();
 await page.locator('#modal-confirm-btn').waitFor();assert.equal(await page.locator('.pk-sheet-grabber').count(),0,'delete confirmation click-only');
 await page.locator('#modal-cancel-btn').click();
 await page.waitForTimeout(850);
 await row.click();
 await page.locator('.pk-ios-group-composer').waitFor({timeout:5000});
 const own=page.locator('[data-msg-id="u"]');
 assert.equal(await own.locator('.pk-own-message-name').innerText(),'My test name');
 assert.equal(await own.locator('.chat-user-avatar img').getAttribute('src'),saved.avatar);
 const muse=page.locator('[data-msg-id="m2"] .group-msg-avatar-btn .avatar');
 assert((await muse.locator('img').getAttribute('src')).startsWith('data:image/png'));
 assert.equal(Math.round((await muse.boundingBox()).width),40);
 assert.equal(await page.locator('[data-stop-group-relay],#group-stop-relay-btn').count(),1);
 for(const id of ['group-attach-btn','group-template-btn','group-note-btn','group-chat-input','group-send-btn','pk-group-workflow-toggle','wx-group-target-popover-btn'])assert.equal(await page.locator('#'+id).count(),1,id);
 const size=await page.locator('.pk-ios-group-composer').evaluate(el=>({height:el.getBoundingClientRect().height,width:el.clientWidth,scroll:el.scrollWidth,toolbarOverflow:el.querySelector('.pk-group-compact-toolbar').scrollWidth-el.querySelector('.pk-group-compact-toolbar').clientWidth}));
 assert(size.height<190&&size.scroll-size.width<=1&&size.toolbarOverflow<=1,JSON.stringify(size));
 await page.locator('#group-chat-input').fill('Draft test');
 await page.locator('#pk-group-workflow-toggle').click();await page.locator('[data-workflow-mode="review"]').click();await page.locator('[data-workflow-mode="review"].active').waitFor({timeout:3000});
 assert.equal(await page.locator('#group-chat-input').inputValue(),'Draft test');
 await page.locator('#pk-group-workflow-close').click();
 await page.locator('#wx-group-target-popover-btn').click();
 assert(await page.locator('.pk-target-picker [data-group-target="all"]').isVisible());
 assert(await page.locator('.pk-target-picker [data-group-target-uuid="b"]').isVisible());
 await page.locator('.pk-target-picker [data-group-target-uuid="b"]').click();assert(await page.locator('.pk-target-picker [data-group-target-uuid="b"].active').isVisible());
 await page.locator('#wx-target-popover-close').click();
 assert.equal(await page.locator('#group-chat-input').inputValue(),'Draft test');
 if(width===393&&lang==='zh-CN'&&theme==='light'){await page.waitForTimeout(300);await page.screenshot({path:'/tmp/pk-group-new.png'});}
 await page.locator('#mobile-group-tools-toggle-btn').click();await page.locator('[data-delete-group-id="g1"]').click();await page.locator('#modal-confirm-btn').waitFor();assert.equal(await page.locator('.pk-sheet-grabber').count(),0);await page.locator('#modal-cancel-btn').click();
 console.log(width,lang,theme,'group long-press + delete confirmation + chat + one Stop + mode & targets + draft PASS');
 await ctx.close();
}
}
console.log('page errors',errors);assert(!errors.length,JSON.stringify(errors));console.log('Browser UI regression passed');
}finally{await browser.close();}
})().catch(err=>{console.error(err);process.exitCode=1});
