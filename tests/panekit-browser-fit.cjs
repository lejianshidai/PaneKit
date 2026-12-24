const fs=require('node:fs'),assert=require('node:assert/strict'),{chromium}=require('playwright');
const src=fs.readFileSync(require('node:path').resolve(__dirname,'../src-tauri/plugins/account-session/ios/Sources/AccountWebViewController.swift'),'utf8');
const script=src.split('private static let museRemoteTouchScript = #"""\n')[1].split('\n"""#')[0];
(async()=>{
 const browser=await chromium.launch({headless:true,...(process.env.PANEKIT_CHROMIUM_EXECUTABLE?{executablePath:process.env.PANEKIT_CHROMIUM_EXECUTABLE}:{}),args:['--no-sandbox','--disable-dev-shm-usage','--single-process','--no-zygote']});
 try{
 const ctx=await browser.newContext({viewport:{width:393,height:852},deviceScaleFactor:1,isMobile:true,hasTouch:true});
 const page=await ctx.newPage();const errors=[];page.on('pageerror',e=>errors.push(String(e)));
 await page.addInitScript(script);
 await page.route('https://muse.ai/**',r=>{
 const mode=new URL(r.request().url()).pathname.slice(1);
 const dark=mode==='dark',normal=mode==='normal',letterbox=mode==='contain';
 return r.fulfill({contentType:'text/html; charset=utf-8',body:`<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1"><style>body{margin:0}header{height:96px}#tabs{height:42px}#preview{position:relative;width:393px;height:580px;background:#000}canvas{display:block;width:100%;height:100%;${letterbox?'object-fit:contain;':''}}#overlay{position:absolute;inset:0;touch-action:none}#pointer-overlay{position:fixed;z-index:20;pointer-events:none;top:1px;left:1px;width:18px;height:24px}#auth{position:fixed;left:30px;top:750px}</style>
 <header><h2>${normal?'Regular login':'全由你掌控'}</h2><button id="done">完成</button></header><div id="tabs" role="tablist"><button>example.com</button></div>
 <svg id="pointer-overlay" aria-hidden="true" viewBox="0 0 20 20"><path d="M0 0 L9 16 11 11 17 11z"/></svg>
 <div id="preview" data-testid="${normal?'picture':'remote-browser'}"><canvas width="393" height="${letterbox?520:580}"></canvas><div id="overlay"></div></div><input id="auth" />
 <script>const cv=document.querySelector('canvas'),ct=cv.getContext('2d');ct.fillStyle='${dark?'#0b0b0b':'#fff'}';ct.fillRect(0,0,cv.width,cv.height);
 ${!dark&&!normal&&!letterbox?"ct.fillStyle='#000';ct.fillRect(0,0,cv.width,32);ct.fillStyle='#d9dbe0';ct.fillRect(0,32,cv.width,28);":''}
 window.events=[];let o=document.querySelector('#overlay');for(const type of ['click','wheel'])o.addEventListener(type,e=>events.push({type,x:e.clientX-o.getBoundingClientRect().left,y:e.clientY-o.getBoundingClientRect().top,dy:e.deltaY}));window.originalTop=cv.getBoundingClientRect().top;</script>`});
 });
 await page.goto('https://muse.ai/letterbox');await page.locator('#preview[data-pk-remote-fit]').waitFor({timeout:5000});
 let rect=await page.locator('#preview').evaluate(e=>({top:e.getBoundingClientRect().top,height:e.getBoundingClientRect().height,original:window.originalTop,crop:parseInt(e.style.getPropertyValue('--pk-fit-top'))}));
 assert.equal(rect.height,580);assert(Math.abs(rect.crop-32)<=2,JSON.stringify(rect));
 assert(Math.abs(rect.original-rect.top-rect.crop)<=2,JSON.stringify(rect));
 assert.equal(await page.locator('#pointer-overlay').evaluate(e=>getComputedStyle(e).visibility),'hidden');
 const client=await ctx.newCDPSession(page);
 const x=170,y=Math.round(rect.top+rect.crop+70);
 await client.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x,y,id:1}]});
 await client.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
 let click=await page.evaluate(()=>events.find(e=>e.type==='click'));
 assert(click&&Math.abs(click.y-(rect.crop+70))<=2,JSON.stringify(click));
 await page.locator('[data-pk-remote-keyboard] button').last().click({force:true}).catch(()=>{});
 await page.goto('https://muse.ai/contain');await page.locator('#preview[data-pk-remote-fit]').waitFor({timeout:5000});
 const crop=await page.locator('#preview').evaluate(e=>parseInt(e.style.getPropertyValue('--pk-fit-top')));
 assert(Math.abs(crop-30)<=2,crop);
 await page.goto('https://muse.ai/dark');await page.waitForTimeout(1300);
 assert.equal(await page.locator('[data-pk-remote-fit]').count(),0,'all-dark frame not cropped');
 await page.goto('https://muse.ai/normal');await page.waitForTimeout(1000);
 assert.equal(await page.locator('[data-pk-remote-fit]').count(),0,'ordinary page untouched');
 assert.equal(await page.locator('#pointer-overlay').evaluate(e=>getComputedStyle(e).visibility),'visible');
 assert.deepEqual(errors,[]);
 console.log('PASS: pixel letterbox, contain padding, cursor overlay, unchanged source dimensions and actual touch coordinate mapping, dark/ordinary page untouched');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
