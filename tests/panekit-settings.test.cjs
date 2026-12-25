const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const ts = require('typescript');
const path = require('node:path');
const root = path.join(__dirname,'..');
const main = fs.readFileSync(path.join(root,'src/main.ts'),'utf8');
const locales = fs.readFileSync(path.join(root,'src/locales/en.ts'),'utf8');
const exportsObj = {};
vm.runInNewContext(ts.transpileModule(locales,{compilerOptions:{module:ts.ModuleKind.CommonJS}}).outputText,{exports:exportsObj});
const dict=exportsObj.english;
const escapeHtml=s=>String(s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const appVersion=fs.readFileSync(path.join(root,"panekit-version.txt"),"utf8").trim();
let lang='en';
const t=(s,...args)=>(lang==='en'?(dict[s]??s):s).replace(/\{(\d+)\}/g,(_,i)=>String(args[+i]));
const tHtml=(s,...args)=>escapeHtml(t(s,...args));
const pickerExports={};vm.runInNewContext(ts.transpileModule(fs.readFileSync(path.join(root,'src/panekit-language-picker.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS}}).outputText,{exports:pickerExports});
const ctx={ownDisplayName:()=>t('我'),getLanguage:()=>lang,languageNativeName:pickerExports.languageNativeName,PANEKIT_VERSION:appVersion,updateState:{result:null},t,tHtml,escapeHtml,tBackend:t,iosWorkspaceCollabOpen:false,themeMode:'system',themeLabel:()=>t('跟随'),supportsAccountProxy:()=>true,iosMinimalHeader:()=>'<header></header>',modalOverlayClass:()=> 'overlay',ICON_WIN_CLOSE:'X'};
vm.createContext(ctx);
const compile=(source)=>vm.runInContext(ts.transpileModule(source,{compilerOptions:{target:ts.ScriptTarget.ES2022}}).outputText,ctx);
const start=main.indexOf('function renderIosWorkspace('),end=main.indexOf('function renderIosWindow(',start);
compile(main.slice(start,end));
const expected=['pk-profile-btn','pk-backup-btn','open-dashboard-btn','v2-chats','ios-workspace-collab','theme-toggle-btn','pk-language-btn','settings-btn','check-update-btn','sync-btn','open-custom-provider-btn','proxy-pool-btn','open-notes-mobile-btn','open-prompt-templates-btn','open-brain-mobile-btn','manage-external-agents-btn'];
for(const language of ['en','zh-CN']){
 lang=language;
 const html=ctx.renderIosWorkspace({platform:'ios'},3,'tools');
 for(const id of expected)assert.equal((html.match(new RegExp('id="'+id+'"','g'))||[]).length,1,id);
 assert.ok(html.includes('data-ios-go-tab="contacts"'));
 assert.ok(!html.includes('data-ios-go-tab="utilities"')&&!html.includes('data-ios-go-tab="me"'));
 assert.equal((html.match(/<section aria-label=/g)||[]).length,5);
 assert.equal((html.match(/class="v21-setting yc-row"/g)||[]).length,17);
 if(language==='en')assert.ok(!/[\u3400-\u9fff]/u.test(html),'English settings must not leak Chinese text');
 else assert.ok(html.includes('系统设置')&&html.includes('工具箱'));
}
ctx.updateState={result:{hasUpdate:true,latestVersion:"99.0.0"}};
const updateHtml=ctx.renderIosWorkspace({platform:"ios"},0,"tools");
assert.match(updateHtml,/pk-version-dot/);assert.match(updateHtml,/99\.0\.0/);
ctx.updateState={result:{hasUpdate:false,latestVersion:appVersion}};
assert.doesNotMatch(ctx.renderIosWorkspace({platform:"ios"},0,"tools"),/pk-version-dot/);
assert.match(main,/hasAppUpdate \? `<span class="update-dot pk-nav-update-dot"/);
assert.match(main,/updateBadge:Boolean\(el\.querySelector\("\.pk-nav-update-dot"\)\)/);
const bStart=main.indexOf('    if (modal.quickBackup) {'), bEnd=main.indexOf('    const selectedKeySet',bStart);
compile('function backupForTest(modal,state,busyAny,exportRes,summary){'+main.slice(bStart,bEnd)+'}');
const modal={quickBackup:true,fileImportJsonDraft:'mock',fileImportFileName:'demo.maam',fileExportPassDraft:'',fileImportPassDraft:'',fileExportBusy:false,fileImportBusy:false};
for(const language of ['en','zh-CN']){
 lang=language;
 const html=ctx.backupForTest(modal,{accounts:[{},{}]},false,{accountCount:2,cookieAccountCount:1},{addedAccounts:1,importedCookieAccounts:1,skippedCookieAccounts:1});
 for(const id of ['sync-file-export-btn','sync-file-import-btn','sync-file-picker'])assert.ok(html.includes('id="'+id+'"'));
 if(language==='en'){assert.ok(!/[\u3400-\u9fff]/u.test(html),'English backup must not leak Chinese text');assert.ok(html.includes('Backed up 2 accounts'));assert.ok(html.includes('Restore from backup'));}
 else assert.ok(html.includes('从备份恢复'));
}
console.log('PASS: 17 direct settings actions, five groups, no nested navigation, English/Chinese labels, backup panel and status messages.');

const uStart=main.indexOf('function renderUpdateModal('),uEnd=main.indexOf('function supportsAccountProxy(',uStart);
ctx.snapshot={platform:'ios'};
ctx.formatBytes=(n)=>String(n);
ctx.formatProgressSummary=()=>'';
compile(main.slice(uStart,uEnd));
for(const language of ['en','zh-CN']){
 lang=language;
 ctx.updateState={result:null,checking:true};
 let html=ctx.renderUpdateModal();
 assert.ok(html.includes('v'+appVersion)&&html.includes('id="update-recheck-btn"'));
 if(language==='en')assert.ok(!/[\u3400-\u9fff]/u.test(html),'English offline update page');
 ctx.updateState={result:{currentVersion:appVersion,latestVersion:'2.10',hasUpdate:true,releaseNotes:'<script>alert(1)</script>',downloadUrl:'https://github.com/lejianshidai/PaneKit/releases/download/v2.10/PaneKit-V2.10-Unsigned.ipa'},checking:false};
 html=ctx.renderUpdateModal();
 assert.ok(html.includes('id="update-install-btn"')&&html.includes('2.10'));
 assert.ok(!html.includes('<script>')&&html.includes('&lt;script&gt;'));
 if(language==='en')assert.ok(!/[\u3400-\u9fff]/u.test(html),'English online update page');
 else assert.ok(html.includes('下载更新 IPA'));
}
console.log('PASS: current-version changelog offline, online update/download rendering, English/Chinese, escaped release notes.');
