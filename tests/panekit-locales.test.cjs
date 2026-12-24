const fs=require('node:fs'),assert=require('node:assert/strict'),path=require('node:path'),ts=require('typescript'),vm=require('node:vm');
const read=p=>fs.readFileSync(path.join(__dirname,'..',p),'utf8');
function getModule(file,requireFn){const module={exports:{}};const ctx={module,exports:module.exports,require:requireFn||(()=>{throw Error('unexpected import')})};vm.runInNewContext(ts.transpileModule(read(file),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2022}}).outputText,ctx);return module.exports;}
const en=getModule('src/locales/en.ts').english,ja={...getModule('src/locales/ja.ts').japanese,...getModule('src/locales/ja-backend.ts').japaneseBackend},ko=getModule('src/locales/ko.ts').korean;
const placeholders=s=>(s.match(/\{[\w]+\}/g)||[]).sort();
for(const [lang,dict] of [['ja',ja],['ko',ko]]){
 const missing=Object.keys(en).filter(k=>!Object.hasOwn(dict,k));assert.deepEqual(missing,[],lang+' missing keys '+missing.length);
 for(const k of Object.keys(en)){
  assert(typeof dict[k]==='string'&&dict[k].length,lang+' empty '+k);
  assert.deepEqual(placeholders(dict[k]),placeholders(en[k]),lang+' placeholder mismatch: '+k);
 }
 assert.equal((dict['界面语言']===en['界面语言'])||dict['界面语言']==='界面语言',false);
 console.log(lang,Object.keys(en).length,'static strings covered, placeholders preserved');
}
const i18n=read('src/i18n.ts');
const marker='const BACKEND_EXACT_EN: Readonly<Record<string, string>> = ';
const exact=JSON.parse(JSON.stringify(vm.runInNewContext('('+i18n.split(marker)[1].split('\n};')[0]+'\n})')));
for(const [lang,dict] of [['ja',ja],['ko',ko]]){
 const missing=Object.keys(exact).filter(k=>!Object.hasOwn(dict,k));assert.deepEqual(missing,[],lang+' missing backend keys');
 console.log(lang,Object.keys(exact).length,'backend exact strings covered');
}
const swift=read('src-tauri/plugins/account-session/ios/Sources/AccountSessionPlugin.swift');
assert.match(swift,/case "ja": return japanese \?\? english/);
assert.match(swift,/case "ko": return korean \?\? english/);
assert.match(read('src-tauri/plugins/account-session/src/lib.rs'),/"language": language/);
assert.match(read('scripts/build-ios-ipa.sh'),/zh-Hans en ja ko/);
for(const l of ['zh-Hans','en','ja','ko'])assert.match(read('src-tauri/ios-localizations/'+l+'.lproj/InfoPlist.strings'),/NSCameraUsageDescription/);
console.log('Native locale IPC and all permission strings present.');
