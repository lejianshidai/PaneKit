// A remaining balance is shown in hundred-millions, not inferred from a
// rounded percentage. Accept only a clearly labeled numeric amount.
export function museRemainingYi(raw: string | null | undefined): string | null {
  if (!raw) return null;
  const value=raw.trim().replace(/,/g,"");
  const units="(亿|万|billion|million|B|M|K)";
  const num="(<)?\\s*(\\d+(?:\\.\\d+)?)\\s*";
  const m=value.match(new RegExp("^(?:剩余|还剩|remaining(?: balance)?|balance(?: remaining)?|left)\\s*[:：]?\\s*"+num+units+"(?:\\s*(?:tokens?|额度))?$","i"))
    ?? value.match(new RegExp("^"+num+units+"(?:\\s*(?:tokens?|额度))?\\s*(?:remaining|left|剩余)$","i"));
  if(!m)return null;
  const amount=Number(m[2]), unit=m[3].toLowerCase(), factor=unit==="亿"?1:unit==="万"?.0001:unit==="b"||unit==="billion"?10:unit==="m"||unit==="million"?.01:.00001;
  const yi=amount*factor;
  if(!Number.isFinite(yi)||yi<0)return null;
  if(yi>0&&yi<.001)return "<0.001";
  return (m[1]?"<":"")+String(Math.round(yi*1000)/1000);
}
