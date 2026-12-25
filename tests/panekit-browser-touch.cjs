// Optional integration test: npm run build; use Playwright Chromium with a local mock Tauri state.
const fs=require('node:fs'),assert=require('node:assert/strict'),{chromium}=require('playwright');
const source=fs.readFileSync(require('node:path').resolve(__dirname,'../src-tauri/plugins/account-session/ios/Sources/AccountWebViewController.swift'),'utf8');
const script=source.split('private static let museRemoteTouchScript = #"""\n')[1].split('\n"""#')[0];
(async()=>{
const browser=await chromium.launch({headless:true,...(process.env.PANEKIT_CHROMIUM_EXECUTABLE?{executablePath:process.env.PANEKIT_CHROMIUM_EXECUTABLE}:{}),args:['--no-sandbox','--disable-dev-shm-usage','--single-process','--no-zygote']});
try{
const context=await browser.newContext({viewport:{width:393,height:852},isMobile:true,hasTouch:true,deviceScaleFactor:1});
const page=await context.newPage();
await page.addInitScript(script);
await page.route('https://muse.ai/**',r=>r.fulfill({contentType:'text/html; charset=utf-8',body:`<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1"><style>body{margin:0}header{height:110px}.gap{background:#000;width:393px;height:30px}#remote-cursor{position:absolute;top:0;left:0;width:20px;height:20px;background:black}#preview{position:relative;width:393px;height:580px}canvas{width:100%;height:100%}#overlay{position:absolute;inset:0;touch-action:none;}input{position:absolute;top:720px}</style><header><div>全由你掌控</div><button id="done">完成</button></header><div class="gap"></div><div id="remote-cursor"></div><div id="preview"><canvas></canvas><div id="overlay"></div></div><input id="native"><script>window.log=[];window.remoteY=0;let o=document.querySelector('#overlay');let held=false;for(const t of ['pointerdown','pointermove','pointerup','mousedown','mouseup','click','dblclick','contextmenu','wheel','keydown','keyup'])o.addEventListener(t,e=>{if(t==='pointerdown')held=true;if(t==='pointerup')held=false;if(t==='wheel')remoteY+=e.deltaY;log.push({t,held,y:e.deltaY,button:e.button,key:e.key})});document.querySelector('#done').onclick=()=>log.push({t:'done'})</script>`}));
await page.goto('https://muse.ai/panekit-local-regression');
await page.locator('canvas[data-pk-remote-touch]').waitFor();
await page.locator('[data-pk-remote-keyboard] button').first().waitFor();
assert.equal(await page.locator('.gap').evaluate(e=>e.getBoundingClientRect().height),0,'DOM-only black spacer collapsed');
assert.equal(await page.locator('#remote-cursor').evaluate(e=>getComputedStyle(e).visibility),'hidden');
const client=await context.newCDPSession(page);
async function touch(type,x,y){await client.send('Input.dispatchTouchEvent',{type,touchPoints:type==='touchEnd'?[]:[{x,y,id:1}]});}
await touch('touchStart',180,530);await touch('touchMove',180,480);await touch('touchMove',180,420);await touch('touchEnd');
let events=await page.evaluate(()=>log);assert(events.some(e=>e.t==='wheel'&&e.y>0),JSON.stringify(events));assert(!events.some(e=>e.t==='pointerdown'||e.t==='mousedown'||e.t==='click'),JSON.stringify(events));
await page.evaluate(()=>{log.length=0;});
await touch('touchStart',180,300);await touch('touchMove',180,380);await touch('touchEnd');
events=await page.evaluate(()=>log);assert(events.some(e=>e.t==='wheel'&&e.y<0));assert(!events.some(e=>e.t==='mousedown'));
await page.evaluate(()=>{log.length=0;});
await touch('touchStart',180,300);await touch('touchEnd');
events=await page.evaluate(()=>log);assert.equal(events.filter(e=>e.t==='click').length,1,JSON.stringify(events));assert.equal(events.filter(e=>e.t==='pointerdown').length,1);
// Address bar hint should focus the local keyboard during the user's touch.
const surf=await page.locator('canvas').boundingBox();await touch('touchStart',Math.round(surf.x+surf.width*.5),Math.round(surf.y+surf.width*.12));await touch('touchEnd');
const entry=page.locator('[data-pk-remote-keyboard] textarea');
assert.equal(await entry.evaluate(e=>e===document.activeElement),true);
await page.keyboard.type('abc');
await page.keyboard.press('Backspace');
await page.keyboard.press('Enter');
await entry.evaluate(e=>{e.dispatchEvent(new CompositionEvent('compositionstart',{bubbles:true}));e.dispatchEvent(new CompositionEvent('compositionend',{bubbles:true,data:'中'}));e.dispatchEvent(new InputEvent('input',{bubbles:true,data:'中',inputType:'insertCompositionText'}));});
events=await page.evaluate(()=>log);
assert.deepEqual(events.filter(e=>e.t==='keydown').map(e=>e.key),['a','b','c','Backspace','Enter','中']);
assert.equal(await entry.inputValue(),'');
// A remote renderer may replace its input overlay after the caret appears.
// Keep the native textarea active and recover the new remote target.
await page.evaluate(()=>{const old=document.querySelector('#overlay'),replacement=old.cloneNode();old.replaceWith(replacement);replacement.addEventListener('keydown',e=>log.push({t:'replacement-key',key:e.key}));});
await page.keyboard.type('d');
assert((await page.evaluate(()=>log)).some(e=>e.t==='replacement-key'&&e.key==='d'),'typed character reaches replaced viewer');

await page.locator('[data-pk-remote-keyboard] button').last().tap();
assert.equal(await entry.isVisible(),false);
await page.locator('[data-pk-remote-keyboard] button').first().tap();
assert.equal(await entry.evaluate(e=>e===document.activeElement),true);
await page.locator('[data-pk-remote-keyboard] button').last().tap();
await page.locator('#done').tap();assert((await page.evaluate(()=>log)).some(e=>e.t==='done'));
await page.locator('#native').tap();assert.equal(await page.evaluate(()=>document.activeElement.id),'native');
console.log('Real Chromium touch event integration PASS: remote wheel both directions, zero selection-triggering events during swipe, exactly one click, remote keyboard/address focus, IME once, cursor overlay, safe spacer, Done and native focus preserved.');
}finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1});
