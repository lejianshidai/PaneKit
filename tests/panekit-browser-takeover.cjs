const fs=require('node:fs'),assert=require('node:assert/strict'),{chromium}=require('playwright');
const src=fs.readFileSync(require('node:path').resolve(__dirname,'../src-tauri/plugins/account-session/ios/Sources/AccountWebViewController.swift'),'utf8');
const script=src.split('private static let museRemoteTouchScript = #"""\n')[1].split('\n"""#')[0];
(async()=>{
 const browser=await chromium.launch({headless:true,...(process.env.PANEKIT_CHROMIUM_EXECUTABLE?{executablePath:process.env.PANEKIT_CHROMIUM_EXECUTABLE}:{}),args:['--no-sandbox','--disable-dev-shm-usage','--single-process','--no-zygote']});
 try{
 const ctx=await browser.newContext({viewport:{width:393,height:852},deviceScaleFactor:1,isMobile:true,hasTouch:true});
 const page=await ctx.newPage(),errors=[];page.on('pageerror',e=>errors.push(String(e)));await page.addInitScript(script);
 await page.route('https://muse.ai/**',r=>{
 const [_,lang,mode]=new URL(r.request().url()).pathname.split('/');
 const [title,stop,done,close]=({zh:['全由你掌控','停止','完成','关闭'],en:["You're in control","Stop","Done","Close"],ja:['あなたが操作中','停止','完了','閉じる'],ko:['직접 제어 중','중지','완료','닫기']})[lang];
 const label='<div id="label"><span>'+title+'</span><div>example.com <button id="copy">⧉</button></div></div>';
 const actions='<div id="actions"><button id="stop">'+stop+'</button><button id="done">'+done+'</button></div>';
 const x='<button id="close"'+(mode==='unlabeled'?'':' aria-label="'+close+'"')+'><svg '+(mode==='unlabeled'?'':'class="lucide-x"')+' width="20" height="20"><path d="M3 3L17 17M17 3L3 17"/></svg></button>';
 return r.fulfill({contentType:'text/html; charset=utf-8',body:`<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1"><style>
 *{box-sizing:border-box}body{margin:0;font:16px sans-serif}header{padding:10px;display:flex;flex-wrap:wrap;gap:12px;width:100%;background:var(--bg,#fff)}#mainrow{flex:1 0 100%;display:flex;justify-content:space-between;align-items:center;gap:12px}#label{min-width:116px}#label > span{font-weight:600}#label > div{color:#777;font-size:12px}#actions{display:flex;gap:12px}button{background:none;min-height:44px;padding:6px 14px;border:0;font:inherit}#copy{min-height:25px;padding:0 2px}#done{background:#0671db;color:#fff;border-radius:12px}#xrow{flex:1 0 100%;width:100%;padding:0}#tabs{height:44px}canvas{display:block;width:100%;height:450px}
 </style><header id="root">${mode==='flat'?label+actions+x:mode==='no-x'?'<div id="mainrow">'+label+actions+'</div>':'<div id="mainrow">'+label+actions+'</div><div id="xrow">'+x+'</div>'}</header><div id="tabs" role="tablist"><button role="tab">example.com <button id="tabclose" aria-label="Close">×</button></button></div><canvas width="393" height="450" data-testid="remote-browser"></canvas><script>window.clicked=[];document.querySelectorAll('button').forEach(b=>b.onclick=()=>clicked.push(b.id));</script>`});
 });
 for(const width of [320,393,430])for(const lang of ['zh','en','ja','ko'])for(const mode of ['nested','flat','unlabeled']){
 await page.setViewportSize({width,height:852});await page.goto('https://muse.ai/'+lang+'/'+mode);
 await page.locator('#root[data-pk-remote-header-fit]').waitFor({timeout:3000});
 const rect=await page.evaluate(()=>{const r=id=>{let x=document.getElementById(id).getBoundingClientRect();return {top:x.top,left:x.left,right:x.right,bottom:x.bottom,height:x.height}};return {root:r('root'),stop:r('stop'),done:r('done'),close:r('close'),tabs:r('tabs'),label:r('label'),vw:innerWidth}});
 assert(rect.root.height<110,JSON.stringify(rect));assert(Math.abs(rect.stop.top-rect.close.top)<6,JSON.stringify(rect));assert(Math.abs(rect.done.top-rect.close.top)<6,JSON.stringify(rect));
 assert(rect.close.right<=width+1&&rect.close.left>=rect.done.right-1&&rect.stop.left>=rect.label.right-1,JSON.stringify(rect));
 for(const id of ['stop','done','close'])await page.locator('#'+id).tap();
 assert.deepEqual(await page.evaluate(()=>clicked),['stop','done','close']);
 assert.equal(await page.locator('#tabclose').getAttribute('data-pk-remote-header-close'),null);
 console.log('PASS',width,lang,mode,Math.round(rect.root.height));
 }
 await page.goto('https://muse.ai/zh/no-x');await page.waitForTimeout(600);
 assert.equal(await page.locator('#root[data-pk-remote-header-fit]').count(),0);
 assert.deepEqual(errors,[]);
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
