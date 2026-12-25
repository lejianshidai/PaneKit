// The service may supply a localized remaining label, including compact
// token units or a raw integer count. Never infer a balance from a percentage.
export function museRemainingYi(raw: string | null | undefined): string | null {
  if (!raw) return null;
  const value=raw.normalize("NFKC").trim().replace(/,/g,"");
  const candidates=[...Array.from(value.matchAll(/\(([^()]+)\)/g),m=>m[1].trim()),value];
  const units="(亿|万|billion|million|thousand|B|M|K|tokens?|个?(?:口令|词元))";
  const num="(<)?\\s*(\\d+(?:\\.\\d+)?)\\s*";
  const marked="(?:剩余|还剩|remaining(?: balance)?|balance(?: remaining)?|left)";
  const pattern=num+units+"(?:\\s*(?:tokens?|个?(?:口令|词元)|额度))?";
  const m=candidates.map(part=>part.match(new RegExp("^"+marked+"\\s*[:：]?\\s*"+pattern+"$","i"))
    ?? part.match(new RegExp("^"+pattern+"\\s*"+marked+"$","i"))).find(Boolean);
  if(!m)return null;
  const amount=Number(m[2]), unit=m[3].toLowerCase();
  const factor=unit==="亿"?1:unit==="万"?.0001:unit==="b"||unit==="billion"?10:unit==="m"||unit==="million"?.01:unit==="k"||unit==="thousand"?.00001:.00000001;
  const yi=amount*factor;
  if(!Number.isFinite(yi)||yi<0)return null;
  if(yi>0&&yi<.001)return "<0.001";
  return (m[1]?"<":"")+String(Math.round(yi*1000)/1000);
}
