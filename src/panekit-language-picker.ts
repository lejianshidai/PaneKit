import type { AppLanguage } from "./i18n";

const options = [
  {lang:"zh-CN",name:"简体中文",title:"选择界面语言",hint:"以后可在设置中随时更改。",continue:"继续"},
  {lang:"en",name:"English",title:"Choose your language",hint:"You can change this anytime in Settings.",continue:"Continue"},
  {lang:"ja",name:"日本語",title:"表示言語を選択",hint:"設定からいつでも変更できます。",continue:"続ける"},
  {lang:"ko",name:"한국어",title:"언어 선택",hint:"설정에서 언제든 변경할 수 있습니다.",continue:"계속"},
] as const satisfies ReadonlyArray<{lang:AppLanguage,name:string,title:string,hint:string,continue:string}>;

export function languageNativeName(lang:AppLanguage):string {
  return options.find(o=>o.lang===lang)!.name;
}

export function chooseInitialLanguage(root:HTMLElement, initial:AppLanguage):Promise<AppLanguage>{
  return new Promise(resolve=>{
    let selected=initial;
    root.innerHTML=`
      <main class="pk-language-welcome" aria-labelledby="pk-language-title">
        <section class="pk-language-card">
          <img class="pk-language-logo" src="/logos/panekit.jpg" alt="" />
          <div class="pk-language-brand">PaneKit</div>
          <h1 id="pk-language-title"></h1>
          <div role="radiogroup" aria-labelledby="pk-language-title" class="pk-language-options">
            ${options.map(o=>`<button type="button" role="radio" lang="${o.lang}" aria-checked="false" data-pk-welcome-language="${o.lang}"><span>${o.name}</span><span aria-hidden="true" class="pk-language-check">✓</span></button>`).join("")}
          </div>
          <button type="button" class="pk-language-continue" id="pk-language-continue"></button>
          <p id="pk-language-hint"></p>
        </section>
      </main>`;
    const controls=Array.from(root.querySelectorAll<HTMLButtonElement>("[data-pk-welcome-language]"));
    const title=root.querySelector<HTMLElement>("#pk-language-title")!;
    const hint=root.querySelector<HTMLElement>("#pk-language-hint")!;
    const next=root.querySelector<HTMLButtonElement>("#pk-language-continue")!;
    function update(){
      const entry=options.find(o=>o.lang===selected)!;
      for(const el of controls){
        el.setAttribute("aria-checked",String(el.dataset.pkWelcomeLanguage===selected));
      }
      title.textContent=entry.title;title.lang=selected;
      hint.textContent=entry.hint;hint.lang=selected;
      next.textContent=entry.continue;next.lang=selected;
    }
    for(const el of controls)el.addEventListener("click",()=>{
      selected=el.dataset.pkWelcomeLanguage as AppLanguage;
      update();
    });
    next.addEventListener("click",()=>{next.disabled=true;resolve(selected);},{once:true});
    update();
  });
}
