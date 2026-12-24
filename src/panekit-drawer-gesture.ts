// Manager web fallback. Real iOS uses UIKit frame-by-frame pan updates.
const clamp=(v:number,max:number)=>Math.max(0,Math.min(v,max));
const reduced=()=>matchMedia("(prefers-reduced-motion: reduce)").matches;
export const shouldSettle=(distance:number,width:number,velocity:number)=>distance>=width*.42||(distance>=20&&velocity>500);
function settle(panel:HTMLElement,overlay:HTMLElement,distance:number,width:number,done:()=>void){
  const finish=()=>{panel.style.transition="";overlay.style.transition="";done();};
  if(reduced()){panel.style.transform=`translateX(${distance}px)`;finish();return;}
  panel.style.transition="transform 180ms cubic-bezier(.2,.8,.2,1)";
  overlay.style.transition="backdrop-filter 180ms ease-out,-webkit-backdrop-filter 180ms ease-out";
  panel.style.transform=`translateX(${distance}px)`;
  setBlur(overlay,1-distance/width);
  setTimeout(finish,200);
}
function setBlur(el:HTMLElement,fraction:number){
  const blur=`blur(${Math.round(37*clamp(fraction,1))}px) saturate(118%)`;
  el.style.backdropFilter=blur;
  el.style.setProperty("-webkit-backdrop-filter",blur);
}
export function attachDrawerEdge(edge:HTMLElement,opts:{canOpen:()=>boolean,preview:()=>HTMLElement|null,settle:(open:boolean)=>void}){
  edge.addEventListener("pointerdown",start=>{
    if(!start.isPrimary||start.button!==0||!opts.canOpen())return;
    let overlay:HTMLElement|null=null,panel:HTMLElement|null=null,width=0,current=0;
    let last=start.clientX,lastAt=performance.now(),speed=0,ended=false;
    edge.setPointerCapture(start.pointerId);
    const cleanup=()=>{
      edge.removeEventListener("pointermove",move);
      edge.removeEventListener("pointerup",end);
      edge.removeEventListener("pointercancel",cancel);
      edge.removeEventListener("lostpointercapture",cancel);
    };
    const move=(e:PointerEvent)=>{
      if(e.pointerId!==start.pointerId||ended)return;
      const dx=start.clientX-e.clientX,dy=e.clientY-start.clientY;
      if(!panel){
        if(dx<6||dx<Math.abs(dy)*1.3)return;
        overlay=opts.preview();
        panel=overlay?.querySelector<HTMLElement>("#ios-drawer-panel")??null;
        if(!panel||!overlay){cleanup();opts.settle(false);return;}
        overlay.style.pointerEvents="none";
        width=panel.getBoundingClientRect().width;
      }
      e.preventDefault();
      const now=performance.now();
      if(now-lastAt>0)speed=(last-e.clientX)*1000/(now-lastAt);
      last=e.clientX;lastAt=now;
      current=clamp(dx,width);
      panel.style.transition="none";
      panel.style.transform=`translateX(${width-current}px)`;
      setBlur(overlay!,current/width);
    };
    const finish=(e:PointerEvent,cancelled:boolean)=>{
      if(e.pointerId!==start.pointerId||ended)return;
      ended=true;cleanup();
      if(!panel||!overlay)return;
      const fresh=performance.now()-lastAt<120?speed:0;
      const open=!cancelled&&shouldSettle(current,width,fresh);
      settle(panel,overlay,open?0:width,width,()=>opts.settle(open));
    };
    const end=(e:PointerEvent)=>finish(e,false),cancel=(e:PointerEvent)=>finish(e,true);
    edge.addEventListener("pointermove",move,{passive:false});
    edge.addEventListener("pointerup",end);
    edge.addEventListener("pointercancel",cancel);
    edge.addEventListener("lostpointercapture",cancel);
  });
}
export function attachDrawerClose(panel:HTMLElement,opts:{canClose:()=>boolean,settle:(closed:boolean)=>void}){
  const overlay=panel.closest<HTMLElement>(".ios-drawer-overlay");
  if(!overlay)return;
  panel.addEventListener("pointerdown",start=>{
    if(!start.isPrimary||start.button!==0||!opts.canClose()||(start.target as Element)?.closest("input,textarea,select,.pk-groups,.pk-group-rail"))return;
    let dragging=false,ended=false,offset=0,last=start.clientX,lastAt=performance.now(),speed=0;
    const width=panel.getBoundingClientRect().width;
    const cleanup=()=>{
      panel.removeEventListener("pointermove",move);panel.removeEventListener("pointerup",end);
      panel.removeEventListener("pointercancel",cancel);panel.removeEventListener("lostpointercapture",cancel);
    };
    const move=(e:PointerEvent)=>{
      if(e.pointerId!==start.pointerId||ended)return;
      const dx=e.clientX-start.clientX,dy=e.clientY-start.clientY;
      if(!dragging){if(dx<8||dx<Math.abs(dy)*1.3)return;dragging=true;panel.setPointerCapture(e.pointerId);}
      e.preventDefault();
      const now=performance.now();
      if(now-lastAt>0)speed=(e.clientX-last)*1000/(now-lastAt);
      last=e.clientX;lastAt=now;
      offset=clamp(dx,width);
      panel.style.transition="none";panel.style.transform=`translateX(${offset}px)`;
      setBlur(overlay,1-offset/width);
    };
    const finish=(e:PointerEvent,cancelled:boolean)=>{
      if(e.pointerId!==start.pointerId||ended)return;
      ended=true;cleanup();if(!dragging)return;
      // Suppress the ghost click on the original account row.
      const swallow=(event:MouseEvent)=>{event.preventDefault();event.stopImmediatePropagation();};
      panel.addEventListener("click",swallow,{capture:true,once:true});
      setTimeout(()=>panel.removeEventListener("click",swallow,true),250);
      const close=!cancelled&&shouldSettle(offset,width,performance.now()-lastAt<120?speed:0);
      settle(panel,overlay,close?width:0,width,()=>opts.settle(close));
    };
    const end=(e:PointerEvent)=>finish(e,false),cancel=(e:PointerEvent)=>finish(e,true);
    panel.addEventListener("pointermove",move,{passive:false});panel.addEventListener("pointerup",end);
    panel.addEventListener("pointercancel",cancel);panel.addEventListener("lostpointercapture",cancel);
  });
}
